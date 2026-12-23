part of 'entry_card.dart';

/// Set expectations for readers before exposing a signature in the feed.
class _PostContext extends StatelessWidget {
  const _PostContext(this.post);
  final Entry post;

  @override
  Widget build(BuildContext context) {
    final topic = topics[post.topic]!;
    final kind = post.kind == 'ask' ? context.tr('سؤال') : context.tr('حكاية');
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 14,
      runSpacing: 4,
      children: [
        if (post.intent case final intent?) IntentLabel(intent),
        Text(
          context.tr('{0} في {1}', [kind, topic.label]),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.6,
          ),
        ),
      ],
    );
  }
}

/// Put the name and timestamp on the same line when they fit, without taking
/// space away from the author's name at larger accessibility sizes.
class _StreamByline extends StatelessWidget {
  const _StreamByline({
    required this.post,
    required this.author,
    required this.canView,
  });

  final Entry post;
  final Member author;
  final bool canView;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final details = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          children: [
            Text(
              author.name,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.55,
              ),
            ),
            Text(
              elapsed(post.created),
              style: TextStyle(
                fontSize: 12,
                color: colors.onSurfaceVariant,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
    if (!canView) return details;
    return Semantics(
      button: true,
      hint: context.tr('افتح «مشاركات وردود»'),
      child: InkWell(
        key: ValueKey('author-name-${post.id}'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => showAuthor(context, author.id),
        child: details,
      ),
    );
  }
}

/// The snapshot already excludes blocked members and hidden content. Prefer
/// the most recent reader's voice over a follow-up by the original author.
Entry? _readerReply(Community board, Entry post) {
  final replies = board.replies[post.id];
  if (replies == null || replies.isEmpty || board.me == null) return null;
  return replies.reversed.firstWhere(
    (reply) => reply.authorId != post.authorId,
    orElse: () => replies.last,
  );
}
