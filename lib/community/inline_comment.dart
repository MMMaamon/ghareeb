part of 'entry_card.dart';

/// Separate touch targets for identity, original, body and reply. In
/// particular a tap on a quote never bubbles up to a second navigation.
class _InlineComment extends StatelessWidget {
  const _InlineComment({
    required super.key,
    required this.board,
    required this.post,
    required this.reply,
    required this.last,
    required this.onOpen,
    required this.onAuthor,
    required this.onSent,
  });

  final Community board;
  final Entry post, reply;
  final bool last;
  final ValueChanged<Entry> onOpen;
  final VoidCallback? onAuthor;
  final ValueChanged<String> onSent;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final author = board.members[reply.authorId]!;
    final source = _replySource(board, reply);
    final from = board.members[source?.authorId];
    final byline = Row(
      children: [
        const SizedBox(width: 12),
        ExcludeSemantics(child: PersonaAvatar(index: author.avatar, size: 34)),
        const SizedBox(width: 10),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 7,
            children: [
              Text(
                author.name,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              if (reply.authorId == post.authorId)
                Text(
                  context.tr('صاحب النقاش'),
                  style: TextStyle(
                    color: c.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              Text(
                elapsed(reply.created),
                style: TextStyle(color: c.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
    return Stack(
      children: [
        if (!last)
          PositionedDirectional(
            top: 46,
            bottom: 0,
            start: 28,
            width: 2,
            child: ColoredBox(color: c.outlineVariant),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    key: ValueKey('inline-author-${reply.id}'),
                    onTap: onAuthor,
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: onAuthor == null
                          ? byline
                          : Semantics(
                              button: true,
                              hint: context.tr('عرض مشاركات الكاتب'),
                              child: byline,
                            ),
                    ),
                  ),
                ),
                _QuickReply(
                  post: post,
                  ownerId: board.me!.id,
                  target: reply,
                  targetName: author.name,
                  onSent: onSent,
                ),
              ],
            ),
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: MediaQuery.textScalerOf(context).scale(14) > 19
                    ? 38
                    : 56,
                end: 12,
                bottom: 8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (source != null && from != null)
                    _ReplyReference(
                      key: ValueKey('inline-source-${reply.id}'),
                      author: from.name,
                      source: source,
                      inline: true,
                      onTap: () => onOpen(source),
                    ),
                  ReadingBody(
                    entry: reply,
                    builder: (value, expanded) => Semantics(
                      button: true,
                      hint: context.tr('افتح الردّ في النقاش'),
                      child: InkWell(
                        key: ValueKey('inline-reply-${reply.id}'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => onOpen(reply),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            value,
                            style: TextStyle(
                              color: c.onSurface,
                              fontSize: 15,
                              height: 1.6,
                            ),
                            maxLines: expanded ? null : 3,
                            overflow: expanded ? null : TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (reply.authorId != board.me?.id && board.scenario != null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ImpactPicker(
                        target: ContentRef.reply(reply.id),
                        compact: true,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
