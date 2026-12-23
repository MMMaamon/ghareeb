import '../data/models.dart';
import 'circle.dart';
import 'encounters.dart';

/// Two separate conversations in which the same people swap who starts.
final class RolePair {
  const RolePair(this.started, this.answered);
  final Encounter started, answered;
  String get first => started.root.authorId;
  String get second => answered.root.authorId;
  RolePair focus(String person) =>
      person == second ? RolePair(answered, started) : this;

  bool includes(String id) => first == id || second == id;
  (String, String) get id =>
      first.compareTo(second) < 0 ? (first, second) : (second, first);
}

/// This index is built entirely from currently visible public text. The
/// authored topic and explicit reply links are the only signals. A reply to a
/// different commenter in the same post cannot stand in for a reply to its host.
List<RolePair> rolePairs(Community board, CircleIndex circle) {
  final direct = <(String, String), Encounter>{};
  final returns = <String, Entry>{};
  final ordered =
      board.entries.values
          .where((e) => e.parent != null && circle.visible(e.id))
          .toList()
        ..sort((a, b) {
          final byAge = b.created.compareTo(a.created);
          return byAge != 0 ? byAge : a.id.compareTo(b.id);
        });
  for (final reply in ordered) {
    final source = circle.contextFor(reply);
    if (source == null || source.authorId == reply.authorId) continue;
    if (source.parent != null) {
      if (board.entries[source.parent]?.authorId == reply.authorId) {
        returns.putIfAbsent(source.id, () => reply);
      }
      continue;
    }
    final key = (source.authorId, reply.authorId);
    direct.putIfAbsent(
      key,
      () =>
          Encounter(root: source, response: reply, followUp: returns[reply.id]),
    );
  }
  final seen = <(String, String)>{};
  final pairs = <RolePair>[];
  for (final row in direct.entries) {
    final opposite = direct[(row.key.$2, row.key.$1)];
    if (opposite == null) continue;
    final pair = RolePair(row.value, opposite);
    if (seen.add(pair.id)) pairs.add(pair);
  }
  // Start the discovery reader with other people's conversations. The
  // personal filter and the viewer's profile still show both sides of theirs.
  final me = board.me?.id;
  if (me == null) return const [];
  return List.unmodifiable([
    ...pairs.where((p) => !p.includes(me)),
    ...pairs.where((p) => p.includes(me)),
  ]);
}
