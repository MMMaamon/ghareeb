part of 'network.dart';

/// Project a single discussion from the current audience-filtered snapshot.
/// A missing reply target never falls back to the discussion starter.
class _LiveDiscussion {
  _LiveDiscussion(this.board, this.root, this.speakers) {
    final replies = board.replies[root.id] ?? const <Entry>[];
    for (final reply in replies) {
      if (reply.topic != root.topic || reply.parent != root.id) continue;
      if (reply.authorId != root.authorId && reply.authorId != board.me!.id) {
        speakers.putIfAbsent(reply.authorId, () => speakers.length + 1);
      }
      turns.add(reply);
      final source = board.entries[reply.replyTo];
      if (source == null ||
          lostUnderstanding(reply) ||
          lostEffect(reply) ||
          lostCare(reply) ||
          lostGround(reply) ||
          reply.replyTargetUnavailable ||
          source.parent != root.id ||
          source.topic != root.topic ||
          !reply.created.isAfter(source.created)) {
        continue;
      }
      parents[reply.id] = source;
      children.putIfAbsent(source.id, () => []).add(reply);
    }
  }

  final Community board;
  final Entry root;
  final turns = <Entry>[];
  final parents = <String, Entry>{};
  final children = <String, List<Entry>>{};
  final Map<String, int> speakers;
  late final understanding = _understandingIndex(board);
  late final effects = _effectIndex(board);

  bool lostGround(Entry entry) =>
      entry.ground != null && !_groundIndex(board).contains(entry.id);
  bool lostCare(Entry entry) =>
      entry.checkIn != null && !_careIndex(board).contains(entry.id);
  bool lostEffect(Entry entry) =>
      entry.publicEffect != null && !effects.byReply.containsKey(entry.id);

  // The check and its answer only have meaning while the exact addressed
  // turn is visible. Keep a withdrawn link out of both branches and quotes.
  bool lostUnderstanding(Entry entry) =>
      entry.understanding != null && !understanding.contains(entry.id);

  late final relatedIds = <String>{
    for (final link in _bridges(board))
      if (link.root.id == root.id) link.source.id,
  };
  // Keep the exact choice, even after the author proposes a different move.
  late final practiceIds = <String>{
    for (final item in _practiceStories(board))
      if (item.source case final source? when source.parent == root.id)
        source.id,
  };
  late final updateIds = <String>{
    for (final story in _outcomes(board))
      if (story.root.id == root.id) story.update.id,
  };

  /// Include only direct ancestors and descendants of this particular reply.
  /// Siblings addressing another person do not belong to the exchange.
  List<Entry> timeline(String? branch) {
    if (branch == null) return [root, ...turns];
    final included = <String>{branch};
    var parent = parents[branch];
    while (parent != null && included.add(parent.id)) {
      parent = parents[parent.id];
    }
    final pending = <String>[branch];
    while (pending.isNotEmpty) {
      final next = children[pending.removeLast()];
      if (next == null) continue;
      for (final child in next) {
        if (included.add(child.id)) pending.add(child.id);
      }
    }
    return [root, ...turns.where((entry) => included.contains(entry.id))];
  }
}

// A source opens like a normal discussion from a feed or a profile.
// Within a discussion we can return to its caller, retaining the exact turn.
Future<void> _openPublicSource(
  BuildContext context,
  String id, {
  required bool hidden,
}) async {
  if (!canOpenPage(context)) return;
  final reader = context.findAncestorStateOfType<_LiveThreadState>();
  if (reader == null) {
    await _thread(context, id, hidden: hidden);
  } else {
    await reader._openLinked(id);
  }
}

typedef _LinkedStory = ({Entry story, Entry source});

typedef _ThreadJump = ({String id, bool hidden});

class _LiveThread extends ConsumerStatefulWidget {
  const _LiveThread({
    required this.entryId,
    this.hidden = false,
    this.previousRoot,
  });
  final String? previousRoot;
  final String entryId;
  final bool hidden;

  @override
  ConsumerState<_LiveThread> createState() => _LiveThreadState();
}

class _LiveThreadState extends ConsumerState<_LiveThread> {
  late bool _hidden = widget.hidden;
  late String _anchor = widget.entryId;
  int _reselect = 0;
  bool _diverse69 = true;
  // Don't renumber the remaining speakers when a live reply is withdrawn.
  final _numbers = <String, int>{};
  String? _branch;
  bool _branchLost = false;
  bool _revoked = false;
  late final String? _viewer;
  late final String? _rootId;

  @override
  void initState() {
    super.initState();
    final state = ref.read(liveProvider);
    _viewer = state.me?.id;
    final entry = state.board?.entries[widget.entryId];
    _rootId = entry?.parent ?? entry?.id;
    // Links and notifications open the original conversation in sequence.
    _diverse69 = entry?.parent == null;
  }

  bool _available(LiveState state) {
    final board = state.board;
    final entry = board?.entries[widget.entryId];
    final root = board?.entries[_rootId];
    if (_branch != null && board?.entries[_branch] == null) _branchLost = true;
    if (!state.signedIn ||
        _viewer == null ||
        state.me?.id != _viewer ||
        entry == null ||
        root == null ||
        root.parent != null ||
        (entry.parent ?? entry.id) != root.id ||
        entry.topic != root.topic) {
      _revoked = true;
    }
    return !_revoked;
  }

  void _move(String id, {String? branch, bool conceal = false}) {
    if (!mounted || !canOpenPage(context)) return;
    final state = ref.read(liveProvider);
    if (!_available(state)) return;
    final entry = state.board!.entries[id];
    if (entry == null || (entry.parent ?? entry.id) != _rootId) return;
    setState(() {
      // A reader can scroll back to the post and choose the same update again.
      if (_anchor == id && _branch == branch) _reselect++;
      _anchor = id;
      if (conceal) _hidden = true;
      _branch = branch;
      _branchLost = false;
    });
  }

  void _all() {
    final from = _branch;
    final board = ref.read(liveProvider).board;
    _move(_branchLost || board?.entries[from] == null ? widget.entryId : from!);
  }

  Future<void> _watch(String id, bool on) async {
    if (!mounted || !canOpenPage(context)) return;
    final state = ref.read(liveProvider);
    if (!_available(state) ||
        _branchLost ||
        id != _rootId ||
        state.busy ||
        state.watched.contains(id) != on) {
      return;
    }
    await _act(
      context,
      ref,
      'watch',
      {'post': id, 'enabled': !on},
      success: on ? null : context.tr('هتلاقي الردود الجديدة في «النشاط».'),
    );
  }

  Future<void> _copy(String id) async {
    if (!mounted || !canOpenPage(context)) return;
    final state = ref.read(liveProvider);
    if (!_available(state) || _branchLost) return;
    final entry = state.board!.entries[id];
    if (entry == null ||
        (entry.parent ?? entry.id) != _rootId ||
        (entry.parent != null && id != _anchor)) {
      return;
    }
    await _sharePost(context, id);
  }

  @override
  Widget build(BuildContext context) => _rootId == null
      ? _screen92(context)
      : _HistoryPane92(
          'thread:$_rootId',
          _screen92(context),
          anchor: widget.entryId,
        );
  Widget _screen92(BuildContext context) {
    ref.listen(liveProvider, (_, next) => _available(next));
    final state = ref.watch(liveProvider);
    final board = state.board;
    final ready = _available(state) && board != null;
    final branch = ready && _branch != null;
    final revealLabel = _hidden
        ? context.tr('إظهار الألقاب')
        : context.tr('إخفاء الألقاب');
    final compact =
        MediaQuery.sizeOf(context).width < 365 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    return PopScope<void>(
      canPop: !branch,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && branch) _all();
      },
      child: Scaffold(
        key: const ValueKey('live-thread'),
        appBar: AppBar(
          leading: IconButton(
            key: const ValueKey('live-thread-back'),
            onPressed: branch ? _all : () => closePage(context),
            tooltip: context.tr('رجوع'),
            icon: const BackButtonIcon(),
          ),
          title: Text(context.tr('النقاش')),
          actions: [
            if (ready && (widget.hidden || _hidden || _nameless91(context)))
              Tooltip(
                message: revealLabel,
                child: TextButton.icon(
                  key: const ValueKey('live-thread-mask'),
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  label: compact
                      ? Semantics(
                          label: revealLabel,
                          child: const SizedBox.shrink(),
                        )
                      : ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * .32,
                          ),
                          child: Text(
                            revealLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                ),
              ),
            const SizedBox(width: 6),
          ],
        ),
        body: SafeArea(
          child: !ready
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      context.tr('النقاش ده مبقاش متاح.'),
                      key: const ValueKey('live-thread-unavailable'),
                    ),
                  ),
                )
              : _timeline(board, state),
        ),
      ),
    );
  }

  Widget _timeline(Community board, LiveState state) {
    final view = _LiveDiscussion(board, board.entries[_rootId]!, _numbers);
    final history = state.history92?['thread:$_rootId'] as Json?;
    final page = history?['items'] as Json?;
    if (page != null && _branch == null) {
      final shown = (page['ids'] as List).whereType<String>().toSet();
      view.turns.removeWhere((r) => !shown.contains(r.id));
    }
    final branch = _branch;
    final missingBranch =
        branch != null && (_branchLost || !board.entries.containsKey(branch));
    final enhanced = _community72(ref);
    final pin = enhanced ? _pin69(state, view.root.id) : null;
    final highlights = enhanced && branch == null && view.turns.length > 1
        ? _distinctReplies69(view, pin)
        : const <Entry>[];
    final sort =
        highlights.isNotEmpty && (highlights.length > 1 || pin != null);
    final rows = sort && _diverse69
        ? [
            view.root,
            ...highlights,
            ...view.turns.where((r) => !highlights.contains(r)),
          ]
        : view.timeline(branch);
    final location = rows.indexWhere((e) => e.id == _anchor);
    final index = location < 0 ? 0 : location;
    final selected = rows[index];
    final wide = MediaQuery.sizeOf(context).width >= 680;
    final c = Theme.of(context).colorScheme;
    final center = ValueKey(('focus', selected.id));
    Widget card(int i) {
      final item = _turn(
        view,
        rows[i],
        i == index && index > 0,
        pinned: rows[i].id == pin,
      );
      if (i != 0 || !sort) return item;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          item,
          _ReplyOrder69(
            diverse: _diverse69,
            onChange: (value) {
              if (value == _diverse69) return;
              setState(() {
                _diverse69 = value;
                _anchor = view.root.id;
                _reselect++;
              });
            },
          ),
        ],
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (branch == null && history != null) const _Pager92('items'),
            if (!missingBranch)
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  wide ? 24 : 12,
                  8,
                  wide ? 24 : 12,
                  0,
                ),
                child: _controls(view.root, state),
              ),
            if (branch != null)
              TextButton.icon(
                key: const ValueKey('live-thread-all'),
                onPressed: _all,
                icon: const Icon(Icons.forum_outlined, size: 20),
                label: Text(context.tr('عرض كل الردود')),
              ),
            if (missingBranch)
              Padding(
                padding: const EdgeInsets.all(22),
                child: Text(context.tr('المشاركة دي مبقتش متاحة.')),
              )
            else
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 12),
                  // Anchor to an exact reply even far down a long discussion.
                  // Earlier entries scroll upward. A fresh snapshot alone
                  // never resets the reader's offset or loads every card.
                  child: CustomScrollView(
                    key: ValueKey((
                      'live-reader',
                      page?['after'],
                      selected.id,
                      branch,
                      _reselect,
                    )),
                    primary: false,
                    center: center,
                    slivers: [
                      if (index > 0)
                        SliverList.builder(
                          itemCount: index,
                          itemBuilder: (_, i) => card(index - i - 1),
                        ),
                      SliverList.builder(
                        key: center,
                        itemCount: rows.length - index,
                        itemBuilder: (_, i) => card(index + i),
                      ),
                      if (view.turns.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Column(
                              children: [
                                const SizedBox(
                                  width: 108,
                                  height: 68,
                                  child: CharacterScene.listen(),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  view.root.intent?.replyHint ??
                                      context.tr('لسه ما سمعناش رأيك.'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: c.onSurfaceVariant,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Entry> _historyItems(LiveState state) {
    final board = state.board;
    if (!mounted || !_available(state) || board == null || _branch != null) {
      return const [];
    }
    // The shared projection is newest first. The story reads from the start.
    return [
      for (final story in _outcomes(board).reversed)
        if (story.root.id == _rootId) story.update,
    ];
  }

  Future<void> _history() async {
    if (!mounted ||
        !canOpenPage(context) ||
        _historyItems(ref.read(liveProvider)).isEmpty) {
      return;
    }
    final id = await showPageSheet<String>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => Consumer(
        builder: (context, ref, _) =>
            _ThreadHistory(updates: _historyItems(ref.watch(liveProvider))),
      ),
    );
    if (!mounted || id == null) return;
    if (_historyItems(ref.read(liveProvider)).any((item) => item.id == id)) {
      _move(id);
    }
  }

  List<_LinkedStory> _relatedItems(
    LiveState state,
    String source, {
    required bool practices,
  }) {
    if (!mounted || !_available(state) || _branchLost) return const [];
    final board = state.board!;
    if (practices) {
      return [
        for (final item in _practiceStories(board))
          if (item.source case final move?
              when move.id == source && move.parent == _rootId)
            (story: item.story, source: move),
      ];
    }
    return [
      for (final link in _bridges(board))
        if (link.source.id == source && link.root.id == _rootId)
          (story: link.story, source: link.source),
    ];
  }

  Future<void> _related(String source, {bool practices = false}) async {
    if (!mounted ||
        !canOpenPage(context) ||
        _relatedItems(
          ref.read(liveProvider),
          source,
          practices: practices,
        ).isEmpty) {
      return;
    }
    final selected = await showPageSheet<String>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final state = ref.watch(liveProvider);
          final links = _relatedItems(state, source, practices: practices);
          return _RelatedStories(
            practices: practices,
            links: links,
            aliases: !_hidden
                ? {
                    for (final row in links)
                      row.story.authorId:
                          state.board!.members[row.story.authorId]!.name,
                  }
                : const {},
          );
        },
      ),
    );
    if (!mounted || selected == null) return;
    await _openLinked(selected, from: source, practices: practices);
  }

  Future<void> _openLinked(
    String id, {
    String? from,
    bool practices = false,
  }) async {
    if (!mounted || !canOpenPage(context)) return;
    final state = ref.read(liveProvider);
    if (!_available(state) || _branchLost) return;
    final board = state.board!;
    final target = board.entries[id];
    if (target == null) return;
    // Recheck the relationship, not just the target: unlinking leaves
    // both public posts individually readable.
    final valid = from == null
        ? _quoteSource(board, board.entries[_rootId]!)?.id == id
        : _relatedItems(
            state,
            from,
            practices: practices,
          ).any((link) => link.story.id == id);
    if (!valid) return;
    final destination = target.parent ?? target.id;
    if (destination == _rootId) return;
    if (widget.previousRoot == destination) {
      closePage<_ThreadJump>(context, (id: id, hidden: _hidden));
      return;
    }
    final back = await pushPage<_ThreadJump>(
      context,
      (_) => _LiveThread(entryId: id, hidden: _hidden, previousRoot: _rootId),
      private: true,
    );
    if (!mounted || back == null) return;
    // An explicit jump back must never reveal aliases that were hidden
    // in either discussion. Normal Back preserves the old scroll offset.
    _move(back.id, conceal: back.hidden);
  }

  Future<void> _browse(
    String root, {
    String? related,
    String? effectTarget,
  }) async {
    if (!mounted ||
        !canOpenPage(context) ||
        !_available(ref.read(liveProvider))) {
      return;
    }
    final pick = await showPageSheet<_ReplyPick>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => _ReplyBrowser(
        root: root,
        viewer: _viewer!,
        hidden: _hidden,
        related: related,
        effectTarget: effectTarget,
      ),
    );
    if (!mounted ||
        pick == null ||
        (_branch != null && related == null && effectTarget == null)) {
      return;
    }
    final state = ref.read(liveProvider);
    if (!_available(state)) return;
    // The post can remain visible even though an ancestor was withdrawn
    // while the sheet was closing. Re-resolve the chosen relationship.
    final current = _ThreadReplies(state.board!, root);
    if (pick.id != root && !current.reachable.contains(pick.id)) return;
    if (pick.effect case final edge?) {
      final item = current.effects[edge.reply];
      if (_branchLost ||
          item == null ||
          item.target.id != edge.target ||
          (effectTarget != null && effectTarget != edge.target) ||
          (pick.id != edge.reply && pick.id != edge.target)) {
        return;
      }
    }
    if (pick.exchange case final edge?) {
      final item = current.exchanges[edge.check];
      if (_branchLost ||
          item == null ||
          item.target.id != edge.target ||
          item.answer?.id != edge.answer ||
          !{edge.target, edge.check, edge.answer}.contains(pick.id)) {
        return;
      }
    }
    if (pick.exchange != null || pick.effect != null) {
      // A branch may exclude the return to an earlier turn. In that case
      // leave it rather than redirecting the reader to its first row.
      final branch = _branch;
      final stay =
          branch != null &&
          _LiveDiscussion(
            state.board!,
            state.board!.entries[root]!,
            _numbers,
          ).timeline(branch).any((e) => e.id == pick.id);
      _move(pick.id, branch: stay ? branch : null);
      return;
    }
    if (pick.prompt != null &&
        current.answers[pick.prompt]?.id != pick.id &&
        current.sources[pick.prompt]?.id != pick.id) {
      return;
    }
    if (pick.moveId case final moveId?) {
      final target = current.moveTargets[moveId];
      if (target == null || (pick.id != moveId && pick.id != target.id)) {
        return;
      }
    }
    if (pick.reply && !current.pending.contains(pick.id)) return;
    _move(pick.id);
    if (pick.reply && !state.busy) {
      await _composeLive(context, parent: root, replyTo: pick.id);
    }
  }

  Widget _controls(Entry root, LiveState state) {
    final on = state.watched.contains(root.id);
    final share = context.tr('نسخ رابط النقاش');
    final browse =
        _branch == null && (state.board?.replies[root.id]?.isNotEmpty ?? false);
    final width =
        MediaQuery.sizeOf(context).width /
        (MediaQuery.textScalerOf(context).scale(15) / 15);
    final showLabel = width >= (browse ? 540 : 370);
    final browseHint = context.tr('اختار ردّ من النقاش');
    void openReplies() => _browse(root.id);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Semantics(
            toggled: on,
            child: FilledButton.tonalIcon(
              key: const ValueKey('live-thread-watch'),
              onPressed: state.busy ? null : () => _watch(root.id, on),
              icon: Icon(
                on
                    ? Icons.notifications_active
                    : Icons.notifications_none_rounded,
                size: 20,
              ),
              label: Text(
                on
                    ? context.tr('إلغاء متابعة النقاش')
                    : context.tr('تابع النقاش'),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (browse) ...[
          if (width >= 365)
            Flexible(
              child: Tooltip(
                message: browseHint,
                child: TextButton.icon(
                  key: const ValueKey('live-thread-browse'),
                  onPressed: openReplies,
                  icon: const Icon(Icons.forum_outlined, size: 20),
                  label: Text(context.tr('الردود')),
                ),
              ),
            )
          else
            IconButton(
              key: const ValueKey('live-thread-browse'),
              onPressed: openReplies,
              tooltip: browseHint,
              style: IconButton.styleFrom(minimumSize: const Size.square(48)),
              icon: const Icon(Icons.forum_outlined),
            ),
        ],
        if (showLabel)
          Flexible(
            child: TextButton.icon(
              key: const ValueKey('live-thread-share'),
              onPressed: () => _copy(root.id),
              icon: const Icon(Icons.link_rounded, size: 22),
              label: Text(share),
            ),
          )
        else
          IconButton(
            key: const ValueKey('live-thread-share'),
            onPressed: () => _copy(root.id),
            tooltip: share,
            style: IconButton.styleFrom(minimumSize: const Size.square(48)),
            icon: const Icon(Icons.link_rounded),
          ),
      ],
    );
  }

  String _speaker(_LiveDiscussion view, Entry entry) {
    if (entry.authorId == view.root.authorId) return context.tr('صاحب النقاش');
    if (entry.authorId == _viewer) return context.tr('ردّك');
    final number = MaterialLocalizations.of(
      context,
    ).formatDecimal(view.speakers[entry.authorId]!);
    return context.tr('مشارك {0}', [number]);
  }

  Widget _turn(
    _LiveDiscussion view,
    Entry entry,
    bool focus, {
    required bool pinned,
  }) {
    final c = Theme.of(context).colorScheme;
    final root = entry.parent == null;
    final original = view.parents[entry.id];
    final missing =
        !root &&
        (entry.replyTargetUnavailable ||
            view.lostUnderstanding(entry) ||
            view.lostEffect(entry) ||
            view.lostCare(entry) ||
            view.lostGround(entry) ||
            (entry.replyTo != null && original == null));
    final effect = view.effects.byReply[entry.id];
    final effects = view.effects.byTarget[entry.id];
    final hasChecks =
        entry.understanding == null &&
        _branch == null &&
        view.understanding.byTarget[entry.id]?.isNotEmpty == true;
    final isHost = entry.authorId == view.root.authorId;
    final children = view.children[entry.id];
    // Skip only the redundant branch button when every child already
    // appears in a scoped card. Keep it if any conversation goes further.
    final linked =
        children != null &&
        children.any(
          (child) =>
              view.children.containsKey(child.id) ||
              (!view.effects.byReply.containsKey(child.id) &&
                  view.understanding.byCheck[entry.id]?.answer?.id != child.id),
        );
    final quote =
        original ?? effect?.target ?? (focus && !missing ? view.root : null);
    final inset = MediaQuery.sizeOf(context).width > 540 ? 34.0 : 8.0;
    final topic = topics[entry.topic]!;
    return Padding(
      key: ValueKey('live-thread-entry-${entry.id}'),
      padding: EdgeInsetsDirectional.only(
        top: 12,
        start: !root && !isHost ? inset : 0,
        end: !root && isHost ? inset : 0,
      ),
      child: Material(
        color: isHost && !root
            ? Color.alphaBlend(c.primary.withValues(alpha: .06), c.surface)
            : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: focus ? c.primary : c.outlineVariant,
            width: focus ? 2 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (pinned) _PinBadge69(entry.id),
              if (root)
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(
                      topic.label,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        fontWeight: FontWeight.bold,
                        color: topicInk(context, topic),
                      ),
                    ),
                    if (entry.invitesMoves)
                      Text(
                        context.tr('لو مكاني؟'),
                        style: TextStyle(
                          color: c.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    if (entry.intent case final intent?)
                      Text(
                        intent.label,
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 14,
                        ),
                      ),
                  ],
                ),
              if (_hidden)
                // Its own button for a screen reader, apart from the words.
                Semantics(
                  container: true,
                  button: true,
                  child: InkWell(
                    key: ValueKey('live-thread-speaker-${entry.id}'),
                    onTap: () {
                      if (!mounted || !canOpenPage(context)) return;
                      final state = ref.read(liveProvider);
                      if (_available(state) &&
                          state.board!.entries[entry.id]?.authorId ==
                              entry.authorId) {
                        _profile(context, entry.authorId, fromEntry: entry);
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 2,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _speaker(view, entry),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: c.primary,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            _age(context, entry.created),
                            style: TextStyle(
                              color: c.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else ...[
                _MemberBar(
                  memberId: entry.authorId,
                  time: entry.created,
                  fromEntry: entry,
                  hidden: false,
                ),
                if (isHost && !root)
                  Text(
                    context.tr('صاحب النقاش'),
                    style: TextStyle(
                      color: c.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
              if (entry.replyStyle case final style?) _StyleLine(style),
              if (entry.outcome case final outcome?
                  when isHost && view.updateIds.contains(entry.id))
                Align(
                  key: ValueKey('live-thread-outcome-${entry.id}'),
                  alignment: AlignmentDirectional.centerStart,
                  child: _OutcomeLabel(outcome),
                ),
              if (focus && !root)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: TextButton.icon(
                        key: const ValueKey('live-thread-top'),
                        onPressed: () => _move(view.root.id, branch: _branch),
                        icon: const Icon(
                          Icons.vertical_align_top_rounded,
                          size: 18,
                        ),
                        label: Text(context.tr('أول النقاش')),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('live-thread-share-reply'),
                      onPressed: () => _copy(entry.id),
                      tooltip: context.tr('نسخ رابط الردّ'),
                      style: IconButton.styleFrom(
                        minimumSize: const Size.square(48),
                      ),
                      icon: const Icon(Icons.link_rounded),
                    ),
                  ],
                ),
              if (root && (entry.quoteId != null || entry.quoteUnavailable))
                _SourceQuote(story: entry, hidden: _hidden),
              if (missing)
                Text(
                  context.tr('المشاركة دي مبقتش متاحة.'),
                  style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
                )
              else if (entry.passage != null &&
                  _passageIndex(view.board).containsKey(entry.id))
                KeyedSubtree(
                  key: ValueKey('live-thread-quote-${entry.id}'),
                  child: _PassageQuote(
                    entry,
                    hidden: _hidden,
                    onOpen: () => _move(
                      (entry.replyTo ?? entry.parent)!,
                      branch: _branch,
                    ),
                  ),
                )
              else if (quote != null)
                _quote(view, entry, quote),
              if (entry.checkIn case final intent?
                  when !missing && !view.lostCare(entry))
                _CareTag(intent),
              if (!missing && effect != null)
                KeyedSubtree(
                  key: ValueKey('live-thread-effect-${entry.id}'),
                  child: _EffectStamp(effect.kind, small: true),
                ),
              if (entry.move case final move? when !missing)
                Align(
                  key: ValueKey('live-thread-move-${entry.id}'),
                  alignment: AlignmentDirectional.centerStart,
                  child: _MoveLabel(move),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
                child: _EntryWords(
                  entry,
                  child: switch (entry.practice) {
                    final practice? => KeyedSubtree(
                      key: ValueKey('live-thread-body-${entry.id}'),
                      child: _PracticeBody(practice),
                    ),
                    null when entry.heard != null && !missing => KeyedSubtree(
                      key: ValueKey('live-thread-body-${entry.id}'),
                      child: _HeardWords(entry),
                    ),
                    null when entry.isVoice && !missing => KeyedSubtree(
                      key: ValueKey('live-thread-body-${entry.id}'),
                      child: _VoiceText(entry),
                    ),
                    null when entry.ground != null && !missing => KeyedSubtree(
                      key: ValueKey('live-thread-body-${entry.id}'),
                      child: _GroundText(entry),
                    ),
                    null => Text(
                      entry.body,
                      textDirection: contentDirection(entry.body, null),
                      key: ValueKey('live-thread-body-${entry.id}'),
                      style: TextStyle(
                        fontSize: root ? 18 : 16,
                        height: 1.7,
                        fontWeight: root ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  },
                ),
              ),
              if (!missing &&
                  effects != null &&
                  effects.isNotEmpty &&
                  (_branch == null || !root))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: ValueKey('live-thread-effects-${entry.id}'),
                    icon: _ImpactPose(effects.first.kind, size: 30),
                    label: Text(context.tr('الكلام ده فرّق إزاي؟')),
                    onPressed: () =>
                        _browse(view.root.id, effectTarget: entry.id),
                  ),
                ),
              if (!missing && (hasChecks || entry.understanding != null))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: ValueKey('live-thread-understanding-${entry.id}'),
                    icon: const Icon(Icons.forum_outlined, size: 19),
                    label: Text(
                      entry.understanding?.label ??
                          context.tr('الكلام اتفهم إزاي؟'),
                    ),
                    onPressed: () => _browse(view.root.id, related: entry.id),
                  ),
                ),
              if (entry.move != null &&
                  !missing &&
                  view.practiceIds.contains(entry.id))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonal(
                    key: ValueKey('live-thread-practices-${entry.id}'),
                    onPressed: () => _related(entry.id, practices: true),
                    child: Text(context.tr('تجارب على الخطوة دي')),
                  ),
                ),
              if (view.relatedIds.contains(entry.id))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonalIcon(
                    key: ValueKey('live-related-${entry.id}'),
                    icon: const Icon(Icons.forum_outlined, size: 19),
                    label: Text(context.tr('مواقف بدأت من هنا')),
                    onPressed: () => _related(entry.id),
                  ),
                ),
              if (root && _branch == null && view.updateIds.isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('live-thread-history'),
                    icon: const Icon(Icons.history_rounded, size: 20),
                    label: Text(context.tr('تطوّر الموقف')),
                    onPressed: _history,
                  ),
                ),
              if (_branch == null &&
                  _readCommunity72(ref) &&
                  !missing &&
                  (root ? view.parents.isNotEmpty : children != null) &&
                  _circleIndex(view.board).visible(entry.id))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonalIcon(
                    key: ValueKey('branch-open-${entry.id}'),
                    onPressed: () =>
                        _openBranch68(context, entry.id, hidden: _hidden),
                    icon: const Icon(Icons.account_tree_outlined, size: 19),
                    label: Text(context.tr('الحوار خطوة بخطوة')),
                  ),
                ),
              if (_branch == null && !root && linked)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: ValueKey('live-thread-dialogue-${entry.id}'),
                    onPressed: () => _move(entry.id, branch: entry.id),
                    icon: const Icon(Icons.forum_outlined, size: 19),
                    label: Text(context.tr('شوف اللي حصل بعد الردّ')),
                  ),
                ),
              const Divider(),
              _EntryActions(entryId: entry.id, inThread: true, hidden: _hidden),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quote(_LiveDiscussion view, Entry comment, Entry source) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('live-thread-quote-${comment.id}'),
        onTap: () => _move(source.id, branch: _branch),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: c.primary, width: 3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                source.parent == null
                    ? context.tr('المنشور الأصلي')
                    : _hidden
                    ? _speaker(view, source)
                    : view.board.members[source.authorId]?.name ??
                          context.tr('التعليق الأصلي'),
                style: TextStyle(
                  color: c.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                source.body,
                textDirection: contentDirection(source.body, null),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.onSurfaceVariant,
                  fontSize: 15,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Show the exact words that sparked the stories, followed by each
/// person's own experience. No author data is passed in masked mode.
class _RelatedStories extends StatelessWidget {
  const _RelatedStories({
    required this.links,
    required this.aliases,
    required this.practices,
  });
  final List<_LinkedStory> links;
  final bool practices;
  final Map<String, String> aliases;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final source = links.firstOrNull?.source;
    final prefix = practices ? 'live-thread-practices' : 'live-related';
    return SafeArea(
      child: ListView.builder(
        key: ValueKey('$prefix-sheet'),
        shrinkWrap: true,
        itemCount: links.length + 1,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        practices
                            ? context.tr('تجارب على الخطوة دي')
                            : context.tr('مواقف بدأت من هنا'),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      key: ValueKey('$prefix-close'),
                      tooltip: context.tr('إلغاء'),
                      icon: const Icon(Icons.close),
                      onPressed: () => closePage<String>(context),
                    ),
                  ],
                ),
                if (source == null)
                  Text(context.tr('مفيش مواقف مرتبطة متاحة دلوقتي.'))
                else ...[
                  Text(
                    practices
                        ? context.tr('شوف كل واحد عمل إيه وإيه اللي حصل بعدها.')
                        : context.tr('كل شخص حكى موقف شبهه واتصرّف بطريقته.'),
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: c.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    key: ValueKey('$prefix-source'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Color.alphaBlend(
                        c.primary.withValues(alpha: .09),
                        c.surface,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 58,
                          height: 46,
                          child: CharacterScene.listen(),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (source.move case final move? when practices)
                                _MoveLabel(move),
                              Text(
                                source.body,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                textDirection: contentDirection(
                                  source.body,
                                  null,
                                ),
                                style: TextStyle(
                                  fontSize: 16,
                                  height: 1.6,
                                  fontWeight: FontWeight.w600,
                                  color: c.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            );
          }
          final item = links[index - 1];
          final story = item.story;
          final caption = !practices
              ? topics[story.topic]!.label
              : story.authorId == item.source.authorId
              ? context.tr('تجربة صاحب الخطوة')
              : context.tr('تجربة شخص تاني');
          final alias = aliases[story.authorId];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (index > 1) const Divider(height: 8),
              InkWell(
                key: ValueKey('$prefix-open-${story.id}'),
                onTap: () => closePage(context, story.id),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 5,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Text(
                            alias == null
                                ? caption
                                : practices
                                ? '$alias · $caption'
                                : alias,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              fontWeight: FontWeight.w700,
                              color: c.primary,
                            ),
                          ),
                          Text(
                            _age(context, story.created),
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: c.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      if (story.practice case final practice?)
                        _PracticeBody(practice, compact: true)
                      else
                        Text(
                          story.body,
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          textDirection: contentDirection(story.body, null),
                          style: const TextStyle(fontSize: 16, height: 1.7),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        practices
                            ? context.tr('اقرأ التجربة')
                            : context.tr('اقرأ الموقف'),
                        style: TextStyle(
                          fontSize: 14,
                          color: c.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Only the author's public words appear here. Opening the update restores
/// its exact reply context in the existing discussion, including redactions.
class _ThreadHistory extends StatelessWidget {
  const _ThreadHistory({required this.updates});
  final List<Entry> updates;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return SafeArea(
      child: ListView.builder(
        key: const ValueKey('live-thread-history-sheet'),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        itemCount: updates.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('تطوّر الموقف'),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('live-thread-history-close'),
                      icon: const Icon(Icons.close),
                      tooltip: context.tr('إلغاء'),
                      onPressed: () => closePage<String>(context),
                    ),
                  ],
                ),
                Text(
                  updates.isEmpty
                      ? context.tr('المشاركة دي مبقتش متاحة.')
                      : context.tr('لاحقًا في نفس الموقف'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: c.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
              ],
            );
          }
          final update = updates[index - 1];
          return Column(
            key: ValueKey('live-thread-history-row-${update.id}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Divider(height: 12),
              InkWell(
                key: ValueKey('live-thread-history-open-${update.id}'),
                onTap: () => closePage(context, update.id),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _OutcomeLabel(update.outcome!),
                          Text(
                            _age(context, update.created),
                            style: TextStyle(
                              color: c.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _EntryWords(
                        update,
                        child: Text(
                          update.body,
                          textDirection: contentDirection(update.body, null),
                          style: const TextStyle(height: 1.65, fontSize: 16),
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        context.tr('اقرأ الردّ في سياقه'),
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: c.primary,
                          height: 1.8,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The index holds no identity or text beyond the visible thread. The same
/// checks run for a tap as for a refresh, including every ancestor.
class _ThreadReplies {
  _ThreadReplies(Community board, String rootId) {
    final root = board.entries[rootId];
    if (root == null || root.parent != null) return;
    for (final entry in board.replies[rootId] ?? const <Entry>[]) {
      final target = board.entries[entry.replyTo ?? root.id];
      if (entry.replyTargetUnavailable ||
          entry.topic != root.topic ||
          target == null ||
          (target.id != root.id && !reachable.contains(target.id)) ||
          !entry.created.isAfter(target.created)) {
        continue;
      }
      reachable.add(entry.id);
      rows.add(entry);
    }
    // Keep the projection's grouping by target and its latest choice per
    // participant. The unfiltered thread still contains earlier replies.
    if (rows.any((entry) => entry.move != null)) {
      for (final group in _moveGroups(board)) {
        if (group.root.id != rootId) continue;
        final target = group.target;
        if (target.id != rootId && !reachable.contains(target.id)) continue;
        for (final choice in group.choices) {
          final answer = choice.answer;
          if (reachable.contains(answer.id) &&
              (answer.replyTo ?? rootId) == target.id) {
            moveTargets[answer.id] = target;
          }
        }
      }
    }
    // Only explicitly published explanations belong here. The viewer's
    // own reaction on a post never supplies a title, author or connection.
    for (final item in _effectIndex(board).all) {
      if (item.reply.parent == rootId && reachable.contains(item.reply.id)) {
        effects[item.reply.id] = item;
      }
    }
    for (final item in _understandingIndex(board).all) {
      if (item.check.parent == rootId &&
          reachable.contains(item.check.id) &&
          (item.answer == null || reachable.contains(item.answer?.id))) {
        exchanges[item.check.id] = item;
      }
    }
    for (final turn in _dialogues(board)) {
      if (turn.root.id == rootId && reachable.contains(turn.response.id)) {
        answers[turn.prompt.id] = turn.response;
      }
    }
    for (final turn in _prompts(board)) {
      if (turn.root.id != rootId || !reachable.contains(turn.prompt.id)) {
        continue;
      }
      sources[turn.prompt.id] = turn.source;
      if (turn.source.authorId == board.me?.id &&
          !answers.containsKey(turn.prompt.id)) {
        pending.add(turn.prompt.id);
      }
    }
  }

  final rows = <Entry>[];
  final reachable = <String>{};
  final sources = <String, Entry>{};
  final answers = <String, Entry>{};
  final moveTargets = <String, Entry>{};
  final exchanges = <String, _UnderstandingExchange>{};
  final effects = <String, _EffectStory>{};
  final pending = <String>{};
}

enum _ReplyGroup { pending, paired, moves, understanding, effects }

typedef _ReplyPick = ({
  String id,
  String? prompt,
  String? moveId,
  ({String target, String check, String? answer})? exchange,
  ({String target, String reply})? effect,
  bool reply,
});

/// Rebuild from the current audience-filtered snapshot when a post changes.
class _ReplyBrowser extends ConsumerStatefulWidget {
  const _ReplyBrowser({
    required this.root,
    required this.viewer,
    required this.hidden,
    this.related,
    this.effectTarget,
  });
  final String root, viewer;
  final bool hidden;
  final String? related, effectTarget;
  @override
  ConsumerState<_ReplyBrowser> createState() => _ReplyBrowserState();
}

class _ReplyBrowserState extends ConsumerState<_ReplyBrowser> {
  // A style and a conversation group are mutually exclusive.
  late Object? filter = widget.effectTarget != null
      ? _ReplyGroup.effects
      : widget.related == null
      ? null
      : _ReplyGroup.understanding;
  String? moveTarget;

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    final root = board?.entries[widget.root];
    if (board == null || board.me?.id != widget.viewer || root == null) {
      return SafeArea(
        child: ListTile(
          title: Text(context.tr('المشاركة دي مبقتش متاحة.')),
          trailing: IconButton(
            icon: const Icon(Icons.close),
            tooltip: context.tr('إلغاء'),
            onPressed: () => closePage<_ReplyPick>(context),
          ),
        ),
      );
    }
    final index = _ThreadReplies(board, root.id);
    final available = index.rows
        .map((e) => e.replyStyle)
        .whereType<ReplyStyle>()
        .toSet();
    final moves = filter == _ReplyGroup.moves;
    final multipleTargets =
        moves &&
        index.moveTargets.values.map((target) => target.id).toSet().length > 1;
    final understanding = filter == _ReplyGroup.understanding;
    final related = widget.related;
    final effects = filter == _ReplyGroup.effects;
    final effectTarget = widget.effectTarget;
    final visible = effects
        ? [
            for (final item in index.effects.values)
              if (effectTarget == null || effectTarget == item.target.id)
                item.reply,
          ]
        : understanding
        ? [
            for (final item in index.exchanges.values)
              if (related == null ||
                  related == item.target.id ||
                  related == item.check.id ||
                  related == item.answer?.id)
                item.check,
          ]
        : moves
        ? [
            for (final pair in index.moveTargets.entries)
              if (moveTarget == null || pair.value.id == moveTarget)
                board.entries[pair.key]!,
          ]
        : index.rows
              .where(
                (entry) => switch (filter) {
                  _ReplyGroup.pending => index.pending.contains(entry.id),
                  _ReplyGroup.paired => index.answers.containsKey(entry.id),
                  ReplyStyle style => entry.replyStyle == style,
                  _ => true,
                },
              )
              .toList(growable: false);
    final c = Theme.of(context).colorScheme;

    Widget chip(String id, Object? choice, String label) => ChoiceChip(
      key: ValueKey('live-style-filter-$id'),
      label: Text(label),
      selected: choice == filter,
      onSelected: (on) => setState(() {
        filter = on ? choice : null;
        moveTarget = null;
      }),
    );

    return SafeArea(
      child: ListView.builder(
        key: ValueKey(('live-styles', filter, moveTarget)),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        itemCount: visible.length + 1,
        itemBuilder: (context, row) {
          if (row == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        effectTarget != null
                            ? context.tr('فرق معايا')
                            : related != null
                            ? Understanding.check.label
                            : context.tr('اختار ردّ من النقاش'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('live-style-close'),
                      icon: const Icon(Icons.close),
                      tooltip: context.tr('إلغاء'),
                      onPressed: () => closePage<_ReplyPick>(context),
                    ),
                  ],
                ),
                if (related == null && effectTarget == null)
                  Wrap(
                    spacing: 8,
                    runSpacing: 3,
                    children: [
                      chip('all', null, context.tr('الكل')),
                      if (index.effects.isNotEmpty || effects)
                        chip(
                          'effects',
                          _ReplyGroup.effects,
                          context.tr('فرق معايا'),
                        ),
                      if (index.exchanges.isNotEmpty || understanding)
                        chip(
                          'understanding',
                          _ReplyGroup.understanding,
                          Understanding.check.label,
                        ),
                      if (index.moveTargets.isNotEmpty || moves)
                        chip(
                          'moves',
                          _ReplyGroup.moves,
                          context.tr('أول خطوة'),
                        ),
                      if (index.pending.isNotEmpty ||
                          filter == _ReplyGroup.pending)
                        chip(
                          'pending',
                          _ReplyGroup.pending,
                          context.tr('ردود ليك'),
                        ),
                      if (index.answers.isNotEmpty ||
                          filter == _ReplyGroup.paired)
                        chip(
                          'paired',
                          _ReplyGroup.paired,
                          context.tr('حوار متبادل'),
                        ),
                      for (final style in ReplyStyle.values)
                        if (available.contains(style) || filter == style)
                          chip(style.name, style, style.label),
                    ],
                  ),
                if (moveTarget != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      key: const ValueKey('live-style-move-reset'),
                      icon: const Icon(Icons.filter_alt_off_outlined, size: 19),
                      label: Text(context.tr('كل الاختيارات')),
                      onPressed: () => setState(() => moveTarget = null),
                    ),
                  ),
                if (visible.isEmpty ||
                    (filter is _ReplyGroup && !understanding && !effects))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      visible.isEmpty
                          ? related != null || effectTarget != null
                                ? context.tr('المشاركة دي مبقتش متاحة.')
                                : context.tr('مفيش ردود مطابقة')
                          : moves
                          ? context.tr(
                              'كل شخص اختار يبدأ بإيه وليه؟ هنا آخر اختيار لكل شخص على نفس الكلام.',
                            )
                          : filter == _ReplyGroup.pending
                          ? context.tr('ردود على كلامك لسه ما جاوبتش عليها')
                          : context.tr(
                              'شوف ردّ صاحب الكلام على السؤال أو الاختلاف.',
                            ),
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        fontSize: 14,
                        height: 1.6,
                      ),
                    ),
                  ),
              ],
            );
          }
          final entry = visible[row - 1];
          if (effects) {
            final item = index.effects[entry.id]!;
            return Column(
              key: ValueKey('live-style-effect-${entry.id}'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (row > 1)
                  const Divider(height: 20)
                else
                  const SizedBox(height: 8),
                _EffectCard(
                  item: item,
                  hidden: widget.hidden,
                  actions: false,
                  onOpen: (e) => closePage<_ReplyPick>(context, (
                    id: e.id,
                    prompt: null,
                    moveId: null,
                    exchange: null,
                    effect: (target: item.target.id, reply: item.reply.id),
                    reply: false,
                  )),
                ),
              ],
            );
          }
          if (understanding) {
            final item = index.exchanges[entry.id]!;
            return Column(
              key: ValueKey('live-style-understanding-${entry.id}'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (row > 1)
                  const Divider(height: 20)
                else
                  const SizedBox(height: 8),
                _UnderstandingCard(
                  item: item,
                  hidden: widget.hidden,
                  actions: false,
                  onOpen: (e) => closePage<_ReplyPick>(context, (
                    id: e.id,
                    prompt: null,
                    moveId: null,
                    effect: null,
                    exchange: (
                      target: item.target.id,
                      check: item.check.id,
                      answer: item.answer?.id,
                    ),
                    reply: false,
                  )),
                ),
                if (item.answer == null)
                  Text(
                    item.target.authorId == widget.viewer
                        ? context.tr('مستني توضيحك')
                        : context.tr('مستني ردّ'),
                    style: TextStyle(
                      color: c.onSurfaceVariant,
                      height: 1.55,
                      fontSize: 14,
                    ),
                  ),
              ],
            );
          }
          final answer = index.answers[entry.id];
          final source = moves
              ? index.moveTargets[entry.id]
              : index.sources[entry.id];
          final mine = source?.authorId == widget.viewer;
          final showSource =
              !moves ||
              row == 1 ||
              index.moveTargets[visible[row - 2].id]?.id != source?.id;
          void select(String id, {String? prompt, bool reply = false}) =>
              closePage<_ReplyPick>(context, (
                id: id,
                prompt: prompt,
                moveId: moves ? entry.id : null,
                exchange: null,
                effect: null,
                reply: reply,
              ));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Divider(height: 12),
              if (source != null && filter is _ReplyGroup && showSource)
                Row(
                  children: [
                    Expanded(
                      child: _ThreadExcerpt(
                        key: ValueKey('live-style-source-${entry.id}'),
                        entry: source,
                        label: mine
                            ? context.tr('كلامك في البداية')
                            : source.parent == null
                            ? context.tr('المنشور الأصلي')
                            : context.tr('التعليق الأصلي'),
                        onTap: () =>
                            select(source.id, prompt: moves ? null : entry.id),
                      ),
                    ),
                    if (multipleTargets && moveTarget == null)
                      IconButton(
                        key: ValueKey('live-style-move-scope-${source.id}'),
                        icon: const Icon(Icons.filter_alt_outlined),
                        tooltip: context.tr('اعرض اختيارات على الكلام ده بس'),
                        onPressed: () => setState(() => moveTarget = source.id),
                      ),
                  ],
                ),
              InkWell(
                key: ValueKey('live-style-open-${entry.id}'),
                onTap: () => select(entry.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (index.effects[entry.id] case final item?)
                        _EffectStamp(item.kind, small: true),
                      if (entry.replyStyle case final style?) _StyleLine(style),
                      if (entry.move case final move?)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: _MoveLabel(move),
                        ),
                      _EntryWords(
                        entry,
                        child: Text(
                          entry.body,
                          style: const TextStyle(height: 1.65, fontSize: 16),
                          textDirection: contentDirection(entry.body, null),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        context.tr('اقرأ الردّ في سياقه'),
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          height: 1.8,
                          color: c.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (answer != null && filter != null)
                _ThreadExcerpt(
                  key: ValueKey('live-style-return-${entry.id}'),
                  entry: answer,
                  label: mine
                      ? context.tr('ردّك بعدها')
                      : context.tr('ردّ صاحب الكلام'),
                  onTap: () => select(answer.id, prompt: entry.id),
                  accent: true,
                )
              else if (index.pending.contains(entry.id))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonalIcon(
                    key: ValueKey('live-style-reply-${entry.id}'),
                    icon: const Icon(Icons.reply_rounded, size: 20),
                    label: Text(
                      entry.replyStyle == ReplyStyle.ask
                          ? context.tr('ردّ على السؤال')
                          : context.tr('وضّح وجهة نظرك'),
                    ),
                    onPressed: () => select(entry.id, reply: true),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ThreadExcerpt extends StatelessWidget {
  const _ThreadExcerpt({
    super.key,
    required this.entry,
    required this.label,
    required this.onTap,
    this.accent = false,
  });

  final Entry entry;
  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: accent
          ? Color.alphaBlend(c.primary.withValues(alpha: .09), c.surface)
          : c.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: accent ? c.primary : c.onSurfaceVariant,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  height: 1.5,
                ),
              ),
              _EntryWords(
                entry,
                child: Text(
                  entry.body,
                  textDirection: contentDirection(entry.body, null),
                  style: const TextStyle(fontSize: 16, height: 1.6),
                  maxLines: accent ? 3 : 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
