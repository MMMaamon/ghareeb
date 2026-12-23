part of 'highlights.dart';

typedef _Destination = ({
  String id,
  String author,
  bool profile,
  ({String id, String author})? reply,
});

/// Resolve against the current visible board on both sides of the route.
/// Tapping a stale avatar or losing the original session cannot open a thread.
Future<void> showHighlights(BuildContext context, String authorId) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final board = scope.read(communityProvider).asData?.value;
  final owner = board?.me?.id;
  if (board == null || owner == null) return;
  final first = _recent(board).where((p) => p.authorId == authorId).firstOrNull;
  if (first == null) return;
  final repository = scope.read(repositoryProvider);
  final target = await showPageDialog<_Destination>(
    context: context,
    barrierColor: const Color(0xc50d0a22),
    builder: (_) =>
        _Viewer(owner: owner, repository: repository, initial: first),
  );
  if (target == null ||
      !context.mounted ||
      !identical(ProviderScope.containerOf(context, listen: false), scope) ||
      !identical(scope.read(repositoryProvider), repository)) {
    return;
  }
  final current = scope.read(communityProvider).asData?.value;
  if (current == null ||
      current.me?.id != owner ||
      !_recent(current).any(
        (entry) => entry.id == target.id && entry.authorId == target.author,
      )) {
    return;
  }
  if (target.profile) {
    await showAuthor(context, current.entries[target.id]!.authorId);
    return;
  }
  if (target.reply case final link?) {
    final reply = current.entries[link.id];
    if (reply?.parent == target.id && reply?.authorId == link.author) {
      await ThreadPage.openEntry(context, reply!);
    }
    return;
  }
  // Closing a highlight on the current post should keep the reader's place.
  if (context.findAncestorWidgetOfExactType<ThreadPage>()?.id == target.id) {
    return;
  }
  await ThreadPage.openEntry(context, current.entries[target.id]!);
}

class _Viewer extends ConsumerStatefulWidget {
  const _Viewer({
    required this.owner,
    required this.repository,
    required this.initial,
  });
  final String owner;
  final CommunityRepository repository;
  final Entry initial;

  @override
  ConsumerState<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends ConsumerState<_Viewer> {
  late Entry active = widget.initial;
  Entry? lastScheduled;

  void _scheduleSeen(Entry current) {
    if (identical(lastScheduled, current) || !canOpenPage(context)) return;
    lastScheduled = current;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(lastScheduled, current)) return;
      if (revoked || !canOpenPage(context) || active.id != current.id) {
        lastScheduled = null;
        return;
      }
      markHighlightSeen(ref, current);
    });
  }

  double drag = 0;
  bool revoked = false;

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(repositoryProvider);
    final board = ref.watch(communityProvider).asData?.value;
    if (!identical(repository, widget.repository) ||
        board?.me?.id != widget.owner) {
      revoked = true;
    }
    final posts = revoked || board == null ? const <Entry>[] : _recent(board);
    final index = posts.indexWhere(
      (p) => p.id == active.id && p.authorId == active.authorId,
    );
    void close() => closePage(context);
    if (index < 0 || board == null) {
      return AlertDialog(
        content: Text(context.tr('المشاركة دي مبقتش متاحة.')),
        actions: [
          TextButton(
            key: const ValueKey('highlight-close'),
            onPressed: close,
            child: Text(context.tr('إغلاق')),
          ),
        ],
      );
    }
    final current = posts[index];
    _scheduleSeen(current);
    final author = board.members[current.authorId]!;
    final replies = board.replies[current.id] ?? const <Entry>[];
    final latest = replies.lastOrNull;

    final art = PortraitLandscape(author.avatar % 8);
    final accent = _palette(author.avatar).$3;
    final shade = Color.lerp(art.shade, const Color(0xff100c23), .38)!;
    bool available() {
      if (!mounted ||
          revoked ||
          !canOpenPage(context) ||
          active.id != current.id ||
          active.authorId != current.authorId ||
          !identical(ref.read(repositoryProvider), widget.repository)) {
        return false;
      }
      final visible = ref.read(communityProvider).asData?.value;
      return visible != null &&
          visible.me?.id == widget.owner &&
          _recent(visible).any(
            (entry) =>
                entry.id == current.id && entry.authorId == current.authorId,
          );
    }

    final rtl = Directionality.of(context) == TextDirection.rtl;
    final previous = index > 0;
    final next = index + 1 < posts.length;
    void move(int step) {
      if (!available()) return;
      final n = index + step;
      if (n < 0 || n >= posts.length) return;
      setState(() => active = posts[n]);
    }

    void visit({bool profile = false, Entry? reply}) {
      if (!available()) return;
      closePage<_Destination>(context, (
        id: current.id,
        author: current.authorId,
        profile: profile,
        reply: reply == null ? null : (id: reply.id, author: reply.authorId),
      ));
    }

    final navigation = _HighlightActions(
      key: ValueKey('actions-${current.id}'),
      post: current,
      count: replies.length,
      available: available,
      open: visit,
      previous: previous ? () => move(-1) : null,
      next: next ? () => move(1) : null,
    );
    Widget header(bool short) => Row(
      children: [
        Expanded(
          child: _ReaderTitle(
            name: author.name,
            compact: short,
            onProfile: repository.demo ? () => visit(profile: true) : null,
          ),
        ),
        BookmarkButton(
          id: current.id,
          controlKey: const ValueKey('highlight-bookmark'),
          canSave: available,
          onArtwork: true,
          offerUndo: false,
        ),
        IconButton(
          key: const ValueKey('highlight-close'),
          tooltip: context.tr('إغلاق'),
          onPressed: close,
          color: Colors.white,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );

    return Dialog(
      key: const ValueKey('highlights-viewer'),
      backgroundColor: shade,
      constraints: const BoxConstraints(maxWidth: 460, maxHeight: 740),
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              move(rtl ? 1 : -1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              move(rtl ? -1 : 1),
          const SingleActivator(LogicalKeyboardKey.escape): close,
        },
        child: Focus(
          autofocus: true,
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) => drag = 0,
            onHorizontalDragUpdate: (e) => drag += e.delta.dx,
            onHorizontalDragEnd: (e) {
              final distance = drag.abs() > 32
                  ? drag
                  : (e.primaryVelocity ?? 0) / 12;
              if (distance.abs() > 32) move((distance > 0) == rtl ? 1 : -1);
            },
            child: LayoutBuilder(
              builder: (context, limits) {
                final short = limits.maxHeight < 360;
                final stage = short
                    ? 111.0
                    : (limits.maxHeight * .26).clamp(136.0, 196.0).toDouble();
                final inset = short ? 8.0 : 16.0;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: double.infinity,
                        height: stage + 144,
                        child: CustomPaint(
                          painter: art,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xc1121026),
                                  Color(0xa8121026),
                                  Color(0x00121026),
                                ],
                                stops: [0, .28, .46],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(inset, inset, inset, 0),
                          child: Column(
                            children: [
                              _Segments(index, posts.length),
                              SizedBox(height: short ? 3 : 11),
                              header(short),
                            ],
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            key: const ValueKey('highlight-body'),
                            behavior: HitTestBehavior.opaque,
                            excludeFromSemantics: true,
                            onTapUp: (event) {
                              final fraction =
                                  event.localPosition.dx / limits.maxWidth;
                              if (fraction < .18) move(rtl ? 1 : -1);
                              if (fraction > .82) move(rtl ? -1 : 1);
                            },
                            child: _HighlightTransition(
                              key: ValueKey(current.id),
                              child: _Reading(
                                key: ValueKey('reading-${current.id}'),
                                latestReply: latest == null
                                    ? null
                                    : _LatestReply(
                                        reply: latest,
                                        author: board.members[latest.authorId]!,
                                        onTap: () => visit(reply: latest),
                                      ),
                                post: current,
                                avatar: author.avatar,
                                shade: shade,
                                accent: accent,
                                stage: stage,
                              ),
                            ),
                          ),
                        ),
                        ColoredBox(
                          color: shade,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              inset,
                              10,
                              inset,
                              inset,
                            ),
                            child: navigation,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Animate only the new story. An outgoing post may already be hidden.
class _HighlightTransition extends StatelessWidget {
  const _HighlightTransition({required super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 175),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, value, content) => Transform.translate(
        offset: Offset(0, (1 - value) * 8),
        child: Opacity(opacity: .65 + .35 * value, child: content),
      ),
    );
  }
}
