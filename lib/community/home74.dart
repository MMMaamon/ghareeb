import '../data/models.dart';
import '../data/post_intent.dart';
import 'circle.dart';

enum HomeReason74 { outcome, exchange, question, chosen, familiar }

typedef HomeHint74 = ({HomeReason74 reason, Entry anchor});
typedef HomePlan74 = ({List<Entry> entries, Map<String, HomeHint74> hints});

/// A bounded reordering of the current public feed. No counters are stored,
/// even locally. The complete recommendation dies with the reader's snapshot.
HomePlan74 rankHome74(
  List<Entry> threads,
  Community board,
  CircleIndex circle,
  Set<String> topics, {
  required Iterable<Entry> turns,
}) {
  final viewer = board.me?.id;
  if (viewer == null || threads.isEmpty) {
    return (entries: threads, hints: const {});
  }
  // Two separate discussions and two different interlocutors are needed
  // before using prior replies as a topic signal. Repetition earns nothing.
  final roots = <String, Set<String>>{};
  final peers = <String, Set<String>>{};
  for (final item in board.entries.values) {
    if (item.authorId != viewer || item.parent == null) continue;
    final peer = circle.contextFor(item);
    if (peer == null || peer.authorId == viewer) continue;
    (roots[item.topic] ??= {}).add(item.parent!);
    (peers[item.topic] ??= {}).add(peer.authorId);
  }

  // Validate each supplied conversation against this viewer's projection.
  // Adjacent siblings or a missing intermediate reply are never evidence.
  final hints = <String, HomeHint74>{};
  for (final response in turns) {
    final prompt = circle.contextFor(response);
    if (prompt == null || prompt.authorId == response.authorId) continue;
    final original = circle.contextFor(prompt);
    if (original == null || original.authorId != response.authorId) continue;
    final root = board.entries[response.parent];
    if (root == null || root.authorId == viewer) continue;
    final outcome =
        response.authorId == root.authorId && response.outcome != null;
    final current = hints[root.id];
    if (current != null) {
      final priorOutcome = current.reason == HomeReason74.outcome;
      if (priorOutcome != outcome
          ? priorOutcome
          : !response.created.isAfter(current.anchor.created)) {
        continue;
      }
    }
    hints[root.id] = (
      reason: outcome ? HomeReason74.outcome : HomeReason74.exchange,
      anchor: response,
    );
  }
  final preferred = <Entry>[], pool = <Entry>[];
  for (final root in threads) {
    final visible = circle.visible(root.id);
    final chosen = visible && topics.contains(root.topic);
    (chosen ? preferred : pool).add(root);
    if (hints.containsKey(root.id) || !visible || root.authorId == viewer) {
      continue;
    }
    final interested =
        (roots[root.topic]?.length ?? 0) >= 2 &&
        (peers[root.topic]?.length ?? 0) >= 2 &&
        !roots[root.topic]!.contains(root.id);
    final open =
        (root.invitesMoves ||
            root.kind == 'ask' ||
            root.intent == PostIntent.perspective ||
            root.intent == PostIntent.advice) &&
        !root.hasPeerReply &&
        !(board.replies[root.id] ?? const <Entry>[]).any(
          (reply) =>
              reply.authorId != root.authorId && circle.visible(reply.id),
        );
    final reason = open
        ? HomeReason74.question
        : chosen
        ? HomeReason74.chosen
        : interested
        ? HomeReason74.familiar
        : null;
    if (reason != null) hints[root.id] = (reason: reason, anchor: root);
  }

  // Keep the newest opening. Explicitly chosen topics form a separate
  // leading band. Inside each set of eight, rotate authors and reasons
  // without pushing older high-activity stories above newer windows.
  final result = <Entry>[];
  void rotate(List<Entry> band) {
    for (var start = 0; start < band.length; start += 8) {
      final end = start + 8 < band.length ? start + 8 : band.length;
      final window = band.sublist(start, end);
      final used = <HomeReason74>{};
      while (window.isNotEmpty) {
        final last = result.lastOrNull?.authorId;
        int priority(Entry item) {
          final reason = hints[item.id]?.reason;
          final different = item.authorId == last ? 0 : 8;
          if (reason == null || used.contains(reason)) return different;
          return different +
              switch (reason) {
                HomeReason74.outcome => 5,
                HomeReason74.exchange => 4,
                HomeReason74.question => 3,
                HomeReason74.familiar => 2,
                HomeReason74.chosen => 1,
              };
        }

        var next = 0;
        if (result.isNotEmpty) {
          for (var i = 1; i < window.length; i++) {
            if (priority(window[i]) > priority(window[next])) next = i;
          }
        }
        final item = window.removeAt(next);
        result.add(item);
        if (hints[item.id]?.reason case final reason?) used.add(reason);
      }
    }
  }

  rotate(preferred);
  rotate(pool);
  return (entries: result, hints: hints);
}
