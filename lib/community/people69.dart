import '../data/models.dart';
import '../data/reply_style.dart';
import 'circle.dart';

/// Each reason is backed by the exact two public turns. No inference from a
/// reaction, profile text, name, private interaction or another author's words.
enum MeetingKind { difference, recurring, common, another }

class Meeting {
  const Meeting(
    this.kind,
    this.person,
    this.prompt,
    this.theirs, {
    this.mine,
    this.earlier,
  });
  final MeetingKind kind;
  final String person;
  final Entry prompt, theirs;
  final Entry? mine, earlier;
}

List<Meeting> meetings(Community board, CircleIndex circle) {
  final me = board.me?.id;
  if (me == null) return const [];
  final entries =
      board.entries.values.where((e) => circle.visible(e.id)).toList()
        ..sort((a, b) {
          final time = b.created.compareTo(a.created);
          return time == 0 ? a.id.compareTo(b.id) : time;
        });
  final byPrompt = <String, Entry>{};
  final shared = <String, Map<String, Entry>>{};
  final results = <(MeetingKind, String), Meeting>{};
  void add(Meeting m) => results.putIfAbsent((m.kind, m.person), () => m);
  for (final e in entries) {
    final target = circle.contextFor(e);
    if (target == null || target.authorId == e.authorId) continue;
    final mine = e.authorId == me;
    if (mine) byPrompt.putIfAbsent(target.id, () => e);
    if (!mine && target.authorId != me) continue;
    final person = mine ? target.authorId : e.authorId;
    final roots = shared.putIfAbsent(person, () => {});
    roots.putIfAbsent(e.parent!, () => mine ? target : e);
    if (roots.length >= 2) {
      final peer = roots.values.first;
      add(
        Meeting(
          MeetingKind.recurring,
          person,
          board.entries[peer.parent ?? peer.id]!,
          peer,
          earlier: roots.values.elementAt(1),
        ),
      );
    }
  }
  for (final e in entries) {
    if (e.authorId == me) continue;
    final target = circle.contextFor(e);
    if (target == null || target.authorId == e.authorId) continue;
    if (e.replyStyle == ReplyStyle.disagree && target.authorId == me) {
      add(Meeting(MeetingKind.difference, e.authorId, target, e));
    }
    final mine = byPrompt[target.id];
    if (mine == null) continue;
    // Only a shared explicit first action is a common choice. Other open
    // responses can have different reasons even if their labels coincide.
    if (e.move != null &&
        mine.move != null &&
        e.move!.name != 'moveOther' &&
        mine.move!.name != 'moveOther') {
      add(
        Meeting(
          e.move == mine.move ? MeetingKind.common : MeetingKind.another,
          e.authorId,
          target,
          e,
          mine: mine,
        ),
      );
    } else if (e.replyStyle == ReplyStyle.disagree &&
        mine.replyStyle != ReplyStyle.disagree) {
      add(Meeting(MeetingKind.another, e.authorId, target, e, mine: mine));
    }
  }
  return List.unmodifiable(results.values);
}

/// Stable buckets. Prioritize followed topics, vary authors within a topic
/// and surface a mix of open questions and conversations from other voices.
List<Entry> rankHome69(
  List<Entry> entries,
  Community board,
  Set<String> topics,
) {
  if (entries.length < 2 || board.me == null) return entries;
  final preferred = <Entry>[], explore = <Entry>[], others = <Entry>[];
  final answered = <String>{};
  final mine = board.me!.id;
  for (final e in board.entries.values) {
    if (e.authorId == mine && e.parent != null && !e.replyTargetUnavailable) {
      answered.add(e.parent!);
    }
  }
  for (final e in entries) {
    if (topics.contains(e.topic)) {
      preferred.add(e);
    } else if (e.authorId != mine &&
        !e.hasPeerReply &&
        !answered.contains(e.id) &&
        (e.invitesMoves || e.kind == 'ask') &&
        !(board.replies[e.id] ?? const <Entry>[]).any(
          (r) => r.authorId != e.authorId,
        )) {
      explore.add(e);
    } else {
      others.add(e);
    }
  }
  // Keep the opening recent story for a new reader, then mix in a request
  // every fourth item. Never move an unseen older topic above one they chose.
  final result = <Entry>[];
  void varied(List<Entry> batch) {
    final queue = <Entry>[];
    for (final e in batch) {
      if (result.isNotEmpty && result.last.authorId == e.authorId) {
        queue.add(e);
      } else {
        result.add(e);
        if (queue.isNotEmpty) result.add(queue.removeLast());
      }
    }
    result.addAll(queue.reversed);
  }

  varied(preferred);
  if (topics.isEmpty) {
    result.add(entries.first);
    explore.remove(entries.first);
    others.remove(entries.first);
  }
  final rest = <Entry>[];
  int open = 0;
  for (final item in others) {
    if (rest.length % 4 == 2 && open < explore.length) {
      rest.add(explore[open++]);
    }
    rest.add(item);
  }
  rest.addAll(explore.skip(open));
  varied(rest);
  return result;
}
