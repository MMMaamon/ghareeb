part of 'network.dart';

/// Show all five gestures without a hidden horizontal scroll. The picker,
/// tooltips, and screen reader always use the full private reaction.
class _ExpressionRow79 extends StatelessWidget {
  const _ExpressionRow79({
    required this.entry,
    required this.selected,
    required this.choose,
  });
  final String entry;
  final ImpactKind? selected;
  final ValueChanged<ImpactKind>? choose;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final dark = c.brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, box) {
        final unit = MediaQuery.textScalerOf(context).scale(14) / 14;
        final w = box.maxWidth / unit;
        final ar = Localizations.localeOf(context).languageCode == 'ar';
        final count = w >= (ar ? 285 : 445)
            ? 5
            : w >= 175
            ? 3
            : w >= 115
            ? 2
            : 1;
        Widget tile(ImpactKind kind) {
          final on = selected == kind;
          final label = w < (ar ? 465 : 690)
              ? switch (kind) {
                  ImpactKind.understood => context.tr('فاهمني'),
                  ImpactKind.perspective => context.tr('غيّرت رأيي'),
                  ImpactKind.support => context.tr('سندتني'),
                  _ => kind.label,
                }
              : kind.label;
          final shade = kind.expression.accent;
          final shape = RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: on
                ? BorderSide(color: c.primary, width: 1.5)
                : BorderSide.none,
          );
          final target = 'direct70-$entry-${kind.name}';
          void tap() => choose?.call(kind);
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Semantics(
                button: true,
                selected: on,
                enabled: choose != null,
                label: kind.label,
                hint: on
                    ? context.tr('إلغاء التقدير')
                    : context.tr(
                        'صاحب الكلام بس هيشوف لقبك وتفاعلك. تقدر تغيّره أو تشيله.',
                      ),
                onTap: choose == null ? null : tap,
                excludeSemantics: true,
                child: Tooltip(
                  message: on
                      ? '${kind.label} · ${context.tr("إلغاء التقدير")}'
                      : kind.label,
                  child: Material(
                    shape: shape,
                    color: on
                        ? c.primaryContainer
                        : Color.alphaBlend(
                            shade.withValues(alpha: dark ? .16 : .078),
                            c.surface,
                          ),
                    child: InkWell(
                      customBorder: shape,
                      key: ValueKey(target),
                      onTap: choose == null ? null : tap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 1,
                          vertical: 5,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                _ImpactPose(
                                  kind,
                                  size: w > 385 ? 42 : 36,
                                  active: on,
                                ),
                                if (on)
                                  PositionedDirectional(
                                    end: -6,
                                    bottom: -1,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: c.surface,
                                      ),
                                      child: Icon(
                                        Icons.check_circle_rounded,
                                        size: 16,
                                        color: c.primary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                height: 1.4,
                                fontSize: 14,
                                fontWeight: on
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: on ? c.onPrimaryContainer : c.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        const kinds = ImpactKind.values;
        return Column(
          children: [
            for (int i = 0; i < kinds.length; i += count) ...[
              if (i > 0) const SizedBox(height: 4),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final kind in kinds.skip(i).take(count)) tile(kind),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// The reaction belongs only to the writer and reader. The optional second
/// conversation is a projection of unrelated public words, never a broadcast
/// of the user's choice. Opening it also leaves the public composer blank.
class _ReactionNext79 extends ConsumerStatefulWidget {
  const _ReactionNext79({
    required super.key,
    required this.entry,
    required this.viewer,
    required this.onWrite,
  });
  final Entry entry;
  final String viewer;
  final VoidCallback? onWrite;

  @override
  ConsumerState<_ReactionNext79> createState() => _ReactionNextState79();
}

class _ReactionNextState79 extends ConsumerState<_ReactionNext79> {
  (_Origin78, _Origin78)? _opened;

  bool _current(Entry source, Entry reply) {
    if (!mounted || !canOpenPage(context)) return false;
    final state = ref.read(liveProvider);
    final board = state.board;
    if (!state.signedIn || state.me?.id != widget.viewer || board == null) {
      return false;
    }
    for (final row in [widget.entry, source, reply]) {
      if (!_circleAnchorMatches(board, row)) return false;
    }
    final now = _circleIndex(
      board,
    ).anotherExchange(board.entries[widget.entry.id]!);
    return now?.source.id == source.id && now?.reply.id == reply.id;
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    final entry = widget.entry;
    if (board == null ||
        board.me?.id != widget.viewer ||
        !identical(board.entries[entry.id], entry)) {
      return const SizedBox.shrink();
    }
    final row = _circleIndex(board).anotherExchange(entry);
    if (row == null && widget.onWrite == null) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final id = entry.id;
    final pair = row == null
        ? null
        : (_origin78(row.source), _origin78(row.reply));
    final open = pair != null && _opened == pair;
    final action = row == null ? null : _portraitAction71(row.reply);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (row != null)
              TextButton.icon(
                key: ValueKey('other79-$id'),
                onPressed: () {
                  if (_current(row.source, row.reply)) {
                    setState(() => _opened = open ? null : pair);
                    if (open) return;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted ||
                          _opened != pair ||
                          !_current(row.source, row.reply)) {
                        return;
                      }
                      final scroll = Scrollable.maybeOf(context);
                      final height = context.size?.height;
                      if (scroll == null ||
                          height == null ||
                          !scroll.position.hasViewportDimension) {
                        return;
                      }
                      final fits =
                          height + 12 <= scroll.position.viewportDimension;
                      final reduced =
                          MediaQuery.disableAnimationsOf(context) ||
                          MediaQuery.accessibleNavigationOf(context);
                      unawaited(
                        Scrollable.ensureVisible(
                          context,
                          alignmentPolicy: fits
                              ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
                              : ScrollPositionAlignmentPolicy.explicit,
                          duration: reduced
                              ? Duration.zero
                              : const Duration(milliseconds: 230),
                          curve: Curves.easeOutCubic,
                        ),
                      );
                    });
                  }
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                icon: Icon(
                  open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 20,
                ),
                label: Text(
                  context.tr('ردّه على حد تاني'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            if (widget.onWrite != null)
              TextButton(
                key: ValueKey('explain79-$id'),
                onPressed: widget.onWrite,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                ),
                child: Text(context.tr('اكتب ردّ للكل')),
              ),
          ],
        ),
        if (open && row != null)
          Container(
            key: ValueKey('exchange79-$id-${row.reply.id}'),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.outlineVariant),
              color: Color.alphaBlend(
                c.primary.withValues(alpha: .04),
                c.surface,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 49,
                      height: 36,
                      child: CharacterScene.listen(),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('نفس الشخص في موقف تاني'),
                        style: TextStyle(
                          color: c.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _CircleContext(row.source, hidden: true),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    Text(
                      context.tr('ردّه هنا'),
                      style: TextStyle(
                        color: c.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    if (action is ReplyStyle)
                      _StyleLine(action)
                    else if (action != null)
                      Text(
                        _portraitActionTitle71(context, action),
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 14,
                        ),
                      ),
                  ],
                ),
                _CircleWords(row.reply, compact: true),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    TextButton(
                      key: ValueKey('other79-profile-$id'),
                      onPressed: () {
                        if (_current(row.source, row.reply)) {
                          _profile(
                            context,
                            row.reply.authorId,
                            fromEntry: row.reply,
                          );
                        }
                      },
                      child: Text(context.tr('شوف مواقفه')),
                    ),
                    TextButton(
                      key: ValueKey('other79-thread-$id'),
                      onPressed: () {
                        if (_current(row.source, row.reply)) {
                          _thread(context, row.reply.id, hidden: true);
                        }
                      },
                      child: Text(context.tr('افتح النقاش كامل')),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
