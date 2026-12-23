part of 'feed.dart';

// Derive collections from visible roots. A missing or blocked discussion
// cannot leak through a category count or through a stale bookmark.
final _collectionCounts = Provider<Map<String, int>>((ref) {
  final board = ref.watch(communityProvider).asData?.value;
  if (board?.me == null) return const {};
  final saved = ref.watch(savedProvider);
  final counts = <String, int>{};
  for (final post in board!.threads) {
    if (saved.contains(post.id)) {
      counts.update(post.topic, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  return counts;
});

class _CollectionBar extends StatelessWidget {
  const _CollectionBar({
    required this.counts,
    required this.topic,
    required this.choose,
    required this.grid,
    required this.onToggle,
    required this.options,
  });

  final Map<String, int> counts;
  final String? topic;
  final ValueChanged<String?> choose;
  final bool grid;
  final VoidCallback? onToggle;
  final Widget options;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final total = counts.values.fold(0, (sum, n) => sum + n);
    Widget choice(String? id) {
      final item = topics[id];
      final active = topic == id;
      final label = item?.label ?? context.tr('الكل');
      final count = MaterialLocalizations.of(
        context,
      ).formatDecimal(counts[id] ?? total);
      final ink = item == null ? c.primary : topicInk(context, item);
      return Semantics(
        key: ValueKey('saved-topic-${id ?? 'all'}'),
        button: true,
        selected: active,
        child: TextButton.icon(
          onPressed: () => choose(id),
          icon: Icon(
            item?.icon ?? Icons.collections_bookmark_outlined,
            size: 18,
          ),
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 40),
            foregroundColor: active ? c.onPrimary : ink,
            backgroundColor: active ? c.primary : ink.withValues(alpha: .08),
            padding: const EdgeInsets.symmetric(horizontal: 11),
          ),
          label: Text(
            '$label  $count',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 15,
                color: c.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.tr('محفوظة لك على الجهاز ده'),
                  style: TextStyle(
                    color: c.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
              ),
              options,
              if (onToggle != null)
                IconButton(
                  key: ValueKey(grid ? 'saved-list' : 'saved-grid'),
                  tooltip: grid
                      ? context.tr('عرض كقائمة')
                      : context.tr('عرض كشبكة'),
                  onPressed: onToggle,
                  icon: Icon(
                    grid ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
                    color: c.primary,
                  ),
                ),
            ],
          ),
          if (counts.length > 1)
            _TopicStrip(
              children: [
                choice(null),
                for (final id in topics.keys)
                  if (counts.containsKey(id)) choice(id),
              ],
            ),
        ],
      ),
    );
  }
}

/// Expose the entire strip to mouse and keyboard users as well as touch.
class _TopicStrip extends StatefulWidget {
  const _TopicStrip({required this.children});
  final List<Widget> children;
  @override
  State<_TopicStrip> createState() => _TopicStripState();
}

class _TopicStripState extends State<_TopicStrip> {
  final scroll = ScrollController();
  bool arrow = false;
  bool atEnd = false;
  void page() {
    if (!scroll.hasClients) return;
    final p = scroll.position;
    final next = atEnd
        ? 0.0
        : (p.pixels + p.viewportDimension * .78)
              .clamp(0.0, p.maxScrollExtent)
              .toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(next);
    } else {
      scroll.animateTo(
        next,
        duration: const Duration(milliseconds: 210),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || !scroll.hasClients) return;
              final p = scroll.position;
              final needsArrow = p.maxScrollExtent > (arrow ? 48 : 0) + .5;
              if (arrow != needsArrow || atEnd != (p.extentAfter < 1)) {
                setState(() {
                  arrow = needsArrow;
                  atEnd = p.extentAfter < 1;
                });
              }
            });
            return false;
          },
          child: NotificationListener<ScrollEndNotification>(
            onNotification: (note) {
              final end = note.metrics.extentAfter < 1;
              if (end != atEnd) setState(() => atEnd = end);
              return false;
            },
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(
                context,
              ).copyWith(scrollbars: false),
              child: SingleChildScrollView(
                // Keep horizontal paging separate from the feed offset.
                key: const PageStorageKey('bookmark-topics'),
                scrollDirection: Axis.horizontal,
                controller: scroll,
                child: Row(spacing: 6, children: widget.children),
              ),
            ),
          ),
        ),
      ),
      if (arrow)
        SizedBox.square(
          dimension: 48,
          child: IconButton(
            key: const ValueKey('saved-page'),
            tooltip: atEnd
                ? context.tr('أول المحفوظات')
                : context.tr('باقي المجتمعات المحفوظة'),
            onPressed: page,
            icon: Icon(
              atEnd ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
            ),
          ),
        ),
    ],
  );
}

/// Three independent targets. Merely seeing the card or opening the original
/// post must not mark replies read in the activity inbox.
class _SavedTile extends ConsumerWidget {
  const _SavedTile({
    super.key,
    required this.post,
    required this.author,
    required this.owner,
  });

  final Entry post;
  final Member author;
  final String owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final uiDirection = Directionality.of(context);
    final repo = ref.watch(repositoryProvider);
    final pending =
        ref.watch(savedUnreadProvider)[post.id] ?? const <ReplyActivity>[];
    final replies = ref.watch(
      communityProvider.select((value) => value.asData?.value.replies[post.id]),
    );
    final target = pending.firstOrNull?.reply ?? replies?.lastOrNull;

    Community? fresh() {
      if (!canOpenPage(context) ||
          !identical(ref.read(repositoryProvider), repo) ||
          !ref.read(savedProvider).contains(post.id)) {
        return null;
      }
      final board = ref.read(communityProvider).asData?.value;
      final item = board?.entries[post.id];
      if (board == null ||
          board.me?.id != owner ||
          item == null ||
          item.parent != null ||
          item.authorId != author.id) {
        return null;
      }
      return board;
    }

    void open({bool jump = false}) {
      final board = fresh();
      if (board == null) return;
      if (!jump) {
        ThreadPage.openEntry(context, post);
        return;
      }
      final unread = ref.read(savedUnreadProvider)[post.id]?.firstOrNull?.reply;
      final current = unread ?? board.replies[post.id]?.lastOrNull;
      if (target == null ||
          current == null ||
          current.id != target.id ||
          current.authorId != target.authorId ||
          current.parent != post.id ||
          pending.isEmpty != (unread == null)) {
        return;
      }
      ThreadPage.openEntry(context, current);
      if (unread != null) {
        final receipts = ref.read(readRepliesProvider.notifier);
        tryAction(
          Scaffold.of(context).context,
          () => receipts.mark([unread.id]),
        );
      }
    }

    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                ReadingBody(
                  entry: post,
                  compact: true,
                  builder: (value, _) => _SavedCover(
                    post: post,
                    author: author,
                    title: value.trim().split('\n').first,
                    uiDirection: uiDirection,
                    onOpen: () => open(),
                  ),
                ),
                PositionedDirectional(
                  top: 0,
                  start: 0,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.surface,
                        ),
                        child: const SizedBox.square(dimension: 34),
                      ),
                      BookmarkButton(
                        id: post.id,
                        canSave: () => fresh() != null,
                        controlKey: ValueKey('grid-bookmark-${post.id}'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (target != null)
            _SavedReplies(
              postId: post.id,
              total: replies?.length ?? 0,
              unread: pending.length,
              onTap: () => open(jump: true),
            ),
        ],
      ),
    );
  }
}

class _SavedCover extends StatelessWidget {
  const _SavedCover({
    required this.post,
    required this.author,
    required this.title,
    required this.uiDirection,
    required this.onOpen,
  });

  final Entry post;
  final Member author;
  final String title;
  final TextDirection uiDirection;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final group = topics[post.topic];
    // Keep the title and its screen reader label in sync without moving
    // the topic and author when reading in the opposite direction.
    final titleDirection = Directionality.of(context);
    return Directionality(
      textDirection: uiDirection,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          ExcludeSemantics(child: _content(context, titleDirection)),
          Positioned.fill(
            child: Semantics(
              button: true,
              label: '$title، ${author.name}، ${group?.label ?? ''}',
              child: Material(
                color: Colors.transparent,
                child: InkWell(onTap: onOpen),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, TextDirection titleDirection) {
    final group = topics[post.topic];
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CommunityArtwork(
          topic: post.topic,
          avatar: author.avatar,
          child: const SizedBox(height: 90),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (group != null)
                  Row(
                    children: [
                      Icon(
                        group.icon,
                        size: 15,
                        color: topicInk(context, group),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          group.label,
                          style: TextStyle(
                            color: topicInk(context, group),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 5),
                Text(
                  title,
                  textDirection: titleDirection,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    height: 1.52,
                  ),
                ),
                const SizedBox(height: 10),
                const Spacer(),
                Row(
                  children: [
                    PersonaAvatar(index: author.avatar, size: 26),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        author.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 12,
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
      ],
    );
  }
}

class _SavedReplies extends StatelessWidget {
  const _SavedReplies({
    required this.postId,
    required this.total,
    required this.unread,
    required this.onTap,
  });
  final String postId;
  final int total;
  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final hasNew = unread > 0;
    final ink = hasNew ? c.primary : c.onSurfaceVariant;
    final count = MaterialLocalizations.of(
      context,
    ).formatDecimal(hasNew ? unread : total);
    final label = hasNew
        ? context.tr('غير مقروءة ({0})', [count])
        : context.tr('الردود ({0})', [count]);
    return Tooltip(
      message: hasNew
          ? context.tr('افتح أحدث ردّ غير مقروء')
          : context.tr('افتح آخر ردّ'),
      child: Material(
        color: hasNew
            ? c.primary.withValues(alpha: .08)
            : c.surfaceContainerLow,
        child: InkWell(
          key: ValueKey('saved-replies-$postId'),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              child: Row(
                children: [
                  Icon(
                    hasNew
                        ? Icons.mark_unread_chat_alt_outlined
                        : Icons.chat_bubble_outline_rounded,
                    color: ink,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_forward_rounded, color: ink, size: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
