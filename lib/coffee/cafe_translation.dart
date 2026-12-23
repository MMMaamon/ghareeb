import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../l10n/messages.dart';
import '../translation/reader.dart';
import 'cafe_session.dart';

/// A reader retains only the seat and question key. Rebuild its transcript from
/// the same visible members as the room, never from the editor's drafts.
class CafeTranslation {
  const CafeTranslation(this.seat, this.key);

  final CafeSeat seat;
  final CafeKey key;

  bool isCurrent(WidgetRef ref) {
    final provider = cafeSession(seat);
    return ref.watch(provider).current == key &&
        ref.watch(provider.notifier).accepts(key);
  }

  List<ReaderItem> _items(WidgetRef ref) {
    final board = ref.watch(communityProvider).asData?.value;
    final repo = ref.watch(repositoryProvider);
    final session = ref.watch(cafeSession(seat));
    if (board == null ||
        !seat.accepts(repo, board) ||
        session.revoked ||
        session.topic.id != key.topic) {
      return const [];
    }

    final topic = session.topic;
    final transcript = [
      ReaderItem(
        id: 'question-${topic.id}',
        author: tr('قهوة غريب'),
        text: topic.question,
        original: topic.sourceQuestion,
      ),
    ];

    void appendMessage(String target) {
      final text = session.messages[session.key(target)];
      if (text == null) return;
      transcript.add(
        ReaderItem(id: 'message-$target', author: board.me!.name, text: text),
      );
    }

    appendMessage(ownAnswer);
    for (final entry in topic.replies.entries) {
      final id = entry.key;
      final member = board.members[id];
      if (member == null || session.reports.containsKey(session.key(id))) {
        continue;
      }
      transcript.add(
        ReaderItem(
          id: 'post-$id',
          author: member.name,
          text: entry.value,
          original: topic.sourceReplies[id],
        ),
      );
      appendMessage(id);
    }
    return transcript;
  }

  Widget reader(BuildContext context, String id, {Color? color}) =>
      TranslationReaderButton(
        key: ValueKey('translate-coffee-$id'),
        startId: id,
        items: _items,
        color: color,
        tooltip: context.tr('ترجمة المحادثة'),
      );
}
