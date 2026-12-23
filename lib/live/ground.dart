part of 'network.dart';

/// A complete visible exchange in the local playground. The third turn
/// belongs to the initial speaker. It never counts as the other person's view.
class _GroundTurn {
  const _GroundTurn(this.source, this.split, this.follow);
  final Entry source, split;
  final Entry? follow;
  Entry get latest => follow ?? split;
  Entry? writtenBy(String id) => split.authorId == id
      ? split
      : follow?.authorId == id
      ? follow
      : null;

  bool matches(String query) =>
      query.isEmpty ||
      [
        source,
        split,
        if (follow case final e?) e,
      ].any((e) => e.body.toLowerCase().contains(query));
}

int _byNewest(Entry a, Entry b) {
  final time = b.created.compareTo(a.created);
  return time == 0 ? a.id.compareTo(b.id) : time;
}

class _GroundIndex {
  final all = <_GroundTurn>[];
  final bySplit = <String, _GroundTurn>{};
  final byFollow = <String, _GroundTurn>{};
  final eligible = <String>{};
  final written = <String>{};

  _GroundIndex(Community board) {
    for (final root in board.threads) {
      if (root.kind != 'story' && root.kind != 'ask') continue;
      if (root.intent != PostIntent.listen) eligible.add(root.id);
      final branch = {root.id: root};
      final splits = <String, Entry>{};
      final answers = <String, Entry>{};
      final seen = <(String, String)>{};
      for (final e in board.replies[root.id] ?? const <Entry>[]) {
        final to = branch[e.replyTo ?? root.id];
        if (e.replyTargetUnavailable ||
            e.parent != root.id ||
            e.kind != 'reply' ||
            e.topic != root.topic ||
            to == null ||
            !e.created.isAfter(to.created)) {
          continue;
        }
        switch (e.ground) {
          case null:
            eligible.add(e.id);
          case Ground.split:
            if (!eligible.contains(to.id) ||
                to.authorId == e.authorId ||
                e.body.split('\n\n').length != 2 ||
                !seen.add((e.authorId, to.id))) {
              continue;
            }
            splits[e.id] = e;
            if (e.authorId == board.me?.id) written.add(to.id);
          case Ground.follow:
            final split = splits[to.id];
            if (split == null ||
                e.replyTo != to.id ||
                branch[split.replyTo ?? root.id]?.authorId != e.authorId ||
                answers.containsKey(to.id)) {
              continue;
            }
            answers[to.id] = e;
        }
        branch[e.id] = e;
      }
      for (final e in splits.values) {
        final item = _GroundTurn(
          branch[e.replyTo ?? root.id]!,
          e,
          answers[e.id],
        );
        bySplit[e.id] = item;
        if (item.follow case final answer?) byFollow[answer.id] = item;
        all.add(item);
      }
    }
    all.sort((a, b) => _byNewest(a.latest, b.latest));
  }
  _GroundTurn? turn(String? id) => bySplit[id] ?? byFollow[id];
  bool contains(String? id) => turn(id) != null;
}

final _groundCache = Expando<_GroundIndex>();
_GroundIndex _groundIndex(Community board) =>
    _groundCache[board] ??= _GroundIndex(board);

bool _canGround(Community board, Entry target, Ground mode) {
  final me = board.me?.id;
  if (me == null ||
      me == target.authorId ||
      !identical(board.entries[target.id], target)) {
    return false;
  }
  final index = _groundIndex(board);
  if (mode == Ground.split) {
    return index.eligible.contains(target.id) &&
        !index.written.contains(target.id);
  }
  final turn = index.bySplit[target.id];
  return turn != null && turn.source.authorId == me && turn.follow == null;
}

bool _validGroundActivity(Community b, Json a, Set<String> watched) {
  if (a['kind'] != 'reply' && a['kind'] != 'watch') return true;
  final e = b.entries[a['post']];
  if (e == null || e.ground == null) return true;
  final row = _groundIndex(b).turn(e.id);
  if (row == null || e.authorId != a['actor'] || e.authorId == b.me?.id) {
    return false;
  }
  final to = e.ground == Ground.split
      ? row.source.authorId
      : row.split.authorId;
  return a['kind'] == 'watch'
      ? watched.contains(e.parent) && to != b.me?.id
      : to == b.me?.id;
}

// Feed and visible cards share the same ancestry check and chronological
// order. Every snapshot has its own index, including after a persona switch.
final _recentByReply = Expando<Map<String, Encounter>>();
Map<String, Encounter> _recentIndex(Community board) =>
    _recentByReply[board] ??= {
      for (final row in _publicReplies(board)) row.response.id: row,
    };

/// Keep just the most recent visible two-person reply per conversation.
/// Search only the text we show, never an unrelated message in that thread.
typedef _Recent = ({Entry source, Entry reply, _GroundTurn? ground});
List<_Recent> _recentTurns(Community board, String query, bool splitsOnly) {
  final index = _groundIndex(board);
  if (splitsOnly) {
    return [
      for (final g in index.all)
        if (g.matches(query)) (source: g.source, reply: g.latest, ground: g),
    ];
  }
  final seen = <String>{};
  final rows = <_Recent>[];
  for (final e in _recentIndex(board).values) {
    final ground = index.turn(e.response.id);
    if ((e.response.ground != null && ground == null) ||
        (e.prompt.ground != null && !index.contains(e.prompt.id)) ||
        !seen.add(e.root.id)) {
      continue;
    }
    if (query.isNotEmpty &&
        !(ground?.matches(query) ??
            [
              e.prompt,
              e.response,
            ].any((p) => p.body.toLowerCase().contains(query)))) {
      continue;
    }
    rows.add((source: e.prompt, reply: e.response, ground: ground));
  }
  return rows;
}

typedef _PersonalTurn = ({Entry own, _CareTurn? care, _GroundTurn? ground});
List<_PersonalTurn> _personalTurns(Community b, String person) {
  final rows = <_PersonalTurn>[
    for (final row in _careIndex(b).contributions(person))
      (own: row.writtenBy(person)!, care: row, ground: null),
    for (final row in _groundIndex(b).all)
      if (row.writtenBy(person) case final entry?)
        (own: entry, care: null, ground: row),
  ];
  rows.sort((a, b) => _byNewest(a.own, b.own));
  return rows;
}

class _GroundText extends StatelessWidget {
  const _GroundText(this.entry, {this.compact = false});
  final Entry entry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    Widget words(String body) => Text(
      body,
      textDirection: contentDirection(body, null),
      maxLines: compact ? 3 : null,
      overflow: compact ? TextOverflow.ellipsis : null,
      style: const TextStyle(fontSize: 16, height: 1.65),
    );
    Widget passage(String caption, String body, Color accent) => Container(
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(width: 3, color: accent.withValues(alpha: .55)),
        ),
      ),
      padding: const EdgeInsetsDirectional.only(start: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            caption,
            style: TextStyle(
              fontSize: 14,
              height: 1.55,
              color: accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          words(body),
        ],
      ),
    );
    final parts = entry.body.split('\n\n');
    if (entry.ground == Ground.follow) {
      return passage(Ground.follow.label, entry.body, color.primary);
    }
    if (entry.ground != Ground.split || parts.length != 2) {
      return words(entry.body);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        passage(context.tr('متفق معاك في'), parts.first, color.primary),
        const SizedBox(height: 12),
        passage(context.tr('هتصرّف بشكل مختلف'), parts.last, color.tertiary),
      ],
    );
  }
}
