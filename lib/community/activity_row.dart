part of 'activity.dart';

class _ReplyTile extends StatelessWidget {
  const _ReplyTile({
    super.key,
    required this.item,
    required this.unread,
    required this.onTap,
    required this.onAuthor,
    required this.onReadChanged,
  });
  final ReplyActivity item;
  final bool unread;
  final VoidCallback onTap;
  final VoidCallback? onAuthor;
  final ValueChanged<bool> onReadChanged;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final background = unread
        ? Color.alphaBlend(c.primary.withValues(alpha: .065), c.surface)
        : c.surface;
    final portrait = _ActivityPortrait(
      item: item,
      unread: unread,
      background: background,
    );
    final member = item.author.name;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Material(
        color: background,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: unread ? c.primary.withValues(alpha: .18) : c.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(13, 12, 13, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (onAuthor == null)
                      ExcludeSemantics(child: portrait)
                    else
                      Semantics(
                        container: true,
                        button: true,
                        label: context.tr('افتح شخصية {0}', [member]),
                        child: InkWell(
                          key: ValueKey('activity-author-${item.reply.id}'),
                          customBorder: const CircleBorder(),
                          onTap: onAuthor,
                          child: ExcludeSemantics(child: portrait),
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Sender(item: item, unread: unread),
                    ),
                    IconButton(
                      key: ValueKey('activity-read-${item.reply.id}'),
                      tooltip: unread
                          ? context.tr('تحديد كمقروء')
                          : context.tr('تحديد كغير مقروء'),
                      onPressed: () => onReadChanged(unread),
                      icon: Icon(
                        unread
                            ? Icons.mark_email_read_outlined
                            : Icons.mark_email_unread_outlined,
                        size: 22,
                        color: unread ? c.primary : c.onSurfaceVariant,
                      ),
                      constraints: const BoxConstraints(
                        minHeight: 48,
                        minWidth: 48,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  item.reply.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    height: 1.65,
                    fontSize: 15,
                    color: c.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                _DiscussionLink(item),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Sender extends StatelessWidget {
  const _Sender({required this.item, required this.unread});
  final ReplyActivity item;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final meta = TextStyle(
      color: c.onSurfaceVariant,
      fontSize: 13,
      height: 1.55,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                item.author.name,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: unread ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
            if (unread) ...[
              const SizedBox(width: 7),
              Icon(
                Icons.circle,
                size: 8,
                color: c.primary,
                semanticLabel: context.tr('غير مقروء'),
              ),
            ],
          ],
        ),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              item.source.label,
              style: meta.copyWith(
                color: unread ? c.primary : c.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(elapsed(item.reply.created.toLocal()), style: meta),
          ],
        ),
      ],
    );
  }
}

class _DiscussionLink extends StatelessWidget {
  const _DiscussionLink(this.item);
  final ReplyActivity item;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[item.thread.topic];
    return Row(
      children: [
        if (topic != null) ...[
          Icon(
            topic.icon,
            color: topicInk(context, topic),
            size: 17,
            semanticLabel: topic.label,
          ),
          const SizedBox(width: 7),
        ],
        Expanded(
          child: Text(
            item.thread.body.split('\n').first,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              height: 1.6,
              color: c.onSurfaceVariant,
            ),
          ),
        ),
        Icon(Icons.chevron_right_rounded, size: 19, color: c.onSurfaceVariant),
      ],
    );
  }
}

class _ActivityPortrait extends StatelessWidget {
  const _ActivityPortrait({
    required this.item,
    required this.unread,
    required this.background,
  });
  final ReplyActivity item;
  final bool unread;
  final Color background;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final icon = switch (item.source) {
      ActivitySource.directed => Icons.reply_rounded,
      ActivitySource.owned => Icons.chat_bubble_rounded,
      ActivitySource.saved => Icons.bookmark_rounded,
      ActivitySource.joined => Icons.forum_rounded,
    };
    return SizedBox.square(
      dimension: 51,
      child: Stack(
        children: [
          PersonaAvatar(index: item.author.avatar, size: 47),
          PositionedDirectional(
            bottom: 0,
            end: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: unread ? c.primary : c.surfaceContainerHighest,
                shape: BoxShape.circle,
                border: Border.all(color: background, width: 2),
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  icon,
                  size: 13,
                  color: unread ? c.onPrimary : c.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
