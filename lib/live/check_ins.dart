part of 'network.dart';

class _CareTurn {
  const _CareTurn(this.source, this.question, this.update);
  final Entry source, question;
  final Entry? update;
  Entry get latest => update ?? question;
  Entry? writtenBy(String person) => question.authorId == person
      ? question
      : update?.authorId == person
      ? update
      : null;
}

/// Use only the viewer's current board. A missing intermediate reply invalidates
/// descendants for the purposes of pairing and attribution. No quote copies.
class _CareIndex {
  final all = <_CareTurn>[];
  final byQuestion = <String, _CareTurn>{}, byUpdate = <String, _CareTurn>{};
  final bySource = <String, List<_CareTurn>>{};
  final eligible = <String>{};
  final asked = <String>{};

  _CareIndex(Community board) {
    for (final root in board.threads) {
      if (root.kind != 'story' && root.kind != 'ask') continue;
      final turns = <String, Entry>{root.id: root};
      final questions = <String, Entry>{};
      final updates = <String, Entry>{};
      final taken = <(String, String)>{};
      if (root.intent != PostIntent.listen) eligible.add(root.id);
      for (final e in board.replies[root.id] ?? const <Entry>[]) {
        final to = turns[e.replyTo ?? root.id];
        if (to == null ||
            e.replyTargetUnavailable ||
            e.kind != 'reply' ||
            e.parent != root.id ||
            e.topic != root.topic ||
            !e.created.isAfter(to.created)) {
          continue;
        }
        switch (e.checkIn) {
          case null:
            eligible.add(e.id);
          case CheckIn.ask:
            if (e.authorId == to.authorId ||
                !eligible.contains(to.id) ||
                !taken.add((e.authorId, to.id))) {
              continue;
            }
            questions[e.id] = e;
            if (board.me?.id == e.authorId) asked.add(to.id);
          case CheckIn.update:
            final question = questions[to.id];
            if (question == null ||
                e.replyTo != question.id ||
                turns[question.replyTo ?? root.id]?.authorId != e.authorId ||
                updates.containsKey(question.id)) {
              continue;
            }
            updates[question.id] = e;
        }
        turns[e.id] = e;
      }
      for (final q in questions.values) {
        all.add(_CareTurn(turns[q.replyTo ?? root.id]!, q, updates[q.id]));
      }
    }
    all.sort((a, b) {
      final c = b.latest.created.compareTo(a.latest.created);
      return c == 0 ? a.question.id.compareTo(b.question.id) : c;
    });
    for (final row in all) {
      byQuestion[row.question.id] = row;
      if (row.update case final e?) byUpdate[e.id] = row;
      bySource.putIfAbsent(row.source.id, () => []).add(row);
    }
  }
  bool contains(String? id) =>
      byQuestion.containsKey(id) || byUpdate.containsKey(id);

  List<_CareTurn> contributions(String person) {
    final rows = all.where((row) => row.writtenBy(person) != null).toList();
    // Order by this member's own contributions. Receiving a question or
    // somebody else's response never counts as something a person did.
    rows.sort((a, b) {
      final x = a.writtenBy(person)!, y = b.writtenBy(person)!;
      final c = y.created.compareTo(x.created);
      return c == 0 ? x.id.compareTo(y.id) : c;
    });
    return rows;
  }
}

final _careCache = Expando<_CareIndex>();
_CareIndex _careIndex(Community board) =>
    _careCache[board] ??= _CareIndex(board);

bool _canCheckIn(Community board, Entry target, CheckIn mode) {
  final me = board.me?.id;
  if (me == null ||
      target.authorId == me ||
      !identical(board.entries[target.id], target)) {
    return false;
  }
  final idx = _careIndex(board);
  if (mode == CheckIn.ask) {
    return idx.eligible.contains(target.id) && !idx.asked.contains(target.id);
  }
  final row = idx.byQuestion[target.id];
  return row != null && row.source.authorId == me && row.update == null;
}

bool _validCareActivity(Community board, Json event, Set<String> watched) {
  final kind = event['kind'];
  if (kind != 'reply' && kind != 'watch') return true;
  final e = board.entries[event['post']];
  if (e == null || e.checkIn == null) return true;
  if (e.authorId != event['actor'] || board.me?.id == e.authorId) return false;
  final idx = _careIndex(board);
  final row = idx.byQuestion[e.id] ?? idx.byUpdate[e.id];
  if (row == null) return false;
  final recipient = e.checkIn == CheckIn.ask
      ? row.source.authorId
      : row.question.authorId;
  return kind == 'watch'
      ? watched.contains(e.parent) && recipient != board.me?.id
      : recipient == board.me?.id;
}

Future<bool> _toggleLater(
  BuildContext context,
  WidgetRef ref,
  Entry target,
) async {
  if (!context.mounted || !_readCommunity72(ref)) return false;
  final state = ref.read(liveProvider);
  final b = state.board;
  if (state.busy || b == null || !_canCheckIn(b, target, CheckIn.ask)) {
    return false;
  }
  final add = !state.later.contains(target.id);
  return _act(
    context,
    ref,
    'later',
    {'post': target.id, 'enabled': add},
    success: add
        ? context.tr('اتحفظت في «أسأل بعدين». إنت بس اللي شايفها.')
        : context.tr('اتشالت من «أسأل بعدين».'),
  );
}

class _CareTag extends StatelessWidget {
  const _CareTag(this.intent);
  final CheckIn intent;
  @override
  Widget build(BuildContext context) => Text(
    intent == CheckIn.ask ? intent.label : context.tr('رجع يحكي اللي حصل'),
    style: TextStyle(
      color: Theme.of(context).colorScheme.primary,
      fontWeight: FontWeight.w700,
      fontSize: 14,
      height: 1.6,
    ),
  );
}
