part of 'entry_card.dart';

enum _ReplyOrder {
  oldest('الأقدم'),
  newest('الأحدث');

  const _ReplyOrder(this._label);
  final String _label;
  String get label => tr(_label);

  List<Entry> arrange(List<Entry> replies) {
    // Community keeps each list in chronological order. Never reorder shared data.
    return this == oldest ? replies : replies.reversed.toList();
  }
}

class _ReplyBar extends StatelessWidget {
  const _ReplyBar({
    required this.avatar,
    required this.draft,
    required this.onWrite,
    required this.onResume,
    required this.onLatest,
  });

  final int avatar;
  final bool draft;
  final VoidCallback onWrite;
  final VoidCallback? onResume, onLatest;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 710),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  if (MediaQuery.sizeOf(context).width >= 360 ||
                      MediaQuery.textScalerOf(context).scale(15) <= 19) ...[
                    ExcludeSemantics(
                      child: PersonaAvatar(index: avatar, size: 40),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Material(
                      color: draft
                          ? colors.primaryContainer
                          : colors.surfaceContainerLow,
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: draft ? colors.primary : colors.outlineVariant,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const ValueKey('reply'),
                        onTap: onWrite,
                        child: Semantics(
                          button: true,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              16,
                              6,
                              7,
                              6,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    draft
                                        ? context.tr('كمّل ردّك')
                                        : context.tr('اكتب ردّك'),
                                    style: TextStyle(
                                      color: draft
                                          ? colors.onPrimaryContainer
                                          : colors.onSurfaceVariant,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                CircleAvatar(
                                  radius: 18,
                                  foregroundColor: colors.onPrimary,
                                  backgroundColor: colors.primary,
                                  child: Icon(
                                    draft
                                        ? Icons.edit_note_rounded
                                        : Icons.edit_outlined,
                                    size: 19,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (onResume != null || onLatest != null) ...[
                    const SizedBox(width: 6),
                    _ReadingButton(
                      key: ValueKey(
                        onResume != null ? 'thread-resume' : 'thread-latest',
                      ),
                      resume: onResume != null,
                      onPressed: onResume ?? onLatest!,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadingButton extends StatelessWidget {
  const _ReadingButton({
    super.key,
    required this.resume,
    required this.onPressed,
  });
  final bool resume;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final label = resume
        ? context.tr('ارجع لمكان القراءة')
        : context.tr('أحدث ردّ');
    final icon = Icon(resume ? Icons.undo_rounded : Icons.update_rounded);
    if (MediaQuery.sizeOf(context).width >= 520 &&
        MediaQuery.textScalerOf(context).scale(16) <= 22) {
      return TextButton.icon(
        onPressed: onPressed,
        icon: icon,
        label: Text(label),
      );
    }
    return IconButton(
      tooltip: label,
      style: IconButton.styleFrom(
        backgroundColor: resume
            ? Theme.of(context).colorScheme.primaryContainer
            : null,
        minimumSize: const Size.square(48),
      ),
      onPressed: onPressed,
      icon: icon,
    );
  }
}

class _ReplyHeader extends StatelessWidget {
  const _ReplyHeader({
    required this.count,
    required this.order,
    required this.onChange,
  });
  final int count;
  final _ReplyOrder order;
  final ValueChanged<_ReplyOrder> onChange;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = colors.primary;
    if (count == 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 36),
        child: Column(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              child: const Icon(Icons.forum_outlined),
            ),
            const SizedBox(height: 14),
            Text(
              context.tr('لسّه مفيش ردود. كن أول من يشارك.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            context.tr('الردود ({0})', [count]),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          if (count > 1)
            PopupMenuButton<_ReplyOrder>(
              tooltip: context.tr('ترتيب الردود'),
              initialValue: order,
              onSelected: onChange,
              itemBuilder: (_) => [
                for (final option in _ReplyOrder.values)
                  PopupMenuItem(value: option, child: Text(option.label)),
              ],
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.sort_rounded, color: color, size: 18),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        order.label,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Icon(Icons.expand_more_rounded, color: color, size: 20),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A reference resolves only against the current, visible thread. The source
/// text is never copied into the new reply or stored in the user's draft.
/// Feed previews and full threads may only quote a visible sibling.
Entry? _replySource(Community board, Entry reply) {
  final source = board.entries[reply.replyTo];
  if (source == null ||
      source.id == reply.id ||
      source.parent != reply.parent) {
    return null;
  }
  return source;
}

class _ReplyReference extends StatelessWidget {
  const _ReplyReference({
    super.key,
    required this.author,
    required this.source,
    required this.onTap,
    this.inline = false,
  });

  final String author;
  final Entry source;
  final bool inline;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: inline ? c.surface : c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('ردّ على {0}', [author]),
                        maxLines: inline ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      ReadingBody(
                        entry: source,
                        compact: true,
                        builder: (value, _) => Text(
                          value,
                          maxLines: inline ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            height: 1.55,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  inline
                      ? Icons.format_quote_rounded
                      : Icons.arrow_upward_rounded,
                  size: 18,
                  color: c.primary,
                  semanticLabel: context.tr('انتقل للتعليق الأصلي'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The shortcut is in the scrollable content so that reading a long
/// conversation never costs a permanent row of screen space.
class _ContinueReading extends StatelessWidget {
  const _ContinueReading({required this.onResume, required this.onForget});
  final VoidCallback onResume, onForget;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Expanded(
              child: TextButton.icon(
                key: const ValueKey('thread-continue'),
                style: TextButton.styleFrom(
                  foregroundColor: c.onPrimaryContainer,
                  alignment: AlignmentDirectional.centerStart,
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.menu_book_rounded, size: 21),
                label: Text(
                  context.tr('كمّل القراءة'),
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: onResume,
              ),
            ),
            IconButton(
              key: const ValueKey('thread-forget'),
              tooltip: context.tr('امسح مكان القراءة'),
              color: c.onPrimaryContainer,
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: onForget,
            ),
          ],
        ),
      ),
    );
  }
}
