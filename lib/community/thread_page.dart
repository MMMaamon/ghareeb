part of 'entry_card.dart';

class ThreadPage extends ConsumerStatefulWidget {
  const ThreadPage(this.id, {super.key, this.focusReplyId})
    : _previous = null,
      _initial = null;
  const ThreadPage._linked(
    this.id,
    this.focusReplyId,
    this._previous,
    this._initial,
  );

  final _Checkpoint? _initial;

  final String id;
  final String? focusReplyId;

  // Keep the trail local to this chain of discussion routes. A new visit
  // from the home feed or search always starts a separate chain.
  final _ThreadPageState? _previous;

  /// All entry points resolve their destination from the current, visible
  /// board. A stale search result cannot open a removed or reassigned reply.
  static Future<void> openEntry(
    BuildContext context,
    Entry entry, {
    BuildContext? linkedFrom,
  }) => _open(context, entry, linkedFrom: linkedFrom);

  /// Home explicitly requested the remembered position. Never fall back to
  /// opening the top of an unrelated or no-longer-available discussion.
  static Future<void> resumeReading(BuildContext context, Entry post) =>
      _open(context, post, resume: true);

  static void forgetReading(WidgetRef ref, String id) =>
      ref.read(_readingSession.notifier).forget(id);

  static void clearReading(WidgetRef ref) =>
      ref.read(_readingSession.notifier).clear();

  static Future<void> _open(
    BuildContext context,
    Entry entry, {
    BuildContext? linkedFrom,
    bool resume = false,
  }) async {
    if (!canOpenPage(context)) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final board = container.read(communityProvider).asData?.value;
    final visible = board?.entries[entry.id];
    if (board?.me == null ||
        visible == null ||
        visible.parent != entry.parent ||
        visible.authorId != entry.authorId) {
      return;
    }
    final id = visible.parent ?? visible.id;
    final reply = visible.parent != null ? visible.id : null;
    final initial = resume ? container.read(_readingSession)[id] : null;
    if (resume &&
        (reply != null ||
            initial == null ||
            visible.topic != entry.topic ||
            !initial.place.available(
              board,
              container.read(repositoryProvider),
            ))) {
      return;
    }
    // A contributor page can sit between the new entry and its parent
    // discussion. Keep that chain local to the originating navigator.
    final origin = linkedFrom != null && linkedFrom.mounted
        ? linkedFrom
        : context;
    final current = origin.findAncestorStateOfType<_ThreadPageState>();
    final navigator = Navigator.of(context);

    // A → B → A should return to the existing A, including its sort order.
    // Never pop speculatively while looking for a match.
    var page = current;
    while (page != null && page.mounted) {
      final route = ModalRoute.of<Object?>(page.context);
      if (route == null || !route.isActive || route.navigator != navigator) {
        break;
      }
      if (page.widget.id == id) {
        if (!route.isCurrent) {
          navigator.popUntil(
            (candidate) =>
                candidate == route ||
                candidate.popDisposition != RoutePopDisposition.pop,
          );
          if (!route.isCurrent) return;
        }
        if (initial != null) {
          page._restore(initial.place, order: initial.order);
        } else {
          page._focusExisting(reply);
        }
        return;
      }
      page = page.widget._previous;
    }
    await pushPage<void>(
      context,
      (_) => ThreadPage._linked(id, reply, current, initial),
    );
  }

  @override
  ConsumerState<ThreadPage> createState() => _ThreadPageState();
}

class _ThreadPageState extends ConsumerState<ThreadPage> {
  final scroll = ScrollController();
  _ReplyOrder _order = _ReplyOrder.oldest;
  late String? _highlight = widget.focusReplyId;
  late bool _pendingReveal = widget.focusReplyId != null;
  final _positions = _ReplyPositions();
  _ReadingPlace? _place, _restoring;
  _ReplyQuery? _query;

  @override
  void initState() {
    super.initState();
    final initial = widget._initial;
    // Revalidate between a tap and the first frame. Reuse the normal
    // anchor-reveal pass so we keep the offset even after a width change.
    if (initial != null &&
        ref.read(_readingSession)[widget.id] == initial &&
        initial.place.available(
          ref.read(communityProvider).asData?.value,
          ref.read(repositoryProvider),
        )) {
      _order = initial.order;
      _highlight = initial.place.highlight;
      _restoring = initial.place;
    }
  }

  @override
  void didUpdateWidget(ThreadPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.id != oldWidget.id ||
        widget.focusReplyId != oldWidget.focusReplyId) {
      _place = _restoring = null;
      _query = null;
      _positions.clear();
      _highlight = widget.focusReplyId;
      _pendingReveal = _highlight != null;
      _order = _ReplyOrder.oldest;
      if (scroll.hasClients) scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void _visit(
    _ThreadScope scope,
    String? reply, {
    bool keepOrigin = false,
    _ReplyQuery? query,
  }) {
    if (!mounted || !canOpenPage(context) || !scroll.hasClients) return;
    final board = scope.read(ref);
    if (board == null ||
        scope.id != widget.id ||
        (reply != null && board.entries[reply]?.parent != widget.id)) {
      return;
    }
    if (reply == _highlight &&
        (_pendingReveal || reply == null && scroll.offset == 0)) {
      return;
    }
    _focusExisting(
      reply,
      query: query,
      from:
          (keepOrigin ? _place : null) ??
          _positions.capture(scope, board, scroll.position, _highlight),
    );
  }

  void _rememberOnExit(_ThreadScope scope) {
    // Focused links (inbox, search) should not overwrite a reading session.
    if (widget.focusReplyId != null ||
        !scroll.hasClients ||
        scroll.offset < 64 ||
        _restoring != null ||
        _pendingReveal) {
      return;
    }
    final board = scope.read(ref);
    if (board == null) return;
    final mark = _positions.capture(
      scope,
      board,
      scroll.position,
      null,
      forNextVisit: true,
    );
    ref.read(_readingSession.notifier).remember(mark, _order);
  }

  void _restore(_ReadingPlace mark, {_ReplyOrder? order}) {
    if (!mounted ||
        !canOpenPage(context) ||
        !scroll.hasClients ||
        mark.scope.id != widget.id ||
        !mark.available(mark.scope.read(ref), ref.read(repositoryProvider))) {
      return;
    }
    setState(() {
      if (order != null && _order != order) {
        _order = order;
        _positions.clear();
      }
      _place = null;
      _query = null;
      _highlight = mark.highlight;
      _pendingReveal = false;
      _restoring = mark;
    });
  }

  void _focusExisting(
    String? reply, {
    _ReadingPlace? from,
    _ReplyQuery? query,
  }) {
    if (reply == null && scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      _restoring = null;
      _place = from;
      _query = query;
      _highlight = reply;
      _pendingReveal = reply != null;
    });
  }

  void _sort(_ReplyOrder order) {
    if (_order == order) return;
    setState(() {
      _place = _restoring = null;
      _query = null;
      _positions.clear();
      _order = order;
      _pendingReveal = _highlight != null;
    });
  }

  Future<void> _reply(
    Entry parent,
    List<Entry> before, {
    String? replyTo,
  }) async {
    if (!await compose(context, parent: parent, replyTo: replyTo) ||
        !mounted ||
        widget.id != parent.id) {
      return;
    }
    final board = ref.read(communityProvider).asData?.value;
    final replies = board?.replies[widget.id];
    if (board == null || replies == null) return;
    final seen = before.map((e) => e.id).toSet();
    final newest = replies.reversed
        .where((e) => e.authorId == board.me?.id && !seen.contains(e.id))
        .firstOrNull;
    if (newest != null) _focusExisting(newest.id);
  }

  // A focused reply may sit beyond the lazy viewport and each response has a
  // different height. Measure the loaded snapshot for one frame, then return
  // to normal lazy rendering. No estimated index or scroll extent is needed.
  // Viewport uses twice the requested cache extent plus its own height.
  // Leave headroom so that calculation always returns a finite number.
  static const _fullSnapshot = double.maxFinite / 4;

  bool _scheduleReveal(Community board) {
    final mark = _restoring;
    final id = mark == null ? _highlight : mark.anchor?.id;
    if (mark == null &&
        (!_pendingReveal || board.entries[id]?.parent != widget.id)) {
      return false;
    }
    final key = id == null ? null : _positions.key(id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients || mark != _restoring) return;
      if (mark != null) {
        final top = key == null ? 0.0 : _ReplyPositions.top(key);
        if (top != null) {
          final position = scroll.position;
          scroll.jumpTo(
            (top + mark.offset).clamp(0.0, position.maxScrollExtent),
          );
        }
        setState(() => _restoring = null);
      } else if (_pendingReveal && _highlight == id) {
        final target = key?.currentContext;
        if (target != null) Scrollable.ensureVisible(target);
        setState(() => _pendingReveal = false);
      }
    });
    return true;
  }

  Future<void> _refresh() =>
      tryAction(context, ref.read(communityProvider.notifier).refresh);

  @override
  Widget build(BuildContext context) {
    // A block followed by an unblock in one frame must still cancel the
    // pending jump. Rebuilds are already scheduled by the watch below.
    ref.listen(communityProvider, (before, after) {
      final oldBoard = before?.asData?.value;
      final newBoard = after.asData?.value;
      // Reacting to a result reloads the board but should not end the search.
      // Invalidate the query if its original scope or focused row disappears.
      final query = _query;
      if (query != null) {
        final previous = oldBoard?.entries[_highlight];
        final root = oldBoard?.entries[widget.id];
        if (previous == null ||
            root == null ||
            oldBoard?.me?.id != newBoard?.me?.id ||
            root.authorId != newBoard?.entries[widget.id]?.authorId ||
            root.topic != newBoard?.entries[widget.id]?.topic ||
            !(
              id: previous.id,
              author: previous.authorId,
              query: query,
            ).available(newBoard, widget.id)) {
          _query = null;
        }
      }
      _positions.clear();
      final mark = _place ?? _restoring;
      if (mark != null &&
          (!mark.available(newBoard, ref.read(repositoryProvider)) ||
              (mark.highlight != null &&
                  (newBoard?.entries[mark.highlight]?.parent != widget.id ||
                      oldBoard?.entries[mark.highlight]?.authorId !=
                          newBoard?.entries[mark.highlight]?.authorId)))) {
        _place = _restoring = null;
      }
      final id = _highlight;
      if (id == null) return;
      final previous = oldBoard?.entries[id];
      final next = newBoard?.entries[id];
      if (previous != null &&
          (next?.parent != widget.id ||
              previous.authorId != next?.authorId ||
              oldBoard?.me?.id != newBoard?.me?.id)) {
        _place = _restoring = null;
        _highlight = null;
        _pendingReveal = false;
      }
    });
    final state = ref.watch(communityProvider);
    final board = state.asData?.value;
    final post = board?.entries[widget.id];
    if (board == null ||
        board.me == null ||
        post == null ||
        post.parent != null) {
      return Scaffold(
        appBar: AppBar(title: Text(context.tr('النقاش'))),
        body: Center(
          child: state.isLoading
              ? const CircularProgressIndicator()
              : state.hasError
              ? TextButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(context.tr('إعادة تحميل النقاش')),
                )
              : Text(context.tr('المشاركة لم تعد متاحة.')),
        ),
      );
    }
    final colors = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final items = board.replies[widget.id] ?? const <Entry>[];
    final replies = _order.arrange(items);
    final repository = ref.watch(repositoryProvider);
    final directed = repository.demo;
    final scope = _ThreadScope(repository, board.me!.id, post);
    final viewport = MediaQuery.sizeOf(context).width;
    final side =
        viewport >= 1000 && MediaQuery.textScalerOf(context).scale(16) <= 22;
    final maxWidth = side ? 1030.0 : 710.0;

    void choose(String person) {
      if (!mounted || scope.id != widget.id) return;
      final fresh = scope.read(ref);
      if (fresh == null) return;
      final entry = scope.latest(fresh)[person];
      if (entry != null) _visit(scope, entry.parent == null ? null : entry.id);
    }

    Future<void> openAll() async {
      if (!canOpenPage(context) || scope.read(ref) == null) return;
      final session = ProviderScope.containerOf(context, listen: false);
      final selected = await showPageSheet<String>(
        context: context,
        showDragHandle: true,
        constraints: const BoxConstraints(maxWidth: 480),
        builder: (_) => _PeopleSheet(scope),
      );
      if (context.mounted &&
          selected != null &&
          canOpenPage(context) &&
          identical(
            session,
            ProviderScope.containerOf(context, listen: false),
          )) {
        choose(selected);
      }
    }

    void openRelated(BuildContext source, String id) {
      if (!mounted) return;
      final entry = scope.read(ref)?.entries[id];
      if (scope.id != widget.id ||
          entry == null ||
          entry.parent != null ||
          entry.topic != scope.topic ||
          id == widget.id) {
        return;
      }
      ThreadPage.openEntry(source, entry);
    }

    final draft = ref.watch(
      draftsProvider.select((d) => d.containsKey(widget.id)),
    );
    final focus = _highlight;
    final revealing = _scheduleReveal(board);
    final origin = _place;
    final checkpoint = widget.focusReplyId == null && widget._initial == null
        ? ref.watch(_readingSession.select((recent) => recent[widget.id]))
        : null;

    void useCheckpoint({required bool resume}) {
      if (checkpoint == null ||
          !mounted ||
          !canOpenPage(context) ||
          ref.read(_readingSession)[widget.id] != checkpoint) {
        return;
      }
      ThreadPage.forgetReading(ref, widget.id);
      if (resume) _restore(checkpoint.place, order: checkpoint.order);
    }

    Future<void> write() => _reply(post, items);
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Material(
          color: colors.surface,
          shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: _ThreadToolbar(
                  scope: scope,
                  hasReplies: items.isNotEmpty,
                  order: _order,
                  focus: focus,
                  query: _query,
                  onPick: (id, query) => _visit(
                    scope,
                    id,
                    keepOrigin: _query != null,
                    query: query,
                  ),
                  onEndSearch: () => setState(() => _query = null),
                  onUnread: (reply) =>
                      _visit(scope, reply.id, keepOrigin: true),
                  onPeople: openAll,
                  onTop: () => _visit(scope, null),
                  onRefresh: _refresh,
                ),
              ),
            ),
          ),
        ),
      ),

      // Scaffold places status messages above the composer. The trailing
      // space matches the sidebar and leaves the bar under the thread.
      bottomNavigationBar: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: side ? 320 : 0),
              child: _ReplyBar(
                avatar: board.me!.avatar,
                draft: draft,
                onWrite: write,
                onResume: origin != null && origin.available(board, repository)
                    ? () => _restore(origin)
                    : null,
                onLatest: items.isEmpty
                    ? null
                    : () => _visit(scope, items.last.id),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: PopScope<void>(
                    onPopInvokedWithResult: (popped, _) {
                      if (popped) _rememberOnExit(scope);
                    },
                    child: RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView.builder(
                        controller: scroll,
                        cacheExtent: revealing ? _fullSnapshot : null,
                        padding: compact
                            ? const EdgeInsets.fromLTRB(8, 10, 8, 18)
                            : const EdgeInsets.fromLTRB(14, 16, 14, 22),
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: replies.length + 2,
                        itemBuilder: (_, i) {
                          if (i == 0) {
                            final card = EntryCard(
                              post,
                              inThread: true,
                              onReply: write,
                            );
                            if (checkpoint == null ||
                                !checkpoint.place.available(
                                  board,
                                  repository,
                                )) {
                              return card;
                            }
                            return Column(
                              children: [
                                _ContinueReading(
                                  onResume: () => useCheckpoint(resume: true),
                                  onForget: () => useCheckpoint(resume: false),
                                ),
                                card,
                              ],
                            );
                          }
                          if (i == 1) {
                            return _ReplyHeader(
                              count: replies.length,
                              order: _order,
                              onChange: _sort,
                            );
                          }
                          final reply = replies[i - 2];
                          final active = reply.id == focus;
                          final last = i == replies.length + 1;
                          const radius = Radius.circular(17);
                          return ClipRRect(
                            key: ValueKey(reply.id),
                            borderRadius: BorderRadius.vertical(
                              top: i == 2 ? radius : Radius.zero,
                              bottom: last ? radius : Radius.zero,
                            ),
                            child: Material(
                              color: colors.surface,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Semantics(
                                    key: _positions.key(reply.id),
                                    selected: active ? true : null,
                                    child: EntryCard(
                                      reply,
                                      inThread: true,
                                      highlighted: active,
                                      onReply: directed
                                          ? () => _reply(
                                              post,
                                              items,
                                              replyTo: reply.id,
                                            )
                                          : null,
                                      onReveal: (id) => _visit(scope, id),
                                    ),
                                  ),
                                  if (!last)
                                    const Divider(indent: 16, endIndent: 16),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                if (side)
                  SizedBox(
                    width: 320,
                    child: _ThreadSidebar(
                      scope: scope,
                      board: board,
                      onChoose: choose,
                      openAll: openAll,
                      openRelated: openRelated,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
