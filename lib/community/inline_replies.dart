part of 'entry_card.dart';

/// Only the disclosure state is local. Recompute all visible rows from the
/// current board, so a block or a new reply also updates an open preview.
class _InlineReplies extends ConsumerStatefulWidget {
  const _InlineReplies({
    required super.key,
    required this.board,
    required this.post,
    required this.featured,
  });

  final Community board;
  final Entry post, featured;

  @override
  ConsumerState<_InlineReplies> createState() => _InlineRepliesState();
}

enum _Reveal { expanded, older, sent }

class _InlineRepliesState extends ConsumerState<_InlineReplies> {
  static const pageSize = 3;
  int limit = 0;
  String? confirmation;
  bool get expanded => limit > 0;
  final _pageStart = GlobalKey();

  void toggle() {
    if (!mounted) return;
    if (expanded) {
      // Before shrinking a tall item, bring its heading back into the
      // viewport. Otherwise a lazy list can recycle the entire post.
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
      setState(() {
        limit = 0;
        confirmation = null;
      });
    } else {
      setState(() => limit = pageSize);
      reveal(_Reveal.expanded);
    }
  }

  void loadOlder() {
    if (!mounted || !expanded) return;
    setState(() {
      limit += pageSize;
      confirmation = null;
    });
    reveal(_Reveal.older);
  }

  // A floating notice would obscure the very comments the reader is using.
  void confirm(String message) {
    if (!mounted || !expanded) return;
    setState(() => confirmation = message);
    reveal(_Reveal.sent);
  }

  void reveal(_Reveal reason) {
    final older = reason == _Reveal.older;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !expanded || !canOpenPage(context)) return;
      final target = older ? _pageStart.currentContext : context;
      final position = Scrollable.maybeOf(context)?.position;
      if (target == null || position == null) return;
      final tall = target.size!.height > position.viewportDimension;
      Scrollable.ensureVisible(
        target,
        alignment: older ? .2 : 0,
        alignmentPolicy: tall || reason != _Reveal.expanded
            ? ScrollPositionAlignmentPolicy.explicit
            : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        curve: Curves.easeOutCubic,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final board = widget.board;
    final post = widget.post;
    final repository = ref.watch(repositoryProvider);
    final scope = _ThreadScope(repository, board.me!.id, post);

    void open(Entry target, {bool author = false}) {
      if (!mounted || !canOpenPage(context)) return;
      final fresh = scope.read(ref)?.entries[target.id];
      if (fresh == null ||
          fresh.parent != target.parent ||
          fresh.authorId != target.authorId) {
        return;
      }
      if (author) {
        showAuthor(context, fresh.authorId);
      } else {
        ThreadPage.openEntry(context, fresh);
      }
    }

    // Community already deduplicates by entry ID and sorts chronologically.
    final replies = board.replies[post.id]!;
    final latest = expanded
        ? replies.reversed.take(limit).toList(growable: false)
        : const <Entry>[];
    final featured = widget.featured;
    final author = board.members[featured.authorId]!;
    const radius = BorderRadius.all(Radius.circular(16));
    final disclosure = Semantics(
      expanded: expanded,
      child: IconButton(
        key: ValueKey('replies-toggle-${post.id}'),
        tooltip: expanded
            ? context.tr('طيّ الردود')
            : context.tr('عرض آخر الردود هنا'),
        onPressed: toggle,
        color: colors.primary,
        icon: Icon(
          expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
        ),
      ),
    );

    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: radius,
      child: expanded
          ? Column(
              key: ValueKey('inline-replies-${post.id}'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 14),
                    Icon(
                      confirmation == null
                          ? Icons.forum_outlined
                          : Icons.check_circle_outline_rounded,
                      color: colors.primary,
                      size: 18,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Semantics(
                        liveRegion: confirmation != null,
                        child: Text(
                          confirmation ?? context.tr('آخر الردود'),
                          key: ValueKey('inline-heading-${post.id}'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: confirmation == null ? 15 : 14,
                            color: confirmation == null
                                ? colors.onSurface
                                : colors.primary,
                          ),
                        ),
                      ),
                    ),
                    _UnreadJump(scope: scope, visit: open, inline: true),
                    disclosure,
                  ],
                ),
                for (final (index, reply) in latest.indexed) ...[
                  if (limit > pageSize && index == limit - pageSize)
                    SizedBox.shrink(key: _pageStart),
                  _InlineComment(
                    key: ValueKey(reply.id),
                    board: board,
                    post: post,
                    reply: reply,
                    last: index == latest.length - 1,
                    onOpen: open,
                    onAuthor: repository.demo && reply.authorId != scope.owner
                        ? () => open(reply, author: true)
                        : null,
                    onSent: confirm,
                  ),
                ],
                if (latest.length < replies.length)
                  TextButton.icon(
                    key: ValueKey('inline-older-${post.id}'),
                    onPressed: loadOlder,
                    icon: const Icon(Icons.expand_more_rounded, size: 20),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    label: Text(
                      context.tr('ردود أقدم ({0})', [
                        MaterialLocalizations.of(
                          context,
                        ).formatDecimal(replies.length - latest.length),
                      ]),
                    ),
                  ),
                const Divider(indent: 14, endIndent: 14, height: 1),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        key: ValueKey('replies-full-${post.id}'),
                        onPressed: () => open(post),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        child: Text(
                          context.tr('افتح النقاش كامل'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    if (latest.length > pageSize)
                      IconButton(
                        key: ValueKey('inline-fold-${post.id}'),
                        tooltip: context.tr('طيّ الردود'),
                        icon: const Icon(
                          Icons.keyboard_double_arrow_up_rounded,
                        ),
                        onPressed: toggle,
                      ),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: _ReaderReply(
                    featured: featured,
                    author: author,
                    onTap: () => open(featured),
                  ),
                ),
                disclosure,
              ],
            ),
    );
  }
}

class _ReaderReply extends StatelessWidget {
  const _ReaderReply({
    required this.featured,
    required this.author,
    required this.onTap,
  });
  final Entry featured;
  final Member author;
  final VoidCallback onTap;
  static final whitespace = RegExp(r'\s+');

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      hint: context.tr('افتح الردّ في النقاش'),
      child: InkWell(
        key: ValueKey('reader-reply-${featured.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 0, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ReadingBody(
                  entry: featured,
                  compact: true,
                  builder: (value, _) => Text(
                    value.replaceAll(whitespace, ' '),
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 15,
                      height: 1.6,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    ExcludeSemantics(
                      child: PersonaAvatar(index: author.avatar, size: 22),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        author.name,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
