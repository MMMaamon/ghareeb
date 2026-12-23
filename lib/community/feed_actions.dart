part of 'feed.dart';

class _ComposerShortcut extends StatelessWidget {
  const _ComposerShortcut({
    required this.avatar,
    required this.write,
    required this.draft,
    required this.coffee,
    required this.explore,
  });
  final bool draft, coffee, explore;
  final int avatar;
  final Future<void> Function(String) write;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final phone = MediaQuery.sizeOf(context).width < 880;
    final compact =
        MediaQuery.sizeOf(context).width < 1150 ||
        MediaQuery.textScalerOf(context).scale(14) > 17;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: phone ? 12 : 16,
        vertical: phone ? 8 : 10,
      ),
      child: Row(
        children: [
          PersonaAvatar(index: avatar, size: phone ? 39 : 44),
          const SizedBox(width: 10),
          Expanded(
            child: Material(
              color: draft ? c.primaryContainer : c.surfaceContainerLow,
              borderRadius: BorderRadius.circular(26),
              child: InkWell(
                key: const ValueKey('quick-question'),
                onTap: () => write('ask'),
                borderRadius: BorderRadius.circular(26),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: AlignmentDirectional.centerStart,
                  padding: EdgeInsets.symmetric(
                    horizontal: phone ? 10 : 16,
                    vertical: 9,
                  ),
                  child: Text(
                    draft
                        ? context.tr('كمّل مسودتك')
                        : MediaQuery.sizeOf(context).width < 360 &&
                              MediaQuery.textScalerOf(context).scale(14) > 16
                        ? context.tr('شاركنا…')
                        : compact
                        ? context.tr('إيه اللي شاغلك؟')
                        : context.tr('شاركنا اللي في بالك…'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      color: draft ? c.onPrimaryContainer : c.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (coffee) CoffeeButton(compact: compact),
          if (explore) const WalkthroughButton(compact: true),
          if (!draft) ...[
            const SizedBox(width: 6),
            if (compact)
              IconButton(
                key: const ValueKey('quick-story'),
                tooltip: context.tr('احكي تجربة'),
                icon: Icon(
                  Icons.auto_stories_outlined,
                  color: c.primary,
                  size: 24,
                ),
                onPressed: () => write('story'),
              )
            else
              TextButton.icon(
                key: const ValueKey('quick-story'),
                icon: const Icon(Icons.auto_stories_outlined, size: 21),
                onPressed: () => write('story'),
                label: Text(context.tr('احكي تجربة')),
              ),
          ],
        ],
      ),
    );
  }
}

class _ReplyPreview extends StatelessWidget {
  const _ReplyPreview({
    required this.reply,
    required this.author,
    required this.query,
  });
  final Entry reply;
  final String author, query;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.primaryContainer,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('reply-match-${reply.id}'),
        onTap: () => ThreadPage.openEntry(context, reply),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('ردّ مطابق من {0}', [author]),
                      style: TextStyle(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      replyExcerpt(reply.body, query),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onPrimaryContainer,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                Icons.arrow_forward_rounded,
                color: colors.onPrimaryContainer,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
