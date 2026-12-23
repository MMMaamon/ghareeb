part of 'entry_card.dart';

/// Replies and participant faces open the same destination. The count is the
/// number of visible replies, not the number of people or a public rating.
class _DiscussionLink extends StatelessWidget {
  const _DiscussionLink({
    required this.post,
    required this.board,
    required this.onTap,
    required this.maxFaces,
  });

  final Entry post;
  final Community board;
  final VoidCallback? onTap;
  final int maxFaces;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final replies = board.replies[post.id] ?? const <Entry>[];
    final isReply = post.parent != null;
    final people = <String, Member>{};
    if (!isReply && maxFaces > 0) {
      for (final reply in replies.reversed) {
        final person = board.members[reply.authorId];
        if (person == null) continue;
        people[person.id] = person;
        if (people.length == maxFaces) break;
      }
    }
    return TextButton(
      key: ValueKey('discussion-link-${post.id}'),
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        foregroundColor: colors.onSurfaceVariant,
      ),
      onPressed: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isReply ? Icons.forum_outlined : Icons.chat_bubble_outline_rounded,
            size: 22,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              isReply
                  ? context.tr('النقاش')
                  : context.tr('الردود  {0}', [replies.length]),
            ),
          ),
          if (people.isNotEmpty) ...[
            const SizedBox(width: 9),
            ExcludeSemantics(
              child: SizedBox(
                width: 27 + (people.length - 1) * 17.0,
                height: 27,
                child: Stack(
                  children: [
                    for (final (index, person) in people.values.indexed)
                      PositionedDirectional(
                        key: ValueKey('participant-${post.id}-${person.id}'),
                        start: index * 17.0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.surface,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(1.6),
                            child: PersonaAvatar(
                              index: person.avatar,
                              size: 23.8,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AuthorPortrait extends StatelessWidget {
  const _AuthorPortrait({
    required this.author,
    required this.post,
    required this.interactive,
  });
  final Member author;
  final Entry post;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final portrait = PersonaAvatar(
      index: author.avatar,
      size: post.parent == null ? 32 : 30,
    );
    if (!interactive) return portrait;
    return Semantics(
      button: true,
      label: context.tr('عرض مشاركات {0}', [author.name]),
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(
          key: ValueKey('post-author-${post.id}'),
          radius: 26,
          onTap: () => showAuthor(context, author.id),
          child: SizedBox.square(
            dimension: 48,
            child: Center(child: ExcludeSemantics(child: portrait)),
          ),
        ),
      ),
    );
  }
}

/// Reply in place without entering or resetting the discussion feed. The
/// shared composer owns validation, the thread draft and the publish lock.
class _QuickReply extends ConsumerStatefulWidget {
  const _QuickReply({
    required this.post,
    required this.ownerId,
    this.target,
    this.targetName,
    this.onSent,
    this.showLabel = false,
  }) : assert((target == null) == (targetName == null));

  final Entry post;
  final String ownerId;
  final bool showLabel;
  final Entry? target;
  final String? targetName;
  final ValueChanged<String>? onSent;

  @override
  ConsumerState<_QuickReply> createState() => _QuickReplyState();
}

class _QuickReplyState extends ConsumerState<_QuickReply> {
  bool _editing = false;

  Future<void> _open(_ThreadScope scope, Entry? target) async {
    if (!mounted ||
        _editing ||
        !canOpenPage(context) ||
        widget.post.id != scope.id ||
        widget.target?.id != target?.id) {
      return;
    }

    // Resolve both ends of the link before editing and after the board reloads.
    Entry? visiblePost(ProviderContainer session) {
      final repository = session.read(repositoryProvider);
      final state = session.read(communityProvider);
      final board = state.asData?.value;
      if (state.isLoading ||
          board == null ||
          !scope.accepts(repository, board)) {
        return null;
      }
      if (target != null) {
        final reply = board.entries[target.id];
        if (!repository.demo ||
            reply?.parent != scope.id ||
            reply?.authorId != target.authorId) {
          return null;
        }
      }
      return board.entries[scope.id];
    }

    // Publishing can move this row out of the visible range (e.g. an
    // unanswered-only filter). Confirm on the feed's scaffold if its session
    // and the source are still current, even when the row no longer exists.
    final scaffold = Scaffold.of(context);
    final session = ProviderScope.containerOf(context, listen: false);
    final post = visiblePost(session);
    if (post == null) return;
    final onSent = widget.onSent;
    _editing = true;
    try {
      final sent = await compose(context, parent: post, replyTo: target?.id);
      if (!sent || !scaffold.mounted || !canOpenPage(scaffold.context)) return;
      final current = ProviderScope.containerOf(
        scaffold.context,
        listen: false,
      );
      if (!identical(current, session) || visiblePost(current) == null) return;
      final message = replyConfirmation(current);
      if (onSent != null) {
        onSent(message);
      } else {
        notice(scaffold.context, message);
      }
    } finally {
      _editing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.target;
    final repository = ref.watch(repositoryProvider);
    if (target != null && !repository.demo) return const SizedBox.shrink();
    final scope = _ThreadScope(repository, widget.ownerId, widget.post);
    final draft =
        target == null &&
        ref.watch(
          draftsProvider.select((drafts) => drafts.containsKey(scope.id)),
        );
    final colors = Theme.of(context).colorScheme;
    final showLabel = widget.showLabel && target == null;
    final icon = Badge(
      isLabelVisible: draft,
      backgroundColor: colors.primary,
      child: Icon(Icons.reply_rounded, size: target == null ? 23 : 20),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: 48,
        maxWidth: showLabel ? 124 : 48,
        minHeight: 48,
        maxHeight: 48,
      ),
      child: Semantics(
        hint: draft ? context.tr('كمّل مسودة الردّ') : null,
        child: IconButton(
          key: ValueKey(
            target == null
                ? 'quick-reply-${scope.id}'
                : 'inline-respond-${target.id}',
          ),
          tooltip: target == null
              ? context.tr('ردّ سريع')
              : context.tr('ردّ على {0}', [widget.targetName]),
          onPressed: () => _open(scope, target),
          color: draft ? colors.primary : colors.onSurfaceVariant,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          icon: showLabel
              ? ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      icon,
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          context.tr('ردّ'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : icon,
        ),
      ),
    );
  }
}
