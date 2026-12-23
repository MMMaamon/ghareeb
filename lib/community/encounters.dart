import '../data/models.dart';

/// A visible response in context. Keep entry references local to the current
/// board. A new board must be projected again after a block or withdrawal.
final class Encounter {
  const Encounter({
    required this.root,
    required this.response,
    this.replyTo,
    this.followUp,
  });

  final Entry root;
  final Entry response;

  /// Only an explicit link to another visible reply in this discussion.
  final Entry? replyTo;

  /// The first later reply explicitly addressed back by the other person.
  final Entry? followUp;

  /// The root supplies general context when the direct target is unavailable.
  /// It does not imply that [response] was addressed to the thread's author.
  Entry get prompt => replyTo ?? root;
}

/// Read only [Community.entries], the current view of public discussions.
/// Works for the reader and for any other visible member. Show the newest
/// example from each discussion first, then the remaining replies by recency.
List<Encounter> encountersFor(Community board, String memberId) {
  final me = board.me;
  if (me == null ||
      !board.members.containsKey(me.id) ||
      !board.members.containsKey(memberId)) {
    return const [];
  }

  final followUps = _firstReplies(board, targetAuthor: memberId);
  final rows = <Encounter>[];
  for (final response in board.entries.values) {
    if (response.authorId != memberId || response.parent == null) continue;
    final root = board.entries[response.parent];
    if (root == null ||
        root.parent != null ||
        !board.members.containsKey(root.authorId)) {
      continue;
    }
    final source = _linkedReply(board, response);
    final other = (source ?? root).authorId;
    if (other == memberId) continue;
    rows.add(
      Encounter(
        root: root,
        response: response,
        replyTo: source,
        followUp: followUps[(response.id, other)],
      ),
    );
  }
  rows.sort((a, b) => _recentFirst(a.response, b.response));
  final seen = <String>{};
  final first = <Encounter>[];
  final rest = <Encounter>[];
  for (final row in rows) {
    (seen.add(row.root.id) ? first : rest).add(row);
  }
  return List.unmodifiable(first.followedBy(rest));
}

/// One exchange per discussion. Prefer seeing what the writer did after
/// hearing back, then a two-sided exchange, then a single response. The
/// latest valid response still determines the order of the discussions.
List<Encounter> portraitFor(Community board, String memberId) {
  final me = board.me;
  if (me == null ||
      !board.members.containsKey(me.id) ||
      !board.members.containsKey(memberId)) {
    return const [];
  }

  final replies = _firstReplies(board);
  final connected = <String, bool>{};
  final selected = <String, ({Encounter row, Entry latest, int turns})>{};
  for (final response in board.entries.values) {
    if (response.authorId != memberId || response.parent == null) continue;
    final root = board.entries[response.parent];
    if (root == null ||
        root.parent != null ||
        !board.members.containsKey(root.authorId) ||
        !_visiblePath(board, response, root, connected)) {
      continue;
    }
    final source = _linkedReply(board, response);
    final other = (source ?? root).authorId;
    if (other == memberId) continue;

    // Match the exact branch used in conversationTail, including at forks.
    final follow = replies[(response.id, other)];
    final next = follow == null ? null : replies[(follow.id, memberId)];
    if (follow?.replyTargetUnavailable == true ||
        next?.replyTargetUnavailable == true) {
      continue;
    }
    final turns = next != null ? 3 : (follow != null ? 2 : 1);
    final old = selected[root.id];
    final latest = old == null || _recentFirst(response, old.latest) < 0
        ? response
        : old.latest;
    if (old != null &&
        (turns < old.turns ||
            (turns == old.turns &&
                _recentFirst(response, old.row.response) >= 0))) {
      selected[root.id] = (row: old.row, latest: latest, turns: old.turns);
      continue;
    }
    selected[root.id] = (
      row: Encounter(
        root: root,
        response: response,
        replyTo: source,
        followUp: follow,
      ),
      latest: latest,
      turns: turns,
    );
  }
  final ordered = selected.values.toList()
    ..sort((a, b) => _recentFirst(a.latest, b.latest));
  return List.unmodifiable(ordered.map((item) => item.row));
}

/// The first turn of [conversationTail] for each still visible exchange.
/// Re-resolve both speakers and the first follow-up before linking the next
/// turn. Build the reply index once, even when filtering many discussions.
Map<String, Entry> portraitContinuations(
  Community board,
  List<Encounter> rows,
) {
  if (rows.isEmpty) return const {};
  final replies = _firstReplies(board);
  final connected = <String, bool>{};
  final result = <String, Entry>{};
  for (final row in rows) {
    final follow = row.followUp;
    if (follow == null || follow.replyTargetUnavailable) continue;
    final live = _currentFocus(board, row);
    if (live == null ||
        !_visiblePath(board, live.response, live.root, connected)) {
      continue;
    }
    final first = replies[(live.response.id, live.prompt.authorId)];
    if (first == null || !_sameEntry(first, follow)) continue;
    final next = replies[(first.id, live.response.authorId)];
    if (next != null && !next.replyTargetUnavailable) {
      result[live.response.id] = next;
    }
  }
  return Map.unmodifiable(result);
}

/// A redacted or broken link anywhere in this branch must not turn the
/// remaining replies into an apparent conversation with the host. Strictly
/// decreasing times prevent cycles. Cache each path only in this snapshot.
bool _visiblePath(
  Community board,
  Entry response,
  Entry root,
  Map<String, bool> connected,
) {
  final path = <String>[];
  var current = response;
  while (!connected.containsKey(current.id)) {
    path.add(current.id);
    if (current.replyTargetUnavailable ||
        current.topic != root.topic ||
        !current.created.isAfter(root.created)) {
      break;
    }
    if (current.replyTo == null) {
      connected[current.id] = true;
      break;
    }
    final previous = _linkedReply(board, current);
    if (previous == null || !current.created.isAfter(previous.created)) break;
    current = previous;
  }
  final visible = connected[current.id] ?? false;
  for (final id in path) {
    connected[id] = visible;
  }
  return visible;
}

/// The latest response per other reader to this exact visible prompt.
/// A general discussion and a directed reply in it are separate contexts.
List<Encounter> parallelEncounters(Community board, Encounter focus) {
  final live = _currentFocus(board, focus);
  if (live == null || live.response.replyTargetUnavailable) return const [];
  final excluded = {board.me!.id, live.prompt.authorId, live.response.authorId};
  final latest = <String, Entry>{};
  for (final entry in board.entries.values) {
    if (entry.parent != live.root.id ||
        entry.replyTargetUnavailable ||
        entry.replyTo != live.response.replyTo ||
        entry.topic != live.root.topic ||
        excluded.contains(entry.authorId) ||
        !board.members.containsKey(entry.authorId)) {
      continue;
    }
    final previous = latest[entry.authorId];
    if (previous == null || _recentFirst(entry, previous) < 0) {
      latest[entry.authorId] = entry;
    }
  }
  if (latest.isEmpty) return const [];
  final replies = _firstReplies(board, thread: live.root);
  final ordered = latest.values.toList()..sort(_recentFirst);
  return List.unmodifiable([
    for (final entry in ordered)
      Encounter(
        root: live.root,
        response: entry,
        replyTo: live.replyTo,
        followUp: replies[(entry.id, live.prompt.authorId)],
      ),
  ]);
}

/// Find a different discussion where the same two people addressed the
/// same visible prompt. Pair by prompt, never by topic or body text. The
/// order of the returned voices is fixed by the original comparison.
(Encounter, Encounter)? nextSharedSituation(
  Community board,
  Encounter first,
  Encounter second,
) {
  final a = _currentFocus(board, first);
  final b = _currentFocus(board, second);
  if (a == null ||
      b == null ||
      a.root.id != b.root.id ||
      a.prompt.id != b.prompt.id ||
      a.response.replyTargetUnavailable ||
      b.response.replyTargetUnavailable ||
      a.response.authorId == b.response.authorId ||
      a.response.authorId == board.me!.id ||
      b.response.authorId == board.me!.id) {
    return null;
  }

  // Keep the most recent response per prompt, even if one person wrote
  // several replies. Do not pair an orphaned direct reply with a general one.
  Map<(String, String), Encounter> byPrompt(String author) {
    final index = <(String, String), Encounter>{};
    for (final row in encountersFor(board, author)) {
      if (row.root.id == a.root.id ||
          row.response.replyTargetUnavailable ||
          _currentFocus(board, row) == null) {
        continue;
      }
      final key = (row.root.id, row.prompt.id);
      final previous = index[key];
      if (previous == null ||
          _recentFirst(row.response, previous.response) < 0) {
        index[key] = row;
      }
    }
    return index;
  }

  final right = byPrompt(b.response.authorId);
  if (right.isEmpty) return null;
  final left = byPrompt(a.response.authorId);
  for (final key in left.keys) {
    final peer = right[key];
    if (peer != null) return (left[key]!, peer);
  }
  return null;
}

/// Continue after the already displayed follow-up. At each fork, only the
/// first later direct response from the opposite speaker extends this branch.
List<Entry> conversationTail(Community board, Encounter focus) {
  final start = focus.followUp;
  if (start == null) return const [];
  final live = _currentFocus(board, focus);
  if (live == null) return const [];
  final replies = _firstReplies(board, thread: live.root);
  final first = replies[(live.response.id, live.prompt.authorId)];
  if (first == null || !_sameEntry(first, start)) return const [];
  final result = <Entry>[];
  var current = first;
  var speaker = live.response.authorId;
  // Timestamps strictly increase, so a malformed cycle cannot be followed.
  while (true) {
    final next = replies[(current.id, speaker)];
    if (next == null) break;
    result.add(next);
    speaker = current.authorId;
    current = next;
  }
  return List.unmodifiable(result);
}

/// Re-resolve the exact exchange against the current snapshot. In particular,
/// a redacted reply link cannot turn a previous selection into a general one.
Encounter? _currentFocus(Community board, Encounter focus) {
  final root = board.entries[focus.root.id];
  final response = board.entries[focus.response.id];
  if (board.me == null ||
      !board.members.containsKey(board.me!.id) ||
      root == null ||
      root.parent != null ||
      !board.members.containsKey(root.authorId) ||
      !_sameEntry(root, focus.root) ||
      response == null ||
      response.parent != root.id ||
      response.topic != root.topic ||
      !board.members.containsKey(response.authorId) ||
      !_sameEntry(response, focus.response)) {
    return null;
  }
  final source = _linkedReply(board, response);
  if (response.replyTo != source?.id ||
      focus.replyTo?.id != source?.id ||
      (source != null && !_sameEntry(source, focus.replyTo!)) ||
      (source ?? root).authorId == response.authorId) {
    return null;
  }
  return Encounter(root: root, response: response, replyTo: source);
}

bool _sameEntry(Entry current, Entry previous) =>
    current.id == previous.id &&
    current.authorId == previous.authorId &&
    current.parent == previous.parent &&
    current.replyTo == previous.replyTo &&
    current.replyTargetUnavailable == previous.replyTargetUnavailable &&
    current.topic == previous.topic &&
    current.created.isAtSameMomentAs(previous.created);

/// Index once, independent of payload order, instead of scanning all entries
/// again for each alternative speaker or each successive turn.
Map<(String, String), Entry> _firstReplies(
  Community board, {
  String? targetAuthor,
  Entry? thread,
}) {
  final replies = <(String, String), Entry>{};
  for (final entry in board.entries.values) {
    if (entry.replyTo == null ||
        (thread != null &&
            (entry.parent != thread.id || entry.topic != thread.topic)) ||
        !board.members.containsKey(entry.authorId)) {
      continue;
    }
    final target = _linkedReply(board, entry);
    if (target == null ||
        (targetAuthor != null && target.authorId != targetAuthor) ||
        target.authorId == entry.authorId ||
        !entry.created.isAfter(target.created)) {
      continue;
    }
    final key = (target.id, entry.authorId);
    final previous = replies[key];
    if (previous == null || _chronological(entry, previous) < 0) {
      replies[key] = entry;
    }
  }
  return replies;
}

Entry? _linkedReply(Community board, Entry reply) {
  final source = board.entries[reply.replyTo];
  if (source == null ||
      source.id == reply.id ||
      reply.parent == null ||
      source.parent != reply.parent ||
      source.topic != reply.topic ||
      !board.members.containsKey(source.authorId)) {
    return null;
  }
  return source;
}

int _chronological(Entry a, Entry b) {
  final time = a.created.compareTo(b.created);
  return time != 0 ? time : a.id.compareTo(b.id);
}

int _recentFirst(Entry a, Entry b) {
  final time = b.created.compareTo(a.created);
  return time != 0 ? time : a.id.compareTo(b.id);
}

/// A root, an answer, a follow-up from the host and the same writer
/// responding again. Use the same first-reply policy as the reader.
Entry? featuredConversation(Community board) {
  final me = board.me;
  if (me == null || !board.members.containsKey(me.id)) return null;
  final replies = _firstReplies(board);
  for (final root in board.threads) {
    if (root.authorId == me.id) continue;
    for (final answer in board.replies[root.id] ?? const <Entry>[]) {
      if (answer.replyTo != null ||
          answer.replyTargetUnavailable ||
          answer.topic != root.topic ||
          answer.authorId == root.authorId ||
          answer.authorId == me.id) {
        continue;
      }
      final follow = replies[(answer.id, root.authorId)];
      if (follow != null && replies.containsKey((follow.id, answer.authorId))) {
        return answer;
      }
    }
  }
  return null;
}
