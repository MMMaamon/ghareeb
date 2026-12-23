part of 'explore.dart';

/// The board already sorts visible roots by creation time. Omit featured
/// discussions even if the user has scrolled to a different carousel card.
class _MoreDiscussions extends StatelessWidget {
  const _MoreDiscussions({required this.board, required this.featured});
  final Community board;
  final Set<String> featured;

  @override
  Widget build(BuildContext context) {
    final rest = board.threads.where((item) => !featured.contains(item.id));
    final groups = <Widget>[];
    for (final (kind, title, icon) in [
      ('ask', context.tr('أسئلة من المجتمع'), Icons.question_answer_outlined),
      ('story', context.tr('حكايات الأعضاء'), Icons.auto_stories_outlined),
    ]) {
      final items = rest.where((item) => item.kind == kind).take(3).toList();
      if (items.isEmpty) continue;
      groups.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  icon,
                  color: Theme.of(context).colorScheme.primary,
                  size: 21,
                ),
                const SizedBox(width: 8),
                Expanded(child: _Heading(title)),
              ],
            ),
            const SizedBox(height: 6),
            Material(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (i, item) in items.indexed) ...[
                    if (i > 0)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                    _MoreRow(
                      key: ValueKey('explore-more-${item.id}'),
                      post: item,
                      author: board.members[item.authorId]!,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }
    if (groups.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < 760 * scale
          ? Column(children: groups)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [for (final g in groups) Expanded(child: g)],
            ),
    );
  }
}

class _MoreRow extends ConsumerWidget {
  const _MoreRow({
    super.key,
    required this.post,
    required this.author,
    this.replies,
  });
  final Entry post;
  final Member author;
  final int? replies;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topic = topics[post.topic];
    final c = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => _openDiscussion(context, ref, post),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            PersonaAvatar(index: author.avatar, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        author.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      if (topic != null)
                        Text(
                          topic.label,
                          style: TextStyle(
                            color: topicInk(context, topic),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      Text(
                        elapsed(post.created),
                        style: TextStyle(
                          fontSize: 12,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                      if (replies case final count?)
                        Text(
                          count == 0
                              ? context.tr('بدون ردود')
                              : context.tr('الردود {0}', [
                                  MaterialLocalizations.of(
                                    context,
                                  ).formatDecimal(count),
                                ]),
                          style: TextStyle(
                            fontSize: 12,
                            color: c.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    post.body.split('\n').first,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.55,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 15,
              color: c.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// Unlike the overview, dedicated sections include featured posts too.
class _SectionList extends StatelessWidget {
  const _SectionList({
    required this.board,
    required this.questions,
    required this.padding,
  });
  final Community board;
  final bool questions;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final kind = questions ? 'ask' : 'story';
    final posts = board.threads.where((post) => post.kind == kind).toList();
    if (posts.isEmpty) {
      return Center(
        child: Text(
          questions
              ? context.tr('لسه مفيش أسئلة هنا.')
              : context.tr('لسه مفيش حكايات هنا.'),
        ),
      );
    }
    return ListView.separated(
      key: PageStorageKey(kind),
      padding: padding,
      itemCount: posts.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, indent: 14, endIndent: 14),
      itemBuilder: (context, index) {
        final post = posts[index];
        return Material(
          color: Theme.of(context).colorScheme.surface,
          child: _MoreRow(
            key: ValueKey('explore-result-${post.id}'),
            post: post,
            author: board.members[post.authorId]!,
            replies: board.replies[post.id]?.length ?? 0,
          ),
        );
      },
    );
  }
}
