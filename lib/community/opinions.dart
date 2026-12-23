import '../data/models.dart';
import '../data/post_intent.dart';
import 'circle.dart';

/// Direct replies to the same words, resolved from one reader's snapshot.
/// A comment can be a source in its own right. Votes, private invitations
/// and the names of the participants never affect the selection or order.
final class OpinionIndex {
  OpinionIndex(Community board, CircleIndex circle) {
    final viewer = board.me?.id;
    if (viewer == null || !board.members.containsKey(viewer)) {
      topics = const [];
      return;
    }

    // CircleIndex has already checked ancestry, including quoted discussions.
    // Resolve each direct edge just once, even for very deep conversations.
    final byAuthor = <String, Map<String, Entry>>{};
    for (final entry in board.entries.values) {
      if (!circle.visible(entry.id)) continue;
      final target = circle.contextFor(entry);
      if (entry.parent != null) {
        if (target == null || !identical(board.entries[target.id], target)) {
          continue;
        }
        _targets[entry.id] = target;
      }
      final root = board.entries[entry.parent ?? entry.id];
      if (root == null || root.intent == PostIntent.listen) continue;
      _activity[entry.id] = entry.created;
      if (target == null || entry.authorId == target.authorId) continue;

      final authors = byAuthor[target.id] ??= {};
      final previous = authors[entry.authorId];
      if (previous == null || _newestFirst(entry, previous) < 0) {
        authors[entry.authorId] = entry;
      }
    }

    // Only the author of the exact prompt can close this particular pair.
    // Keep a return attached to its reply even when a later contribution
    // by that speaker replaces the original in the comparison.
    for (final link in _targets.entries) {
      final response = board.entries[link.key]!;
      final source = link.value;
      if (response.authorId == source.authorId) continue;
      final back = byAuthor[response.id]?[source.authorId];
      if (back != null) _returns[response.id] = back;
    }

    final grouped = <Entry>[];
    for (final group in byAuthor.entries) {
      final source = board.entries[group.key]!;
      final rows = group.value.values.toList()..sort(_newestFirst);
      _responses[source.id] = List.unmodifiable(rows);
      // Only displayed responses and their own returns can move a group
      // forward. Another branch in the same thread cannot do so.
      var latest = rows.first.created;
      for (final row in rows) {
        final back = _returns[row.id];
        if (back != null && back.created.isAfter(latest)) {
          latest = back.created;
        }
      }
      _activity[source.id] = latest;
      if (rows.length >= 2) grouped.add(source);
    }
    grouped.sort((a, b) {
      final order = newest(b.id).compareTo(newest(a.id));
      return order == 0 ? a.id.compareTo(b.id) : order;
    });
    topics = List.unmodifiable(grouped);
  }

  final _targets = <String, Entry>{};
  final _responses = <String, List<Entry>>{};
  final _returns = <String, Entry>{};
  final _activity = <String, DateTime>{};

  /// Sources with at least two distinct people other than the source author.
  late final List<Entry> topics;

  static int _newestFirst(Entry a, Entry b) {
    final order = b.created.compareTo(a.created);
    return order == 0 ? a.id.compareTo(b.id) : order;
  }

  /// Available even if only one other person has replied so far.
  List<Entry> responses(String sourceId) => _responses[sourceId] ?? const [];

  Entry? returns(String replyId) => _returns[replyId];

  /// The exact visible addressee, including when only listening was requested.
  Entry? targetFor(String replyId) => _targets[replyId];

  /// This checks the source only. Invitation recipients must separately be
  /// mutual contacts who can still see the source at send time.
  bool canInvite(String id) => _activity.containsKey(id);

  /// For a visible eligible source with no replies, use its own timestamp.
  DateTime newest(String sourceId) =>
      _activity[sourceId] ?? (throw StateError('Unavailable opinion source'));
}
