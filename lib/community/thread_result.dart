part of 'entry_card.dart';

class _ThreadResult extends StatelessWidget {
  const _ThreadResult({
    required this.reply,
    required this.author,
    required this.query,
    required this.host,
    required this.onTap,
  });

  final Entry reply;
  final Member author;
  final String query;
  final bool host;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final excerpt = replyExcerpt(reply.body, query);
    final mark = TextStyle(
      backgroundColor: c.primaryContainer,
      color: c.onPrimaryContainer,
      fontWeight: FontWeight.bold,
    );
    TextSpan marked(String text) => TextSpan(
      children: [
        for (final part in searchFragments(text, query))
          TextSpan(text: part.text, style: part.match ? mark : null),
      ],
    );
    final large = MediaQuery.textScalerOf(context).scale(15) >= 21;
    return Semantics(
      button: true,
      hint: context.tr('انتقل للردّ في النقاش'),
      child: InkWell(
        key: ValueKey('thread-hit-${reply.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ExcludeSemantics(
                    child: PersonaAvatar(index: author.avatar, size: 38),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text.rich(
                          marked(author.name),
                          semanticsLabel: author.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        if (host)
                          Text(
                            context.tr('صاحب النقاش'),
                            style: TextStyle(
                              color: c.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        Text(
                          elapsed(reply.created),
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: c.onSurfaceVariant,
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: large ? 0 : 48,
                  top: large ? 8 : 1,
                ),
                child: Text.rich(
                  marked(excerpt),
                  semanticsLabel: excerpt,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.65,
                    color: c.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoRepliesFound extends StatelessWidget {
  const _NoRepliesFound({required this.query, required this.reset});
  final _ReplyQuery query;
  final VoidCallback reset;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final message = query.text.trim().isNotEmpty
        ? context.tr('مفيش ردود مطابقة')
        : switch (query.filter) {
            ReplyFilter.mine => context.tr('لسّه ما ردّيتش هنا'),
            ReplyFilter.host => context.tr('صاحب النقاش لسه ما ردّش'),
            ReplyFilter.all => context.tr('لسّه مفيش ردود'),
          };
    return Padding(
      key: const ValueKey('thread-search-empty'),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      child: Column(
        children: [
          CircleAvatar(
            radius: 29,
            backgroundColor: colors.surfaceContainerLow,
            child: Icon(
              Icons.search_off_rounded,
              color: colors.primary,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (query.text.isNotEmpty || query.filter != ReplyFilter.all)
            TextButton(
              onPressed: reset,
              key: const ValueKey('thread-search-reset'),
              child: Text(
                context.tr('عرض كل الردود'),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}
