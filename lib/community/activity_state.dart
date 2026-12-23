import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/preferences.dart';
import '../l10n/catalog.dart';
import 'state.dart';

enum ActivitySource {
  directed('ردّ على تعليقك'),
  owned('رد على مشاركتك'),
  saved('رد في نقاش محفوظ'),
  joined('رد في نقاش شاركت فيه');

  const ActivitySource(this._label);
  final String _label;
  String get label => tr(_label);
}

typedef ReplyActivity = ({
  Entry thread,
  Entry reply,
  Member author,
  ActivitySource source,
});

/// Derive the list afresh from the visible board. Never retain reply text or
/// resurrect a hidden conversation from a bookmark or a read receipt.
List<ReplyActivity> visibleActivity(Community board, Set<String> saved) {
  final me = board.me;
  if (me == null) return const [];
  final rows = <ReplyActivity>[];
  for (final thread in board.threads) {
    final source = thread.authorId == me.id
        ? ActivitySource.owned
        : saved.contains(thread.id)
        ? ActivitySource.saved
        : ActivitySource.joined;
    // Community.replies is in chronological order. For incidental activity
    // only, the first visible contribution is the start of participation.
    DateTime? joined;
    for (final reply in board.replies[thread.id] ?? const <Entry>[]) {
      if (reply.authorId == me.id) {
        joined ??= reply.created;
        continue;
      }
      final target = board.entries[reply.replyTo];
      final direct = target?.parent == thread.id && target?.authorId == me.id;
      if (!direct &&
          source == ActivitySource.joined &&
          (joined == null || !reply.created.isAfter(joined))) {
        continue;
      }
      final author = board.members[reply.authorId];
      if (author == null) continue;
      rows.add((
        thread: thread,
        reply: reply,
        author: author,
        source: direct ? ActivitySource.directed : source,
      ));
    }
  }
  rows.sort((a, b) {
    final recent = b.reply.created.compareTo(a.reply.created);
    return recent != 0 ? recent : a.reply.id.compareTo(b.reply.id);
  });
  return rows;
}

final activityProvider = Provider<List<ReplyActivity>>((ref) {
  final board = ref.watch(communityProvider).asData?.value;
  if (board == null || board.me == null) return const [];
  return visibleActivity(board, ref.watch(savedProvider));
});

/// Watch both sources at the visible badge. A second derived provider would
/// have to invalidate itself when the covered feed resumes during layout.
int unreadActivityCount(WidgetRef ref) {
  final read = ref.watch(readRepliesProvider);
  return ref
      .watch(activityProvider)
      .where((row) => !read.contains(row.reply.id))
      .length;
}

final readRepliesProvider = NotifierProvider<ReadReplies, Set<String>>(
  ReadReplies.new,
);

/// Store only reply IDs, scoped exactly like bookmarks. Two full remote
/// windows fit here. Older receipts expire instead of growing indefinitely.
class ReadReplies extends Notifier<Set<String>> {
  static const _capacity = 2000;
  String? _key;
  Future<void> _pending = Future.value();

  @override
  Set<String> build() {
    final id = ref.watch(
      communityProvider.select((s) => s.asData?.value.me?.id),
    );
    final prefix = ref.watch(memberStoragePrefixProvider);
    _key = id == null ? null : '$prefix.activity.read.$id';
    if (_key == null) return const {};
    final cached = ref.watch(localStoreProvider).get(_key!);
    if (cached is! List<Object?>) return const {};
    return cached.whereType<String>().take(_capacity).toSet();
  }

  Future<void> mark(Iterable<String> ids) => _update(ids.toSet(), read: true);

  Future<void> markUnread(String id) => _update({id}, read: false);

  // Apply changes to the latest committed receipts in tap order. The page
  // never removes a row just because a write was attempted.
  Future<void> _update(Set<String> ids, {required bool read}) {
    final key = _key;
    if (key == null || ids.isEmpty) return Future.value();
    final write = _pending.then((_) async {
      if (!ref.mounted || key != _key) return;
      if (read ? state.containsAll(ids) : !ids.any(state.contains)) return;
      final next = read
          ? {...ids, ...state}.take(_capacity).toList()
          : state.difference(ids).toList();
      final prefs = ref.read(localStoreProvider);
      await persistPreference(prefs, () => prefs.setStringList(key, next));
      if (ref.mounted && key == _key) state = next.toSet();
    });
    _pending = write.catchError((Object _) {});
    return write;
  }
}
