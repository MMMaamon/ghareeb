part of 'network.dart';

/// Group hypothetical actions by the exact words they address. A response to
/// a comment must never migrate to the root if that comment goes away.
class _MoveChoice {
  const _MoveChoice(this.answer, this.previous);
  final Entry answer;
  final Entry? previous;
}

class _MoveGroup {
  const _MoveGroup(this.root, this.target, this.choices);
  final Entry root, target;
  final List<_MoveChoice> choices;
  DateTime get last => choices.firstOrNull?.answer.created ?? target.created;
  bool get varied =>
      choices.any((c) => c.answer.move != choices.first.answer.move);
  bool get changed => choices.any((c) => c.previous != null);
  bool matches(String query) =>
      query.isEmpty ||
      target.body.toLowerCase().contains(query) ||
      choices.any((c) => c.answer.body.toLowerCase().contains(query));

  /// Prefer two different actions, not the most popular action. Keep a
  /// matching reason visible even if the result was below the fold.
  List<_MoveChoice> samples(String query) {
    if (choices.length < 2) return choices;
    final first = query.isEmpty || target.body.toLowerCase().contains(query)
        ? choices.first
        : choices.firstWhere(
            (c) => c.answer.body.toLowerCase().contains(query),
            orElse: () => choices.first,
          );
    final second = choices.firstWhere(
      (c) => c.answer.move != first.answer.move,
      orElse: () => choices.firstWhere((c) => c != first),
    );
    return [first, second];
  }
}

/// A snapshot is scoped to one authenticated viewer and replaced on refresh.
/// Reuse its visibility walk across cards, action menus, profiles and threads.
final _bySnapshot = Expando<_MoveIndex>();
_MoveIndex _moveIndex(Community board) =>
    _bySnapshot[board] ??= _MoveIndex(board);

bool _eligibleMoveTarget(Entry e) =>
    e.move == null &&
    e.intent != PostIntent.listen &&
    !e.replyTargetUnavailable &&
    (e.parent == null
        ? e.kind == 'story' || e.kind == 'ask'
        : e.kind == 'reply');

bool _canMove(Community board, Entry target) =>
    board.me != null &&
    target.authorId != board.me!.id &&
    identical(board.entries[target.id], target) &&
    _moveIndex(board).eligible.contains(target.id);

Entry? _myMove(Community board, Entry target) =>
    _moveIndex(board).mine[target.id];
List<_MoveGroup> _moveGroups(Community board) => _moveIndex(board).all;

class _MoveIndex {
  final eligible = <String>{};
  // A testimony can refer to an earlier suggestion even after a revision.
  final suggestions = <String, Entry>{};
  final mine = <String, Entry>{};
  final byTarget = <String, _MoveGroup>{};
  late final List<_MoveGroup> all;

  _MoveIndex(Community board) {
    for (final root in board.threads) {
      final visible = {root.id: root};
      if (_eligibleMoveTarget(root)) eligible.add(root.id);
      final choices = <String, Map<String, _MoveChoice>>{
        if (root.invitesMoves) root.id: <String, _MoveChoice>{},
      };
      for (final reply in board.replies[root.id] ?? const <Entry>[]) {
        final target = visible[reply.replyTo ?? root.id];
        if (target == null ||
            reply.replyTargetUnavailable ||
            reply.kind != 'reply' ||
            reply.topic != root.topic ||
            !reply.created.isAfter(target.created)) {
          continue;
        }
        visible[reply.id] = reply;
        if (_eligibleMoveTarget(reply)) eligible.add(reply.id);
        if (reply.move == null ||
            !eligible.contains(target.id) ||
            reply.authorId == target.authorId) {
          continue;
        }
        suggestions[reply.id] = reply;
        final authors = choices.putIfAbsent(target.id, () => {});
        final prior = authors[reply.authorId];
        final prev = prior?.answer.move == reply.move
            ? prior?.previous
            : prior?.answer;
        authors[reply.authorId] = _MoveChoice(reply, prev);
        if (reply.authorId == board.me?.id) mine[target.id] = reply;
      }
      for (final item in choices.entries) {
        final sorted = item.value.values.toList()
          ..sort((a, b) {
            final time = b.answer.created.compareTo(a.answer.created);
            return time != 0 ? time : a.answer.id.compareTo(b.answer.id);
          });
        byTarget[item.key] = _MoveGroup(
          root,
          visible[item.key]!,
          List.unmodifiable(sorted),
        );
      }
    }
    final groups = byTarget.values.toList()
      ..sort((a, b) {
        final time = b.last.compareTo(a.last);
        return time != 0 ? time : a.target.id.compareTo(b.target.id);
      });
    all = List.unmodifiable(groups);
  }
}

Future<void> _writeMove(BuildContext context, Entry target) => _composeLive(
  context,
  parent: target.parent ?? target.id,
  replyTo: target.parent == null ? null : target.id,
  move: true,
);

enum _MoveScope {
  all,
  varied,
  changed,
  mine;

  bool accepts(_MoveGroup g, String user) => switch (this) {
    all => true,
    varied => g.varied,
    changed => g.changed,
    mine =>
      g.target.authorId == user ||
          g.choices.any((c) => c.answer.authorId == user),
  };
  String label(BuildContext context) => switch (this) {
    all => context.tr('الكل'),
    varied => context.tr('خطوات مختلفة'),
    changed => context.tr('اختيار اتغيّر'),
    mine => context.tr('شاركت فيها'),
  };
}
