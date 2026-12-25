part of 'network.dart';

/// A small label for a choice, not an assessment of the author.
class _MoveLabel extends StatelessWidget {
  const _MoveLabel(this.move);
  final FirstMove move;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        '${context.tr("أول خطوة")} · ${move.label}',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          height: 1.55,
          color: c.primary,
        ),
      ),
    );
  }
}

void _compareMoves(
  BuildContext context,
  _MoveGroup group,
  String viewer,
  bool hidden,
) {
  if (!canOpenPage(context)) return;
  pushPage<void>(
    context,
    (_) => _MoveComparison(
      viewer: viewer,
      target: group.target.id,
      author: group.target.authorId,
      root: group.root.id,
      hidden: hidden,
    ),
    private: true,
  );
}

class _MoveControls extends ConsumerWidget {
  const _MoveControls(this.group, this.hidden, {this.inside = false});
  final _MoveGroup group;
  final bool hidden, inside;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final board = s.board;
    final e = group.target;
    if (board == null || s.me == null || !identical(board.entries[e.id], e)) {
      return const SizedBox.shrink();
    }
    final mine = _myMove(board, e);
    final write = _canMove(board, e);
    final compare = !inside && group.choices.isNotEmpty;
    if (!compare && !write) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          context.tr('لسّه محدّش شارك بخطوة هنا.'),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.6,
          ),
        ),
      );
    }
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (write)
          FilledButton.tonal(
            key: ValueKey('live-move-write-${e.id}'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            onPressed: s.busy ? null : () => _writeMove(context, e),
            child: Text(
              mine == null
                  ? context.tr('لو أنا مكانك')
                  : context.tr('راجع اختيارك'),
            ),
          ),
        if (compare)
          TextButton(
            key: ValueKey('live-move-compare-${e.id}'),
            onPressed: () => _compareMoves(context, group, s.me!.id, hidden),
            child: Text(
              group.choices.length > 1
                  ? context.tr('قارن الخطوات')
                  : context.tr('افتح الاختيارات'),
            ),
          ),
        if (inside && mine != null)
          Text(
            '${context.tr("اختيارك")} · ${mine.move!.label}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
      ],
    );
  }
}

class _MoveSource extends StatelessWidget {
  const _MoveSource(this.group, this.hidden, {this.full = false});
  final _MoveGroup group;
  final bool hidden, full;
  @override
  Widget build(BuildContext context) {
    final e = group.target;
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MemberBar(
          memberId: e.authorId,
          time: e.created,
          fromEntry: e,
          hidden: hidden,
        ),
        const SizedBox(height: 4),
        InkWell(
          key: ValueKey('live-move-read-target-${e.id}'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => _thread(context, e.id, hidden: hidden),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  e.parent == null
                      ? context.tr('أول خطوة على الموقف ده')
                      : context.tr('أول خطوة على الردّ ده'),
                  style: TextStyle(
                    fontSize: 14,
                    color: c.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                _EntryWords(
                  e,
                  child: Text(
                    e.body,
                    textDirection: contentDirection(e.body, null),
                    maxLines: full ? null : 4,
                    overflow: full ? null : TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.65,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!full || group.choices.isNotEmpty)
          _MoveControls(group, hidden, inside: full),
      ],
    );
  }
}

/// Only the move writer chooses the label and the words that appear below it.
/// Show the previous explanation in context, even after a change of mind.
class _MoveReason extends StatelessWidget {
  const _MoveReason(
    this.choice,
    this.position,
    this.hidden, {
    this.full = false,
  });
  final _MoveChoice choice;
  final int position;
  final bool hidden, full;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final answer = choice.answer;
    final previous = choice.previous;
    final accent = position.isOdd ? c.primary : c.tertiary;
    final number = MaterialLocalizations.of(context).formatDecimal(position);
    final radius = BorderRadius.circular(16);
    return Material(
      key: ValueKey('live-move-answer-${answer.id}'),
      color: full
          ? c.surface
          : Color.alphaBlend(accent.withValues(alpha: .054), c.surface),
      borderRadius: radius,
      child: Padding(
        padding: EdgeInsets.fromLTRB(full ? 16 : 12, 8, full ? 16 : 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (full || !hidden)
              _MemberBar(
                memberId: answer.authorId,
                time: answer.created,
                fromEntry: answer,
                hidden: hidden,
                maskedLabel: context.tr('مشارك {0}', [number]),
              ),
            if (previous != null && full) ...[
              const SizedBox(height: 6),
              Material(
                color: c.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  key: ValueKey('live-move-before-${previous.id}'),
                  onTap: () => _thread(context, previous.id, hidden: hidden),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${context.tr("اختيار سابق")} · ${previous.move!.label}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: c.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _EntryWords(
                          previous,
                          child: Text(
                            previous.body,
                            textDirection: contentDirection(
                              previous.body,
                              null,
                            ),
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.6,
                              color: c.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            InkWell(
              key: ValueKey('live-move-read-${answer.id}'),
              borderRadius: radius,
              onTap: () => _thread(context, answer.id, hidden: hidden),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          answer.move!.label,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.5,
                            color: accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (previous != null)
                          Text(
                            full
                                ? context.tr('الاختيار الحالي')
                                : context.tr('غيّر اختياره'),
                            style: TextStyle(
                              fontSize: 14,
                              color: c.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _EntryWords(
                      answer,
                      child: Text(
                        answer.body,
                        textDirection: contentDirection(answer.body, null),
                        maxLines: full ? null : 4,
                        overflow: full ? null : TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, height: 1.65),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _EntryActions(entryId: answer.id, inThread: true, hidden: hidden),
          ],
        ),
      ),
    );
  }
}

class _MoveCard extends StatelessWidget {
  const _MoveCard({
    super.key,
    required this.group,
    required this.hidden,
    required this.query,
  });
  final _MoveGroup group;
  final bool hidden;
  final String query;
  @override
  Widget build(BuildContext context) {
    final choices = group.samples(query);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MoveSource(group, hidden),
            if (choices.isNotEmpty) ...[
              const SizedBox(height: 6),
              for (final (i, choice) in choices.indexed) ...[
                if (i > 0) const SizedBox(height: 8),
                _MoveReason(choice, group.choices.indexOf(choice) + 1, hidden),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// This page keeps only IDs. Every refresh recomputes permissions, current
/// choices and previous reasons from the same viewer's newest snapshot.
class _MoveComparison extends ConsumerStatefulWidget {
  const _MoveComparison({
    required this.target,
    required this.root,
    required this.author,
    required this.viewer,
    required this.hidden,
  });
  final String target, root, author, viewer;
  final bool hidden;
  @override
  ConsumerState<_MoveComparison> createState() => _MoveComparisonState();
}

class _MoveComparisonState extends ConsumerState<_MoveComparison> {
  late bool hidden = widget.hidden;
  bool closed = false;
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final board = s.board;
    final group = board == null
        ? null
        : _moveIndex(board).byTarget[widget.target];
    if (group == null ||
        s.me?.id != widget.viewer ||
        group.root.id != widget.root ||
        group.target.authorId != widget.author ||
        group.choices.isEmpty ||
        closed) {
      if (!closed) {
        closed = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && ModalRoute.of(context)?.isCurrent == true) {
            closePage(context);
          }
        });
      }
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: TextButton(
              onPressed: () => closePage(context),
              child: Text(context.tr('رجوع')),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      key: ValueKey('live-move-comparison-${widget.target}'),
      appBar: AppBar(
        leading: BackButton(
          key: const ValueKey('live-move-back'),
          onPressed: () => closePage(context),
        ),
        title: Text(context.tr('قارن الخطوات')),
        actions: [
          if (widget.hidden)
            IconButton(
              tooltip: hidden
                  ? context.tr('إظهار الألقاب')
                  : context.tr('إخفاء الألقاب'),
              onPressed: () => setState(() => hidden = !hidden),
              icon: Icon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: RefreshIndicator(
              onRefresh: ref.read(liveProvider.notifier).refresh,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 56),
                itemCount: group.choices.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Paper(
                        child: _MoveSource(group, hidden, full: true),
                      ),
                    );
                  }
                  final choice = group.choices[i - 1];
                  return Padding(
                    key: ValueKey(choice.answer.id),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _MoveReason(choice, i, hidden, full: true),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
