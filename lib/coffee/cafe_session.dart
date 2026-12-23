import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../data/text_policy.dart';
import 'cafe_menu.dart';

/// Each route gets a unique seat, even if two visits have the same alias.
class CafeSeat {
  CafeSeat(this.owner, this.repository);
  final String owner;
  final CommunityRepository repository;

  bool accepts(CommunityRepository current, Community? board) =>
      identical(current, repository) && current.demo && board?.me?.id == owner;
}

typedef CafeKey = ({String topic, String target});
const ownAnswer = 'own';
const cafeMessageLimit = 280;

final cafeSession = NotifierProvider.autoDispose
    .family<CafeController, CafeState, CafeSeat>(CafeController.new);

/// Only keys with the same topic and the same addressee share an editor.
/// No drafts, reports, answers or reactions leave this route.
class CafeState {
  const CafeState({
    this.tableIndex = 0,
    this.positions = const {},
    this.target = ownAnswer,
    this.messages = const {},
    this.reports = const {},
    this.likes = const {},
    this.revoked = false,
  });

  final int tableIndex;
  final Map<int, int> positions;
  final String target;
  final Map<CafeKey, String> messages, reports;
  final Set<CafeKey> likes;
  final bool revoked;
  CafeTable get table => cafeTables[tableIndex];
  int get index => positions[tableIndex] ?? 0;
  CafeTopic get topic => table.topics[index];
  CafeKey key(String to) => (topic: topic.id, target: to);
  CafeKey get current => key(target);

  int answered(CafeTable table) => table.topics
      .where((t) => messages.keys.any((k) => k.topic == t.id))
      .length;

  CafeState update({
    int? tableIndex,
    Map<int, int>? positions,
    String? target,
    Map<CafeKey, String>? messages,
    Map<CafeKey, String>? reports,
    Set<CafeKey>? likes,
  }) => CafeState(
    tableIndex: tableIndex ?? this.tableIndex,
    positions: positions ?? this.positions,
    target: target ?? this.target,
    messages: messages ?? this.messages,
    reports: reports ?? this.reports,
    likes: likes ?? this.likes,
    revoked: revoked,
  );
}

class CafeController extends Notifier<CafeState> {
  CafeController(this.seat);
  final CafeSeat seat;
  // These values are only read on an editor change or when leaving.
  // Typing never rebuilds the entire conversation.
  final _drafts = <CafeKey, String>{};
  String get draft =>
      _drafts[state.current] ?? state.messages[state.current] ?? '';
  // Do not list unchanged edits or whitespace as a pending draft.
  Map<CafeKey, String> get pending => {
    for (final entry in _drafts.entries)
      if (entry.value.trim().isNotEmpty &&
          entry.value != state.messages[entry.key])
        entry.key: entry.value,
  };

  bool get hasText =>
      state.messages.isNotEmpty ||
      _drafts.values.any((s) => s.trim().isNotEmpty);

  @override
  CafeState build() {
    ref.onDispose(_drafts.clear);
    ref.listen(repositoryProvider, (_, next) {
      if (!identical(next, seat.repository)) _revoke();
    });
    ref.listen(communityProvider, (_, next) {
      final board = next.asData?.value;
      if (board == null || !seat.accepts(ref.read(repositoryProvider), board)) {
        _revoke();
        return;
      }
      _removeHidden(board);
    });
    return const CafeState();
  }

  void _revoke() {
    _drafts.clear();
    state = const CafeState(revoked: true);
  }

  void _removeHidden(Community board) {
    bool gone(CafeKey k) =>
        k.target != ownAnswer && !board.members.containsKey(k.target);
    _drafts.removeWhere((k, _) => gone(k));
    state = state.update(
      target: gone(state.current) ? ownAnswer : state.target,
      messages: {...state.messages}..removeWhere((k, _) => gone(k)),
      reports: {...state.reports}..removeWhere((k, _) => gone(k)),
      likes: {...state.likes}..removeWhere(gone),
    );
  }

  bool accepts(CafeKey key) {
    final board = ref.read(communityProvider).asData?.value;
    if (state.revoked ||
        !seat.accepts(ref.read(repositoryProvider), board) ||
        key.topic != state.topic.id ||
        state.reports.containsKey(key)) {
      return false;
    }
    return key.target == ownAnswer ||
        (state.topic.replies.containsKey(key.target) &&
            board!.members.containsKey(key.target));
  }

  /// Restore a question in one update. Revalidate the addressee even if
  /// a block or session change happened while the picker was dismissing.
  bool jump(CafeKey key, {required bool resume}) {
    final board = ref.read(communityProvider).asData?.value;
    if (state.revoked ||
        !seat.accepts(ref.read(repositoryProvider), board) ||
        state.reports.containsKey(key) ||
        (resume && !pending.containsKey(key))) {
      return false;
    }
    for (final (tableIndex, table) in cafeTables.indexed) {
      final i = table.topics.indexWhere((topic) => topic.id == key.topic);
      if (i < 0) continue;
      if (key.target != ownAnswer &&
          (!table.topics[i].replies.containsKey(key.target) ||
              !board!.members.containsKey(key.target))) {
        return false;
      }
      state = state.update(
        tableIndex: tableIndex,
        positions: {...state.positions, tableIndex: i},
        target: resume ? key.target : ownAnswer,
      );
      return true;
    }
    return false;
  }

  void discard(CafeKey key) {
    if (_drafts.remove(key) != null) state = state.update();
  }

  void chooseTable(int table) {
    if (state.revoked || state.tableIndex == table) return;
    state = state.update(tableIndex: table, target: ownAnswer);
  }

  void chooseQuestion(int index) {
    if (state.revoked || index == state.index) return;
    state = state.update(
      positions: {...state.positions, state.tableIndex: index},
      target: ownAnswer,
    );
  }

  void write(CafeKey key, String value) {
    if (key == state.current && accepts(key)) _drafts[key] = value;
  }

  void target(CafeKey key) {
    if (accepts(key)) state = state.update(target: key.target);
  }

  void cancel() {
    if (state.messages.containsKey(state.current)) {
      _drafts.remove(state.current);
    }
    state = state.update(target: ownAnswer);
  }

  bool submit(CafeKey key, String text) {
    if (key != state.current || !accepts(key)) return false;
    final valid = screenDemoText(demoBody(text, cafeMessageLimit));
    _drafts.remove(key);
    state = state.update(
      messages: {...state.messages, key: valid},
      target: ownAnswer,
    );
    return true;
  }

  void delete(CafeKey key) {
    if (!accepts(key)) return;
    _drafts.remove(key);
    state = state.update(
      messages: {...state.messages}..remove(key),
      target: key == state.current ? ownAnswer : state.target,
    );
  }

  void like(CafeKey key) {
    if (!accepts(key) || key.target == ownAnswer) return;
    final next = {...state.likes};
    if (!next.add(key)) next.remove(key);
    state = state.update(likes: next);
  }

  void report(CafeKey key, String reason) {
    if (!accepts(key) || key.target == ownAnswer) return;
    _drafts.remove(key);
    state = state.update(
      reports: {...state.reports, key: reason},
      likes: {...state.likes}..remove(key),
      messages: {...state.messages}..remove(key),
      target: key == state.current ? ownAnswer : state.target,
    );
  }
}
