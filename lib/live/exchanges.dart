part of 'network.dart';

/// A reply, the original listener's response to that exact reply, then
/// the same speaker's return. Never infer a turn from chronological proximity.
class _Exchange {
  const _Exchange(this.first, this.feedback, this.returned);
  final Entry first, feedback, returned;
}

_Exchange? _exchangeFor(Community board, Entry root) {
  final replies = board.replies[root.id];
  if (replies == null || replies.length < 3) return null;
  for (final answer in replies.reversed) {
    if (answer.replyTargetUnavailable || answer.authorId == root.authorId) {
      continue;
    }
    final feedback = board.entries[answer.replyTo];
    if (feedback == null ||
        feedback.replyTargetUnavailable ||
        feedback.parent != root.id ||
        feedback.authorId != root.authorId ||
        feedback.topic != root.topic ||
        !answer.created.isAfter(feedback.created)) {
      continue;
    }
    final first = board.entries[feedback.replyTo];
    if (first == null ||
        first.replyTo != null ||
        first.replyTargetUnavailable ||
        first.parent != root.id ||
        first.authorId != answer.authorId ||
        first.topic != root.topic ||
        answer.topic != root.topic ||
        !feedback.created.isAfter(first.created)) {
      continue;
    }
    return _Exchange(first, feedback, answer);
  }
  return null;
}

class _ExchangePreview extends StatelessWidget {
  const _ExchangePreview(this.exchange, this.hidden);
  final _Exchange exchange;
  final bool hidden;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget turn(String label, Entry entry, bool writer) {
      return Padding(
        padding: EdgeInsetsDirectional.only(
          start: writer ? 0 : 16,
          end: writer ? 16 : 0,
          bottom: 6,
        ),
        child: Material(
          borderRadius: BorderRadius.circular(14),
          color: writer ? c.primaryContainer : c.surfaceContainerLow,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _thread(context, entry.id, hidden: hidden),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!hidden)
                    _Who91(
                      entry,
                      ink: writer ? c.onPrimaryContainer : c.onSurface,
                    )
                  else
                    Text(
                      label,
                      style: TextStyle(
                        color: writer
                            ? c.onPrimaryContainer
                            : c.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  const SizedBox(height: 3),
                  _EntryWords(
                    entry,
                    child: Text(
                      entry.body,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      textDirection: contentDirection(entry.body, null),
                      style: TextStyle(
                        color: writer ? c.onPrimaryContainer : c.onSurface,
                        fontSize: 16,
                        height: 1.7,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        turn(context.tr('الردّ الأول'), exchange.first, true),
        turn(context.tr('تعقيب صاحب الموقف'), exchange.feedback, false),
        turn(context.tr('نفس الشخص ردّ تاني'), exchange.returned, true),
        if (hidden)
          TextButton.icon(
            key: ValueKey('live-return-${exchange.returned.id}'),
            onPressed: () => _profile(
              context,
              exchange.returned.authorId,
              revealed: !hidden,
              fromEntry: exchange.returned,
            ),
            icon: const Icon(Icons.forum_outlined, size: 19),
            label: Text(context.tr('شوف مواقف لنفس الشخص')),
          ),
      ],
    );
  }
}

/// Public exchanges are rebuilt from the visible board. Traverse the ordered
/// replies once so that withdrawing an ancestor also removes its descendants
/// from the excerpts. Never fall back to the host for an unavailable target.
List<Encounter> _publicReplies(Community board) {
  final result = <Encounter>[];
  for (final root in board.threads) {
    final visible = <String, Entry>{root.id: root};
    for (final answer in board.replies[root.id] ?? const <Entry>[]) {
      final prompt = visible[answer.replyTo ?? root.id];
      if (answer.replyTargetUnavailable ||
          prompt == null ||
          answer.topic != root.topic ||
          !answer.created.isAfter(prompt.created)) {
        continue;
      }
      visible[answer.id] = answer;
      if (answer.authorId == prompt.authorId) continue;
      result.add(
        Encounter(
          root: root,
          response: answer,
          replyTo: answer.replyTo == null ? null : prompt,
        ),
      );
    }
  }
  result.sort((a, b) {
    final time = b.response.created.compareTo(a.response.created);
    return time == 0 ? a.response.id.compareTo(b.response.id) : time;
  });
  return result;
}

/// Keep the latest direct interaction in each public discussion, including
/// exchanges under someone else's post, in either direction.
List<Encounter> _sharedWith(Community board, String person) {
  final viewer = board.me?.id;
  if (viewer == null || viewer == person) return const [];
  final roots = <String>{};
  return _publicReplies(board).where((turn) {
    final from = turn.prompt.authorId;
    final to = turn.response.authorId;
    return ((from == viewer && to == person) ||
            (from == person && to == viewer)) &&
        roots.add(turn.root.id);
  }).toList();
}

typedef _Contrast = ({Encounter first, Encounter second});

/// One card per responder, ordered by recency rather than engagement. Pair an
/// exact reply with a different discussion. Prefer a different topic and a
/// different listener when possible. A search hit must be one of the excerpts.
List<_Contrast> _contrasts(Community board, String query) {
  final rows = _publicReplies(board);
  final byAuthor = <String, List<Encounter>>{};
  final matches = <String, Encounter>{};
  for (final row in rows) {
    final writer = row.response.authorId;
    if (writer == board.me?.id) continue;
    (byAuthor[writer] ??= []).add(row);
    if (query.isEmpty ||
        row.prompt.body.toLowerCase().contains(query) ||
        row.response.body.toLowerCase().contains(query)) {
      matches.putIfAbsent(writer, () => row);
    }
  }
  final result = <_Contrast>[];
  for (final match in matches.entries) {
    final first = match.value;
    Encounter? second;
    int best = -1;
    for (final row in byAuthor[match.key]!) {
      if (row.root.id == first.root.id) continue;
      final difference =
          (row.root.topic != first.root.topic ? 2 : 0) +
          (row.prompt.authorId != first.prompt.authorId ? 1 : 0);
      if (difference > best) {
        best = difference;
        second = row;
        if (difference == 3) break;
      }
    }
    if (second != null) result.add((first: first, second: second));
  }
  return result;
}

class _ContrastCard extends StatelessWidget {
  const _ContrastCard({
    required super.key,
    required this.pair,
    required this.hidden,
  });
  final _Contrast pair;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final person = pair.first.response.authorId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MemberBar(memberId: person, hidden: hidden),
            const Divider(height: 18),
            _PublicDialogue(turn: pair.first, person: person, hidden: hidden),
            const SizedBox(height: 14),
            _PublicDialogue(turn: pair.second, person: person, hidden: hidden),
            TextButton(
              onPressed: () => _profile(context, person, revealed: !hidden),
              child: Text(context.tr('شوف مواقف لنفس الشخص')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reuse the same visual language in discovery and in a shared history.
/// Highlight the selected member's words, even when the reader answered last.
class _PublicDialogue extends ConsumerWidget {
  const _PublicDialogue({
    required this.turn,
    required this.person,
    required this.hidden,
    this.shared = false,
  });
  final Encounter turn;
  final String person;
  final bool hidden, shared;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final viewer = ref.watch(liveProvider.select((s) => s.me?.id));
    final topic = topics[turn.root.topic]!;
    final answer = turn.response;
    final peer = answer.authorId == person ? answer : turn.prompt;
    Widget words(Entry line) {
      final selected = line.authorId == person;
      final color = selected ? c.onPrimaryContainer : c.onSurface;
      return Container(
        margin: EdgeInsetsDirectional.only(
          start: selected ? 18 : 0,
          end: selected ? 0 : 18,
          top: 6,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? c.primaryContainer : c.surfaceContainerLow,
          borderRadius: BorderRadiusDirectional.only(
            topStart: Radius.circular(selected ? 14 : 4),
            topEnd: Radius.circular(selected ? 4 : 14),
            bottomStart: const Radius.circular(14),
            bottomEnd: const Radius.circular(14),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!hidden)
              _Who91(line, ink: selected ? color : c.onSurface)
            else
              Text(
                selected
                    ? line.id == answer.id
                          ? context.tr('ردّ نفس الشخص')
                          : context.tr('نفس الشخص')
                    : line.authorId == viewer
                    ? context.tr('أنت')
                    : context.tr('الطرف التاني'),
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: FontWeight.bold,
                  color: selected ? color : c.onSurfaceVariant,
                ),
              ),
            if (line.replyStyle case final style?) _StyleLine(style),
            _EntryWords(
              line,
              child: Text(
                line.body,
                key: ValueKey('live-dialogue-line-${answer.id}-${line.id}'),
                textDirection: contentDirection(line.body, null),
                maxLines: shared ? 6 : 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, height: 1.65, color: color),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: ValueKey('live-dialogue-open-${answer.id}'),
          onTap: () => _thread(context, answer.id, hidden: hidden),
          borderRadius: BorderRadius.circular(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 3,
                children: [
                  Text(
                    topic.label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: topicInk(context, topic),
                    ),
                  ),
                  Text(
                    _age(context, answer.created),
                    style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
                  ),
                ],
              ),
              words(turn.prompt),
              words(answer),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  context.tr('اقرأ الموقف كامل'),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: c.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (shared || peer.authorId != viewer) ...[
          const SizedBox(height: 6),
          _EntryActions(entryId: peer.id, inThread: true, hidden: hidden),
        ],
      ],
    );
  }
}

/// Answers are paired by the exact quoted entry, not just the discussion.
/// Reading a notification or replying elsewhere never clears the original.
List<Encounter> _toAnswer(Community board, String query) {
  final viewer = board.me?.id;
  if (viewer == null) return const [];
  final rows = _publicReplies(board);
  final answered = {
    for (final turn in rows)
      if (turn.response.authorId == viewer) turn.prompt.id,
  };
  return rows
      .where((row) {
        if (row.prompt.authorId != viewer ||
            answered.contains(row.response.id)) {
          return false;
        }
        return query.isEmpty ||
            row.response.body.toLowerCase().contains(query) ||
            row.prompt.body.toLowerCase().contains(query);
      })
      .toList(growable: false);
}

// Only shown when the author explicitly picked a public reply style.
Expression _styleExpression79(ReplyStyle style) => switch (style) {
  ReplyStyle.ask => Expression.understood,
  ReplyStyle.disagree => Expression.disagree,
  ReplyStyle.support => Expression.support,
  ReplyStyle.relate => Expression.same,
  ReplyStyle.rethink => Expression.perspective,
};

class _StyleLine extends StatelessWidget {
  const _StyleLine(this.style);
  final ReplyStyle style;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExpressionFace(_styleExpression79(style), size: 30),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              style.label,
              style: TextStyle(
                color: c.primary,
                fontSize: 14,
                height: 1.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
