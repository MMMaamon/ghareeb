part of 'network.dart';

class _UnderstandingExchange {
  const _UnderstandingExchange(this.target, this.check, this.answer);
  final Entry target, check;
  final Entry? answer;
  Entry get latest => answer ?? check;
  bool matches(String query) =>
      query.isEmpty ||
      target.body.toLowerCase().contains(query) ||
      check.body.toLowerCase().contains(query) ||
      (answer?.body.toLowerCase().contains(query) ?? false);
}

/// Acknowledgement is only possible on an exact visible chain. Do not use a
/// sibling, an implicit root after redaction, or a spectator's free reply.
class _UnderstandingIndex {
  final all = <_UnderstandingExchange>[];
  final byTarget = <String, List<_UnderstandingExchange>>{};
  final byCheck = <String, _UnderstandingExchange>{};
  final byAnswer = <String, _UnderstandingExchange>{};
  final eligible = <String>{};
  final asked = <String>{};

  _UnderstandingIndex(Community board) {
    for (final root in board.threads) {
      if (root.kind != 'story' && root.kind != 'ask') continue;
      final visible = <String, Entry>{root.id: root};
      eligible.add(root.id);
      final questions = <String, Entry>{};
      final answers = <String, Entry>{};
      for (final e in board.replies[root.id] ?? const <Entry>[]) {
        final parent = visible[e.replyTo ?? root.id];
        if (e.kind != 'reply' ||
            e.topic != root.topic ||
            parent == null ||
            e.replyTargetUnavailable ||
            !e.created.isAfter(parent.created)) {
          continue;
        }
        final intent = e.understanding;
        if (intent == null) {
          eligible.add(e.id);
        } else if (intent == Understanding.check) {
          if (parent.authorId == e.authorId || parent.understanding != null) {
            continue;
          }
          questions[e.id] = e;
          if (e.authorId == board.me?.id) asked.add(parent.id);
        } else {
          final check = questions[parent.id];
          if (check == null ||
              e.replyTo != check.id ||
              visible[check.replyTo ?? root.id]?.authorId != e.authorId) {
            continue;
          }
          answers.putIfAbsent(check.id, () => e);
        }
        visible[e.id] = e;
      }
      for (final question in questions.values) {
        all.add(
          _UnderstandingExchange(
            visible[question.replyTo ?? root.id]!,
            question,
            answers[question.id],
          ),
        );
      }
    }
    all.sort((a, b) {
      final c = b.latest.created.compareTo(a.latest.created);
      return c == 0 ? a.check.id.compareTo(b.check.id) : c;
    });
    for (final item in all) {
      byTarget.putIfAbsent(item.target.id, () => []).add(item);
      byCheck[item.check.id] = item;
      if (item.answer case final answer?) byAnswer[answer.id] = item;
    }
  }

  bool contains(String? id) =>
      byCheck.containsKey(id) || byAnswer.containsKey(id);
}

final _understandings = Expando<_UnderstandingIndex>();
_UnderstandingIndex _understandingIndex(Community board) =>
    _understandings[board] ??= _UnderstandingIndex(board);

bool _canUnderstand(Community board, Entry target, Understanding mode) {
  final me = board.me?.id;
  if (me == null ||
      target.authorId == me ||
      !identical(board.entries[target.id], target)) {
    return false;
  }
  final index = _understandingIndex(board);
  if (mode == Understanding.check) {
    return index.eligible.contains(target.id) &&
        !index.asked.contains(target.id);
  }
  final pair = index.byCheck[target.id];
  return pair != null && pair.target.authorId == me && pair.answer == null;
}

enum _UnderstandingScope {
  all,
  inbox,
  mine,
  answered;

  bool accepts(_UnderstandingExchange x, String me) => switch (this) {
    all => true,
    inbox => x.target.authorId == me && x.answer == null,
    mine => x.check.authorId == me,
    answered => x.answer != null,
  };
  String label(BuildContext context) => switch (this) {
    all => context.tr('كل الأسئلة'),
    inbox => context.tr('مستني ردّي'),
    mine => context.tr('سألت'),
    answered => context.tr('اتردّ عليها'),
  };
}

class _UnderstandingActions extends StatelessWidget {
  const _UnderstandingActions(this.check, this.hidden, this.disabled);
  final Entry check;
  final bool hidden, disabled;
  @override
  Widget build(BuildContext context) {
    Widget action(Understanding mode) {
      final key = ValueKey('live-understanding-${mode.name}-${check.id}');
      final callback = disabled
          ? null
          : () => _writeUnderstanding(context, check, mode, hidden: hidden);
      final text = Text(mode.label, textAlign: TextAlign.center);
      return mode == Understanding.confirm
          ? FilledButton.tonal(key: key, onPressed: callback, child: text)
          : OutlinedButton(key: key, onPressed: callback, child: text);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          action(Understanding.confirm),
          action(Understanding.clarify),
        ],
      ),
    );
  }
}

class _UnderstandingCard extends ConsumerWidget {
  const _UnderstandingCard({
    super.key,
    required this.item,
    required this.hidden,
    this.onOpen,
    this.actions = true,
  });
  final _UnderstandingExchange item;
  final bool hidden, actions;
  final ValueChanged<Entry>? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    if (board == null) return const SizedBox.shrink();
    final current = _understandingIndex(board).byCheck[item.check.id];
    if (current == null || current.target.id != item.target.id) {
      return const SizedBox.shrink();
    }
    final c = Theme.of(context).colorScheme;
    final viewer = board.me?.id;
    final check = current.check;
    final answer = current.answer;
    void open(Entry e) {
      if (onOpen != null) {
        onOpen!(e);
      } else {
        _thread(context, e.id, hidden: hidden);
      }
    }

    Widget turn(String role, Entry e, String caption) {
      final middle = role == 'check';
      final accent = middle ? c.tertiary : c.primary;
      final speaker = e.authorId == viewer
          ? context.tr('أنت')
          : hidden
          ? null
          : board.members[e.authorId]?.name;
      const radius = BorderRadius.all(Radius.circular(14));
      return Padding(
        padding: EdgeInsetsDirectional.only(
          start: middle ? 20 : 0,
          end: middle ? 0 : 12,
          bottom: 7,
        ),
        child: Material(
          color: Color.alphaBlend(
            accent.withValues(alpha: middle ? .085 : .046),
            c.surface,
          ),
          borderRadius: radius,
          child: InkWell(
            key: ValueKey('live-understanding-$role-${check.id}'),
            borderRadius: radius,
            onTap: () => open(e),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    speaker == null ? caption : '$speaker · $caption',
                    style: TextStyle(
                      color: accent,
                      height: 1.55,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    e.body,
                    textDirection: contentDirection(e.body, null),
                    style: TextStyle(
                      color: c.onSurface,
                      fontSize: 16,
                      height: 1.6,
                    ),
                    maxLines: actions ? 5 : 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (actions) ...[
          _MemberBar(
            memberId: check.authorId,
            time: check.created,
            fromEntry: check,
            hidden: hidden,
            maskedLabel: Understanding.check.label,
          ),
          const SizedBox(height: 6),
        ],
        turn('target', current.target, context.tr('الكلام الأصلي')),
        turn(
          'check',
          check,
          check.authorId == viewer
              ? context.tr('اللي فهمته')
              : context.tr('اللي فهمه'),
        ),
        if (answer != null)
          turn(
            'answer',
            answer,
            answer.understanding == Understanding.confirm
                ? context.tr('أكّد قصده')
                : context.tr('وضّح قصده'),
          )
        else if (actions && current.target.authorId == viewer)
          Text(
            context.tr('مستني توضيحك'),
            style: TextStyle(color: c.onSurfaceVariant, fontSize: 14),
          ),
        if (actions) ...[
          _EntryActions(
            entryId: current.latest.id,
            inThread: true,
            hidden: hidden,
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: ValueKey('live-understanding-open-${check.id}'),
              onPressed: () => open(current.latest),
              child: Text(context.tr('اقرأ النقاش كامل')),
            ),
          ),
        ],
      ],
    );
    if (!actions) return content;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: content,
      ),
    );
  }
}

bool _validUnderstandingEvent(
  Community board,
  Json event,
  Set<String> watched,
) {
  final kind = event['kind'];
  if (kind != 'reply' && kind != 'watch') return true;
  final e = board.entries[event['post']];
  if (e == null || e.understanding == null) return true;
  if (e.authorId != event['actor'] ||
      e.authorId == board.me?.id ||
      !_understandingIndex(board).contains(e.id)) {
    return false;
  }
  return kind == 'watch'
      ? watched.contains(e.parent)
      : board.entries[e.replyTo ?? e.parent]?.authorId == board.me?.id;
}
