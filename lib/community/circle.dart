import '../data/models.dart';
import '../data/passage.dart';

/// A projection of public words visible to one reader. Never derive a
/// personality score or include reactions, private messages or aliases.
final class CircleIndex {
  CircleIndex(Community board) {
    final viewer = board.me?.id;
    if (viewer == null || !board.members.containsKey(viewer)) {
      people = const [];
      return;
    }
    // The payload can be arbitrarily ordered. Sort once, then resolve each
    // edge once from oldest to newest. A reply or quote can only address
    // something strictly older, so cycles and orphaned branches fail closed.
    final ordered = board.entries.values.toList()..sort(_newest);
    final lengths = <String, int>{};
    for (final entry in ordered.reversed) {
      if (!identical(board.entries[entry.id], entry) ||
          !board.members.containsKey(entry.authorId) ||
          entry.id.isEmpty ||
          entry.body.trim().isEmpty ||
          entry.replyTargetUnavailable ||
          entry.quoteUnavailable) {
        continue;
      }
      final root = entry.parent;
      if (root == null) {
        if ((entry.kind != 'story' && entry.kind != 'ask') ||
            entry.replyTo != null) {
          continue;
        }
        if (entry.quoteId case final id?) {
          final source = _visible[id];
          if (source == null ||
              source.quoteId != null ||
              !entry.created.isAfter(source.created)) {
            continue;
          }
        } else if (entry.practice != null) {
          continue;
        }
      } else {
        final direct = entry.replyTo;
        final parent = _visible[direct ?? root];
        if (entry.kind != 'reply' ||
            parent == null ||
            parent.topic != entry.topic ||
            parent.parent != (direct == null ? null : root) ||
            !entry.created.isAfter(parent.created)) {
          continue;
        }
        if (entry.passage case final position?) {
          final count = lengths[parent.id] ??= splitPassages(
            parent.body,
          ).length;
          if (position >= count) continue;
        }
      }
      _visible[entry.id] = entry;
    }

    // Comparing every card against an author's entire history gets expensive.
    // Three distinct roots per topic and turn type suffice, since a selection
    // can exclude at most two roots before picking its final example.
    final seen = <(String, String, _TurnKind), Set<String>>{};
    for (final entry in _visible.values.toList().reversed) {
      final person = entry.authorId;
      if (person == viewer) continue;
      _timeline.add(entry);
      final recipient = contextFor(entry)?.authorId;
      if (recipient != null && recipient != viewer && recipient != person) {
        (_toOthers[person] ??= []).add(entry);
      }
      final key = (person, entry.topic, _kind(entry));
      final roots = seen[key] ??= <String>{};
      if (roots.length < 3 && roots.add(_root(entry))) {
        (_samples[person] ??= []).add(entry);
      }
    }
    people = List.unmodifiable(
      _samples.keys.where((person) {
        final items = _samples[person]!;
        return items.any((item) => _root(item) != _root(items.first));
      }),
    );
  }

  final _visible = <String, Entry>{};
  final _timeline = <Entry>[];
  final _toOthers = <String, List<Entry>>{};
  final _samples = <String, List<Entry>>{};

  /// Other authors with words in at least two distinct discussions, by
  /// recency. This includes followed authors so discovery can stay in place.
  late final List<String> people;

  static int _newest(Entry a, Entry b) {
    final order = b.created.compareTo(a.created);
    return order == 0 ? a.id.compareTo(b.id) : order;
  }

  static String _root(Entry entry) => entry.parent ?? entry.id;

  bool visible(String entryId) => _visible.containsKey(entryId);

  /// A stale entry or missing target never falls back to the thread host.
  Entry? contextFor(Entry entry) {
    if (!identical(_visible[entry.id], entry) || entry.parent == null) {
      return null;
    }
    return _visible[entry.replyTo ?? entry.parent];
  }

  _TurnKind _kind(Entry entry) {
    if (entry.parent == null) return _TurnKind.post;
    return contextFor(entry)?.authorId == entry.authorId
        ? _TurnKind.continuation
        : _TurnKind.response;
  }

  /// Preserve the selected post or reply exactly. Then show how the same
  /// author responded to someone, with another topic or post if available.
  List<Entry> examples(String person, {String? anchor}) {
    final pool = _samples[person];
    if (pool == null) return const [];
    final start = anchor == null ? pool.first : _visible[anchor];
    if (start == null || start.authorId != person) return const [];
    final result = [start];
    final roots = {_root(start)};
    final topics = {start.topic};
    final kinds = {_kind(start)};
    while (result.length < 3) {
      Entry? chosen;
      var best = -1;
      for (final entry in pool) {
        if (roots.contains(_root(entry))) continue;
        final kind = _kind(entry);
        // Only the mix of examples matters. Prefer a reply to someone else,
        // then an original post, then a topic the reader hasn't seen yet.
        final priority = switch (kind) {
          _TurnKind.response when !kinds.contains(kind) => 4,
          _TurnKind.post when !kinds.contains(kind) => 2,
          _ => 0,
        };
        final order = priority + (topics.contains(entry.topic) ? 0 : 1);
        if (order > best) {
          chosen = entry;
          best = order;
        }
      }
      if (chosen == null) break;
      roots.add(_root(chosen));
      topics.add(chosen.topic);
      kinds.add(_kind(chosen));
      result.add(chosen);
    }
    return result.length < 2 ? const [] : List.unmodifiable(result);
  }

  /// A second, independent example of this writer addressing somebody
  /// else. Keep the exact pair in the current public snapshot. Neither
  /// private appreciations nor guesses about the text influence selection.
  ({Entry source, Entry reply})? anotherExchange(Entry anchor) {
    if (!identical(_visible[anchor.id], anchor)) return null;
    final root = _root(anchor);
    final first = _visible[root]!;
    String? quotedRoot(Entry post) {
      final quote = _visible[post.quoteId];
      return quote == null ? null : _root(quote);
    }

    final previous = contextFor(anchor) ?? _visible[first.quoteId];
    final candidates = _toOthers[anchor.authorId];
    if (candidates == null) return null;
    for (final reply in candidates) {
      final topicRoot = _visible[reply.parent]!;
      if (topicRoot.id == root ||
          quotedRoot(topicRoot) == root ||
          quotedRoot(first) == topicRoot.id) {
        continue;
      }
      final source = contextFor(reply)!;
      if (source.authorId == previous?.authorId) continue;
      return (source: source, reply: reply);
    }
    return null;
  }

  /// Match only the author's own words. A quoted source or another user's
  /// prompt can supply context, but cannot cause a search match.
  List<Entry> feed(
    Set<String> following, {
    String query = '',
    String? person,
    bool repliesOnly = false,
    bool postsOnly = false,
  }) {
    if (following.isEmpty ||
        (person != null && !following.contains(person)) ||
        (postsOnly && repliesOnly)) {
      return const [];
    }
    final needle = query.trim().toLowerCase();
    return List.unmodifiable(
      _timeline.where(
        (entry) =>
            following.contains(entry.authorId) &&
            (person == null || person == entry.authorId) &&
            (!repliesOnly || entry.parent != null) &&
            (!postsOnly || entry.parent == null) &&
            (needle.isEmpty || entry.body.toLowerCase().contains(needle)),
      ),
    );
  }
}

enum _TurnKind { post, response, continuation }

/// Two turns after the contribution being read. Only explicit reply edges can
/// connect people. A chronological neighbour may be in a completely different
/// branch. The index and contribution must belong to this viewer's snapshot.
typedef PublicFollowUp78 = ({Entry answer, Entry? back});

PublicFollowUp78? conversationAfter78(
  Community board,
  CircleIndex visible,
  Entry own,
) {
  if (!identical(board.entries[own.id], own) || !visible.visible(own.id)) {
    return null;
  }
  final source = visible.contextFor(own);
  final peer = source?.authorId == own.authorId ? null : source?.authorId;
  final replies = board.replies[own.parent ?? own.id];
  if (replies == null) return null;
  final direct = <String, Entry>{};
  // Replies are oldest first. Prefer an exchange the writer returned to.
  // New unrelated comments cannot displace an established pair.
  for (final row in replies) {
    if (!row.created.isAfter(own.created)) continue;
    final to = visible.contextFor(row);
    if (to == null) continue;
    if (row.authorId == own.authorId) {
      if (identical(direct[to.id], to)) return (answer: to, back: row);
    } else if (identical(to, own) && (peer == null || row.authorId == peer)) {
      direct[row.id] = row;
    }
  }
  final first = direct.values.firstOrNull;
  return first == null ? null : (answer: first, back: null);
}
