part of 'network.dart';

enum _FeedMode {
  advice,
  missed,
  newest,
  all,
  following,
  recent,
  catchup,
  moves,
  effects,
  practice,
  dialogues,
  outcomes,
  bridges,
  watched,
  exchanges,
  portraits,
  waiting,
}

enum _ActivityScope {
  all,
  place,
  care,
  heard,
  opinion,
  reply,
  understanding,
  moves,
  effects,
  practice,
  update,
  quote,
  impact,
  follow,
}

class _SocialHome extends ConsumerStatefulWidget {
  const _SocialHome();
  @override
  ConsumerState<_SocialHome> createState() => _SocialHomeState();
}

class _SocialHomeState extends ConsumerState<_SocialHome> {
  int page = 0;
  String _shelf94 = 'savedPosts94';
  String _discover94 = 'people-tab94';
  final _origin94 = GlobalKey();
  final _feed94 = ScrollController();

  @override
  void dispose() {
    _feed94.dispose();
    super.dispose();
  }

  _ActivityScope _activityScope = _ActivityScope.all;
  String? topic;
  String query = '';
  bool search = false;
  _FeedMode mode = _FeedMode.all;
  bool _splitsOnly = false;
  bool _sentencesOnly = false;
  String _circleScope = 'all';
  String? _circlePerson;
  void _resetCircle() {
    _circlePerson = null;
    _circleScope = 'all';
  }

  _EffectScope _effectScope = _EffectScope.all;
  _PracticeScope _practiceScope = _PracticeScope.all;
  _MoveScope _moveScope = _MoveScope.all;
  _DialogueScope _dialogueScope = _DialogueScope.all;
  _UnderstandingScope? _understandingScope;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => openShared());
  }

  Future<void> openShared() async {
    if (!mounted) return;
    final control = ref.read(liveProvider.notifier);
    final focus = control.focus;
    final board = ref.read(liveProvider).board;
    if (board == null) return;
    if (focus.isEmpty) {
      await _openInvite75(context, ref);
      return;
    }
    final person = focus['person'], post = focus['post'];
    if (person != null && board.members.containsKey(person)) {
      await _profile(_origin94.currentContext ?? context, person);
    } else if (post != null && board.entries.containsKey(post)) {
      await _thread(_origin94.currentContext ?? context, post);
    } else {
      notice(context, context.tr('الرابط ده مش متاح حاليًا.'));
    }
    if (mounted) control.endFocus();
  }

  /// Follows the choice kept on this device. See [_names91].
  bool hidden = false;

  void _toggleAliases() => unawaited(_setNameless91(context, ref, !hidden));

  void go(int index, {bool returning = false}) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!returning &&
        index == 0 &&
        page == 0 &&
        !search &&
        _feed94.hasClients) {
      for (final position in _feed94.positions) {
        unawaited(
          position.animateTo(
            0,
            duration: const Duration(milliseconds: 270),
            curve: Curves.easeOutCubic,
          ),
        );
      }
      return;
    }
    setState(() {
      if (page == 5 && index == 5) _discover94 = 'people-tab94';
      page = index;
      search = false;
      query = '';
    });
  }

  Future<void> invite() async {
    try {
      await Clipboard.setData(const ClipboardData(text: _site75));
      if (mounted) notice(context, context.tr('اتنسخ رابط غريب.'));
    } catch (_) {
      if (mounted) notice(context, context.tr('تعذّر النسخ.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    hidden = ref.watch(_names91) == Names91.hidden;
    if (hidden) _circlePerson = null;
    final me = s.me;
    if (me == null || s.board == null) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final wide =
        MediaQuery.sizeOf(context).width >= 950 &&
        MediaQuery.textScalerOf(context).scale(16) < 21;
    final narrow =
        MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(16) > 21;
    if (_community72(ref)) {
      void pick(String? name) {
        setState(() {
          page = 0;
          search = false;
          query = '';
          mode = name == null ? _FeedMode.waiting : _FeedMode.all;
          topic = name;
        });
      }

      return _Shell67(
        home: this,
        page: page,
        go: go,
        search: search,
        hidden: hidden,
        topic: topic,
        toggleAliases: _toggleAliases,
        toggleSearch: () => setState(() {
          search = !search;
          query = '';
        }),
        query: (v) => setState(() => query = _search94(v)),
        child: KeyedSubtree(
          key: _origin94,
          child: switch (page) {
            2 => _activity(s),
            3 => const _LiveInbox(),
            4 => _account(s),
            1 =>
              s.safety67['shelf94'] == true
                  ? Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                          child: _Sections94(
                            {
                              'savedPosts94': context.tr('المنشورات'),
                              'savedReplies94': context.tr('الردود'),
                              'savedPeople94': context.tr('شخصيات'),
                              'savedPlaces94': context.tr('مواقف'),
                            },
                            _shelf94,
                            (tab) => setState(() => _shelf94 = tab),
                          ),
                        ),
                        Expanded(
                          child: switch (_shelf94) {
                            'savedPeople94' => _Favorites93(query: query),
                            'savedPlaces94' => _SavedPlaces94(query: query),
                            _ => _HistoryPane92(_shelf94, _timeline(s)),
                          },
                        ),
                      ],
                    )
                  : _HistoryPane92('saved', _timeline(s)),
            5 => _HistoryPane92(
              'discover',
              _Discover67(
                section: _discover94,
                select: (id) => setState(() => _discover94 = id),
                hidden: hidden,
                onTopic: pick,
                onWaiting: () => pick(null),
              ),
            ),
            _ => _timeline(s),
          },
        ),
      );
    }
    final labels = [
      context.tr('الرئيسية'),
      context.tr('المحفوظات'),
      context.tr('النشاط'),
      context.tr('الرسائل'),
      context.tr('شخصيتي'),
    ];
    final icons = [
      Icons.home_rounded,
      Icons.bookmark_rounded,
      Icons.notifications_rounded,
      Icons.chat_bubble_rounded,
      Icons.person_rounded,
    ];
    final outline = [
      Icons.home_outlined,
      Icons.bookmark_outline_rounded,
      Icons.notifications_none_rounded,
      Icons.chat_bubble_outline_rounded,
      Icons.person_outline_rounded,
    ];
    Widget icon(int index) => Badge(
      key: ValueKey('live-badge-$index'),
      isLabelVisible:
          (index == 2 && s.activity.any(s.unread)) ||
          (index == 3 && s.hasUnreadDirect),
      child: Icon(index == page ? icons[index] : outline[index]),
    );
    final body = switch (page) {
      2 => _activity(s),
      3 => const _LiveInbox(),
      4 => _account(s),
      _ => _timeline(s),
    };
    return PopScope(
      canPop: page == 0 && !search,
      onPopInvokedWithResult: (pop, _) {
        if (!pop) go(search ? page : 0);
      },
      child: Scaffold(
        key: const ValueKey('live-home'),
        appBar: AppBar(
          titleSpacing: 12,
          title: page == 0
              ? (narrow ? const GhareebMark() : const Wordmark())
              : Text(
                  labels[page],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
          actions: [
            if (page == 0 || page == 1)
              IconButton(
                tooltip: context.tr('بحث'),
                key: const ValueKey('live-search-button'),
                onPressed: () => setState(() {
                  search = !search;
                  query = '';
                }),
                icon: Icon(search ? Icons.close_rounded : Icons.search_rounded),
              ),
            if (ref.watch(_playground) == null)
              IconButton(
                tooltip: context.tr('نسخ رابط غريب'),
                onPressed: invite,
                icon: const Icon(Icons.ios_share_rounded),
              ),
            IconButton(
              tooltip: context.tr('تحديث'),
              key: const ValueKey('live-refresh'),
              onPressed: s.busy
                  ? null
                  : () => ref.read(liveProvider.notifier).refresh(),
              icon: const Icon(Icons.refresh_rounded),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 10),
              child: IconButton(
                tooltip: context.tr('فتح شخصيتي'),
                onPressed: () => go(4),
                icon: PersonaAvatar(index: me.avatar, size: 34),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (s.offline)
                Material(
                  color: c.errorContainer,
                  child: ListTile(
                    title: Text(_liveError(s.error)),
                    subtitle: Text(context.tr('إعادة المحاولة')),
                    onTap: () => ref.read(liveProvider.notifier).refresh(),
                  ),
                )
              else if (s.busy)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (wide)
                      SizedBox(
                        width: 230,
                        child: ListView(
                          padding: const EdgeInsets.all(14),
                          children: [
                            for (int i = 0; i < labels.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: ListTile(
                                  key: ValueKey('live-tab-$i'),
                                  selected: i == page,
                                  selectedTileColor: c.primaryContainer,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  leading: icon(i),
                                  title: Text(labels[i]),
                                  onTap: () => go(i),
                                ),
                              ),
                            const Divider(height: 28),
                            const LanguageButton(),
                          ],
                        ),
                      ),
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 730),
                        child: Column(
                          children: [
                            if (search)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: TextField(
                                  autofocus: true,
                                  key: const ValueKey('live-search'),
                                  onChanged: (value) => setState(
                                    () => query = value.trim().toLowerCase(),
                                  ),
                                  decoration: InputDecoration(
                                    prefixIcon: const Icon(Icons.search),
                                    hintText: context.tr(
                                      'ابحث في المواقف والردود',
                                    ),
                                  ),
                                ),
                              ),
                            Expanded(child: body),
                          ],
                        ),
                      ),
                    ),
                    if (wide && MediaQuery.sizeOf(context).width >= 1200)
                      SizedBox(
                        width: 270,
                        child: ListView(
                          padding: const EdgeInsets.symmetric(
                            vertical: 18,
                            horizontal: 12,
                          ),
                          children: [
                            _DailyQuestion(),
                            const SizedBox(height: 12),
                            _ImpactPanel(board: s.board!),
                            TextButton.icon(
                              onPressed: invite,
                              icon: const Icon(Icons.link),
                              label: Text(context.tr('نسخ رابط غريب')),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                height: narrow ? 66 : 76,
                selectedIndex: page,
                onDestinationSelected: go,
                labelBehavior: narrow
                    ? NavigationDestinationLabelBehavior.onlyShowSelected
                    : NavigationDestinationLabelBehavior.alwaysShow,
                destinations: [
                  for (int i = 0; i < labels.length; i++)
                    NavigationDestination(
                      key: ValueKey('live-tab-$i'),
                      icon: icon(i),
                      label: labels[i],
                    ),
                ],
              ),
      ),
    );
  }

  Widget _timeline(LiveState s) {
    final b = s.board!;
    final bookmarks = page == 1;
    final shelf = s.safety67['shelf94'] == true;
    final savedPage =
        (s.history92?[shelf ? _shelf94 : 'saved'] as Json?)?['items'] as Json?;
    final stored = savedPage?['ids'] as List?;
    final enhanced = _community72(ref);
    final recent = enhanced && !bookmarks && mode == _FeedMode.recent;
    final latestReplies = recent
        ? (_sentencesOnly
              ? _sentenceTurns(b, query: query)
              : _recentTurns(b, query, _splitsOnly))
        : const <_Recent>[];
    final followed = mode == _FeedMode.following;
    final circle = enhanced && !bookmarks && followed;
    final missed = enhanced && !bookmarks && mode == _FeedMode.missed;
    final resumed = missed
        ? _missedRounds70(s, query)
        : const <_MissedRound70>[];
    final person =
        !hidden &&
            s.following.contains(_circlePerson) &&
            b.members.containsKey(_circlePerson)
        ? _circlePerson
        : null;
    final circleRows = circle
        ? _circleIndex(b).feed(
            s.following,
            person: person,
            query: query,
            repliesOnly: _circleScope == 'replies',
            postsOnly: _circleScope == 'posts',
          )
        : const <Entry>[];
    final portraits = !bookmarks && mode == _FeedMode.portraits;
    final catchup = !bookmarks && mode == _FeedMode.catchup;
    final advice = enhanced && !bookmarks && mode == _FeedMode.advice;
    final waiting = !bookmarks && mode == _FeedMode.waiting;
    final outcomes = !bookmarks && mode == _FeedMode.outcomes;
    final bridges = !bookmarks && mode == _FeedMode.bridges;
    final dialogues = !bookmarks && mode == _FeedMode.dialogues;
    final moves = !bookmarks && mode == _FeedMode.moves;
    final effects = !bookmarks && mode == _FeedMode.effects;
    final notes = effects
        ? _effectIndex(b).all
              .where(
                (x) => _effectScope.accepts(x, b.me!.id) && x.matches(query),
              )
              .toList(growable: false)
        : const <_EffectStory>[];
    final practice = !bookmarks && mode == _FeedMode.practice;
    final experiences = practice
        ? _practiceStories(b)
              .where(
                (g) => _practiceScope.accepts(g, b.me!.id) && g.matches(query),
              )
              .toList(growable: false)
        : const <_PracticeStory>[];
    final proposals = moves
        ? _moveGroups(b)
              .where((g) => _moveScope.accepts(g, b.me!.id) && g.matches(query))
              .toList(growable: false)
        : const <_MoveGroup>[];
    final reflections = dialogues && _understandingScope != null;
    final checked = reflections
        ? _understandingIndex(b).all
              .where(
                (x) =>
                    _understandingScope!.accepts(x, b.me!.id) &&
                    x.matches(query),
              )
              .toList(growable: false)
        : const <_UnderstandingExchange>[];
    final talks = dialogues && !reflections
        ? (enhanced ? _visibleTurns71(b) : _dialogues(b))
              .where(
                (d) =>
                    _dialogueScope.matches(d, b.me!.id) &&
                    (query.isEmpty ||
                        [
                          d.source,
                          d.prompt,
                          d.response,
                        ].any((e) => _search94(e.body).contains(query))),
              )
              .toList(growable: false)
        : const <_Dialogue>[];
    final highlightTalks =
        enhanced &&
        !bookmarks &&
        mode == _FeedMode.all &&
        topic == null &&
        query.isEmpty &&
        !search;
    final grouped = highlightTalks || (enhanced && dialogues && !reflections)
        ? _groupTurns71(highlightTalks ? _visibleTurns71(b) : talks)
        : const <String, List<_Dialogue>>{};
    final talkGroups = enhanced && dialogues
        ? grouped.values.toList(growable: false)
        : const <List<_Dialogue>>[];
    final stories = bridges
        ? _bridges(b).where((link) => link.matches(query)).toList()
        : const <_Bridge>[];
    final latest = <String, _OutcomeStory>{};
    if (!recent &&
        !missed &&
        !circle &&
        !portraits &&
        !catchup &&
        !bookmarks &&
        !bridges &&
        !dialogues &&
        !moves &&
        !effects &&
        !practice) {
      for (final row in _outcomes(b)) {
        if (!outcomes || row.matches(query)) {
          latest.putIfAbsent(row.root.id, () => row);
        }
      }
    }
    final updates = outcomes
        ? latest.values.toList(growable: false)
        : const <_OutcomeStory>[];
    final mentions = catchup ? _toAnswer(b, query) : const <Encounter>[];
    final pairs = portraits ? _contrasts(b, query) : const <_Contrast>[];
    final filtered = mode != _FeedMode.all || topic != null;
    final conversations = <String, _Exchange>{};
    if (!bookmarks &&
        !missed &&
        !circle &&
        !recent &&
        !portraits &&
        !catchup &&
        !outcomes &&
        !bridges &&
        !dialogues &&
        !moves &&
        !effects &&
        !practice) {
      for (final e in b.threads) {
        final exchange = _exchangeFor(b, e);
        if (exchange != null) conversations[e.id] = exchange;
      }
    }
    final matches =
        missed ||
            circle ||
            recent ||
            portraits ||
            catchup ||
            outcomes ||
            bridges ||
            dialogues ||
            moves ||
            effects ||
            practice
        ? <Entry>[]
        : bookmarks
        ? (stored == null
              ? ([
                  for (final id in s.saved)
                    if (b.entries[id] case final item?) item,
                ]..sort((a, b) => b.created.compareTo(a.created)))
              : [
                  for (final id in stored)
                    if (s.saved.contains(id) && b.entries[id] != null)
                      b.entries[id]!,
                ])
        : b.threads
              .where(
                (e) =>
                    (topic == null || topic == e.topic) &&
                    (!followed || s.following.contains(e.authorId)) &&
                    (!waiting ||
                        !e.hasPeerReply &&
                            !(b.replies[e.id] ?? const <Entry>[]).any(
                              (reply) =>
                                  reply.authorId != e.authorId &&
                                  !reply.replyTargetUnavailable &&
                                  reply.replyTo == null,
                            )) &&
                    (mode != _FeedMode.watched || s.watched.contains(e.id)) &&
                    (mode != _FeedMode.exchanges ||
                        conversations.containsKey(e.id)),
              )
              .toList();
    if (!bookmarks &&
        (mode == _FeedMode.watched || mode == _FeedMode.exchanges)) {
      DateTime last(Entry e) => mode == _FeedMode.exchanges
          ? conversations[e.id]!.returned.created
          : (b.replies[e.id]?.lastOrNull?.created ?? e.created);
      matches.sort((a, b) => last(b).compareTo(last(a)));
    }
    final plan = highlightTalks
        ? rankHome74(
            matches,
            b,
            _circleIndex(b),
            (s.daily67['topics'] as List? ?? const [])
                .whereType<String>()
                .toSet(),
            turns: grouped.values.expand(
              (rows) => rows.map((row) => row.response),
            ),
          )
        : null;
    final ordered =
        plan?.entries ?? (advice ? _requests69(b, matches) : matches);
    if (enhanced && !bookmarks && mode == _FeedMode.newest) {
      ordered.sort((a, b) => b.created.compareTo(a.created));
    }
    final list = ordered
        .where(
          (e) =>
              !bookmarks ||
              !shelf ||
              (e.parent == null) == (_shelf94 == 'savedPosts94'),
        )
        .where(
          (e) =>
              query.isEmpty ||
              _search94(e.body).contains(query) ||
              _search94(_quoteSource(b, e)?.body ?? '').contains(query) ||
              (!bookmarks &&
                  (b.replies[e.id] ?? const <Entry>[]).any(
                    (reply) => _search94(reply.body).contains(query),
                  )),
        )
        .toList();
    final count = missed
        ? resumed.length
        : circle
        ? circleRows.length
        : recent
        ? latestReplies.length
        : effects
        ? notes.length
        : practice
        ? experiences.length
        : moves
        ? proposals.length
        : reflections
        ? checked.length
        : dialogues
        ? (enhanced ? talkGroups.length : talks.length)
        : bridges
        ? stories.length
        : outcomes
        ? updates.length
        : catchup
        ? mentions.length
        : portraits
        ? pairs.length
        : list.length;
    final w = MediaQuery.sizeOf(context).width;
    final daily = w < 1200 || MediaQuery.textScalerOf(context).scale(16) >= 21;
    final me = b.me!;
    final c = Theme.of(context).colorScheme;
    final title = circle
        ? context.tr('بتابعهم')
        : bookmarks
        ? context.tr('المحفوظات')
        : recent
        ? context.tr('آخر الردود')
        : effects
        ? context.tr('فرق معايا')
        : practice
        ? context.tr('جرّبتها')
        : moves
        ? context.tr('لو مكاني؟')
        : reflections
        ? Understanding.check.label
        : dialogues
        ? context.tr('ردّ إزاي؟')
        : bridges
        ? context.tr('نفس الموقف، كل واحد اتصرّف إزاي؟')
        : outcomes
        ? context.tr('إيه اللي حصل بعد النقاش؟')
        : catchup
        ? context.tr('ردود على كلامك لسه ما جاوبتش عليها')
        : waiting
        ? context.tr('مواقف لسه محدّش ردّ عليها')
        : portraits
        ? context.tr('نفس الشخص في موقفين')
        : context.tr('من مواقف الناس');
    Widget filterLabel(String name, bool active) =>
        active ? _SelectedScopeLabel(name) : Text(name);
    final sections = [
      if (enhanced) (_FeedMode.newest, context.tr('الأحدث')),
      if (enhanced) (_FeedMode.recent, context.tr('آخر الردود')),
      if (enhanced) (_FeedMode.missed, context.tr('اللي فاتك')),
      (_FeedMode.catchup, context.tr('ردود ليك')),
      (_FeedMode.effects, context.tr('فرق معايا')),
      (_FeedMode.practice, context.tr('جرّبتها')),
      (_FeedMode.moves, context.tr('لو مكاني؟')),
      (
        _FeedMode.dialogues,
        enhanced ? context.tr('حوارات') : context.tr('في الحوار'),
      ),
      (_FeedMode.outcomes, context.tr('وبعدين؟')),
      (_FeedMode.bridges, context.tr('مواقف شبه بعض')),
      (_FeedMode.portraits, context.tr('بين موقفين')),
      (_FeedMode.waiting, context.tr('مستني ردّ')),
      (_FeedMode.exchanges, context.tr('بعد التعقيب')),
      (_FeedMode.watched, context.tr('نقاشات بتابعها')),
    ];
    Future<void> chooseFeed() async {
      const sentences = '#sentences';
      final choice = await showPageSheet<(_FeedMode, String?)>(
        context: context,
        constraints: const BoxConstraints(maxWidth: 620),
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
            children: [
              Text(
                ctx.tr('اختار اللي حابب تشوفه'),
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              if (enhanced)
                StatefulBuilder(
                  builder: (ctx, update) => SwitchListTile(
                    key: const ValueKey('live-mask'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(ctx.tr('إظهار الألقاب')),
                    value: !hidden,
                    onChanged: (_) {
                      _toggleAliases();
                      update(() {});
                    },
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                ctx.tr('الأقسام'),
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final (scope, name) in [
                    (_FeedMode.all, ctx.tr('الكل')),
                    (_FeedMode.following, ctx.tr('بتابعهم')),
                    if (enhanced) (_FeedMode.advice, ctx.tr('محتاج رأيك')),
                    ...sections,
                  ])
                    ChoiceChip(
                      key: ValueKey('live-select-${scope.name}'),
                      selected:
                          mode == scope &&
                          topic == null &&
                          !(scope == _FeedMode.recent && _sentencesOnly),
                      label: Text(name),
                      onSelected: (_) =>
                          closePage<(_FeedMode, String?)>(ctx, (scope, null)),
                    ),
                  if (enhanced)
                    ChoiceChip(
                      key: const ValueKey('passage-home'),
                      selected: recent && _sentencesOnly,
                      avatar: const Icon(Icons.format_quote_rounded, size: 18),
                      label: Text(context.tr('على جملة')),
                      onSelected: (_) => closePage<(_FeedMode, String?)>(ctx, (
                        _FeedMode.recent,
                        sentences,
                      )),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                ctx.tr('المواضيع'),
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final option in topics.entries)
                    ChoiceChip(
                      selected: topic == option.key,
                      label: Text(option.value.label),
                      onSelected: (_) => closePage<(_FeedMode, String?)>(ctx, (
                        _FeedMode.all,
                        option.key,
                      )),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
      if (!mounted || choice == null || page != 0) return;
      setState(() {
        mode = choice.$1;
        if (mode == _FeedMode.following) _resetCircle();
        if (mode == _FeedMode.recent) {
          _sentencesOnly = choice.$2 == sentences;
          _splitsOnly = false;
        }
        topic = choice.$2 == sentences ? null : choice.$2;
      });
    }

    final showStories =
        enhanced &&
        !bookmarks &&
        !search &&
        (!filtered || mode == _FeedMode.newest);

    final home = enhanced && !bookmarks;
    final beforeFirst = showStories && !filtered;
    final cold = beforeFirst && list.isEmpty && _prompts70(s).isEmpty;
    final introduction =
        beforeFirst && !ref.watch(_introSkipped75) && _newHere75(s);
    final strange = beforeFirst && _meetOn88(ref);
    Widget invitation() =>
        _Invitation75(state: s, skip: ref.read(_introSkipped75.notifier).skip);
    final secondaryFeed =
        home && filtered && !circle && !advice && !missed && !dialogues;
    void show(_FeedMode scope) => setState(() {
      _resetCircle();
      if (scope == _FeedMode.dialogues) {
        _dialogueScope = _DialogueScope.all;
        _understandingScope = null;
      }
      mode = scope;
      topic = null;
    });
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A newcomer has a single feed to read. Tabs arrive with the first
        // follow or post.
        if (home &&
            !(beforeFirst &&
                s.following.isEmpty &&
                !b.entries.values.any((e) => e.authorId == me.id))) ...[
          _FeedTabs69(
            active: missed
                ? _FeedMode.following
                : topic == null
                ? mode
                : null,
            choose: show,
            more: chooseFeed,
          ),
          SizedBox(height: showStories ? 6 : 4),
        ] else if (home)
          const SizedBox(height: 8),
        if (home && enhanced && s.safety67['paused'] == true)
          const _PausedLine86(),
        if (home && enhanced && s.site83.isNotEmpty) _SiteNotice83(s.site83),
        if (!bookmarks &&
            !advice &&
            !missed &&
            !circle &&
            !recent &&
            !search &&
            !portraits &&
            !catchup &&
            !waiting &&
            !outcomes &&
            !bridges &&
            !dialogues &&
            !moves &&
            !effects &&
            !practice) ...[
          // Somebody waiting for a word comes before everything else.
          if (strange)
            const _HelloNote90()
          else if (introduction) ...[
            invitation(),
            const SizedBox(height: 8),
          ],
          // An empty strip only asks for something else to understand.
          if (showStories && _anyStories86(s)) ...[
            _StoryStrip(state: s, hidden: hidden),
            const SizedBox(height: 7),
          ],
          if (enhanced)
            _StartPost67(me: me, topic: topic)
          else
            Paper(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  PersonaAvatar(index: me.avatar, size: 44),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonal(
                      key: const ValueKey('live-create'),
                      onPressed: () => _composeLive(context, topic: topic),
                      child: Text(context.tr('احكي موقف عشته')),
                    ),
                  ),
                ],
              ),
            ),
          // People's own words fill this page. Questions have one door, in
          // Explore, and an empty page asks for the first words instead.
          if (strange || (beforeFirst && enhanced)) ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  key: const ValueKey('home-place92'),
                  onPressed: () => _openPlace69(context),
                  icon: const SizedBox(
                    width: 35,
                    height: 28,
                    child: CharacterScene.invite(),
                  ),
                  label: Text(context.tr('لو كنت مكاني')),
                ),
                TextButton.icon(
                  key: const ValueKey('home-saved92'),
                  onPressed: () => go(1),
                  icon: const Icon(Icons.bookmark_outline_rounded, size: 19),
                  label: Text(context.tr('المحفوظات')),
                ),
              ],
            ),
            if (strange)
              const _Stranger88(line: true)
            else
              const _DrawnDoor94(),
          ],
          if (beforeFirst && (cold || !strange)) ...[
            const SizedBox(height: 10),
            if (cold)
              const _FirstPost91()
            // The introduction already opens the same questions.
            else if (!introduction)
              _PlaceFeature70(s),
          ],
          if (daily && !enhanced) ...[
            const SizedBox(height: 12),
            _DailyQuestion(),
          ],
          if (!beforeFirst) const SizedBox(height: 10),
        ],
        if (advice)
          Padding(
            padding: const EdgeInsets.only(top: 5, bottom: 6),
            child: Text(
              context.tr('ناس طلبت رأيك. اللي لسه محدّش ردّ عليه بيظهر الأول.'),
              style: TextStyle(color: c.onSurfaceVariant, fontSize: 15),
            ),
          )
        else if (secondaryFeed)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              InputChip(
                key: ValueKey('live-scope-${mode.name}'),
                label: Text(
                  topic == null
                      ? sections.firstWhere((pair) => pair.$1 == mode).$2
                      : topics[topic]!.label,
                ),
                onDeleted: () => show(_FeedMode.all),
              ),
              if (topic != null) _JoinTopic67(topic: topic!),
            ],
          )
        else if (!home)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              if (!bookmarks || !shelf)
                Text(title, style: Theme.of(context).textTheme.titleMedium),
              TextButton.icon(
                key: const ValueKey('live-mask'),
                onPressed: _toggleAliases,
                icon: Icon(
                  hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 19,
                ),
                label: Text(
                  hidden
                      ? context.tr('إظهار الألقاب')
                      : context.tr('إخفاء الألقاب'),
                ),
              ),
            ],
          ),
        if (!bookmarks && !enhanced)
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        key: const ValueKey('live-all'),
                        label: filterLabel(context.tr('الكل'), !filtered),
                        selected: !filtered,
                        onSelected: (_) => setState(() {
                          mode = _FeedMode.all;
                          topic = null;
                        }),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        key: const ValueKey('live-following'),
                        label: filterLabel(context.tr('بتابعهم'), followed),
                        selected: followed,
                        onSelected: (v) => setState(() {
                          _resetCircle();
                          mode = v ? _FeedMode.following : _FeedMode.all;
                          topic = null;
                        }),
                      ),
                      for (final (scope, title) in sections) ...[
                        const SizedBox(width: 8),
                        ChoiceChip(
                          key: ValueKey('live-feed-${scope.name}'),
                          label: filterLabel(title, mode == scope),
                          selected: mode == scope,
                          onSelected: (on) => setState(() {
                            topic = null;
                            mode = on ? scope : _FeedMode.all;
                          }),
                        ),
                      ],
                      for (final option in topics.entries) ...[
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: filterLabel(
                            option.value.label,
                            topic == option.key,
                          ),
                          selected: topic == option.key,
                          onSelected: (v) => setState(() {
                            topic = v ? option.key : null;
                            mode = _FeedMode.all;
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('live-feed-options'),
                tooltip: context.tr('اختار اللي حابب تشوفه'),
                onPressed: chooseFeed,
                icon: const Icon(Icons.tune_rounded),
              ),
            ],
          ),
        if (circle || missed)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              FilterChip(
                key: const ValueKey('missed70'),
                avatar: const Icon(Icons.history_rounded, size: 18),
                label: Text(context.tr('اللي فاتك')),
                selected: missed,
                showCheckmark: false,
                onSelected: (v) =>
                    show(v ? _FeedMode.missed : _FeedMode.following),
              ),
              if (missed)
                Text(
                  context.tr('آخر ردّ في كل نقاش بدأه حد بتتابعه.'),
                  style: TextStyle(color: c.onSurfaceVariant, fontSize: 14),
                ),
            ],
          ),
        if (circle)
          _CircleFilters(
            state: s,
            hidden: hidden,
            person: person,
            scope: _circleScope,
            onChanged: (value, scope) {
              if (!mounted || page != 0 || mode != _FeedMode.following) return;
              setState(() {
                _circlePerson = hidden ? null : value;
                _circleScope = scope;
              });
            },
          ),
        if (recent) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChip(
                key: const ValueKey('ground-filter'),
                label: Text(Ground.split.label),
                selected: _splitsOnly,
                onSelected: (v) => setState(() {
                  _splitsOnly = v;
                  _sentencesOnly = false;
                }),
              ),
              FilterChip(
                key: const ValueKey('passage-filter'),
                label: Text(context.tr('على جملة')),
                selected: _sentencesOnly,
                onSelected: (v) => setState(() {
                  _sentencesOnly = v;
                  _splitsOnly = false;
                }),
              ),
              Text(
                _sentencesOnly
                    ? context.tr('كل ردّ مع الجملة اللي صاحبه اختارها.')
                    : _splitsOnly
                    ? context.tr(
                        'جرّبها من «طرق تانية للردّ» في قايمة أي موقف أو ردّ.',
                      )
                    : context.tr(
                        'أحدث ردّ في كل نقاش، مع الكلام اللي بيردّ عليه.',
                      ),
                style: TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: c.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
        if (effects)
          _EffectHeader(_effectScope, (v) => setState(() => _effectScope = v)),
        if (practice)
          _PracticeHeader(
            scope: _practiceScope,
            onChoose: (v) => setState(() => _practiceScope = v),
            onPick: s.busy
                ? null
                : () => _pickPractice(context, ref, hidden, () {
                    if (mounted && page == 0) {
                      setState(() {
                        mode = _FeedMode.moves;
                        topic = null;
                        _moveScope = _MoveScope.all;
                        query = '';
                        search = false;
                      });
                    }
                  }),
          ),
        if (moves) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(
                width: 66,
                height: 46,
                child: CharacterScene.listen(),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonal(
                  key: const ValueKey('live-create-invite'),
                  onPressed: s.busy
                      ? null
                      : () => _composeLive(context, invite: true),
                  child: Text(context.tr('اسأل الناس عن موقفك')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final scope in _MoveScope.values)
                ChoiceChip(
                  key: ValueKey('live-moves-${scope.name}'),
                  label: Text(scope.label(context)),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 7,
                  ),
                  showCheckmark: false,
                  selected: _moveScope == scope,
                  onSelected: (_) => setState(() => _moveScope = scope),
                ),
            ],
          ),
        ],
        if (dialogues) ...[
          if (!enhanced) const SizedBox(height: 8),
          if (reflections)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('live-understanding-back'),
                icon: const Icon(Icons.forum_outlined, size: 18),
                label: Text(context.tr('باقي الحوارات')),
                onPressed: () => setState(() => _understandingScope = null),
              ),
            ),
          if (!enhanced || reflections)
            Text(
              reflections
                  ? context.tr(
                      'كل واحد بيحكي فهمه، وصاحب الكلام هو اللي يأكّد أو يوضّح.',
                    )
                  : context.tr(
                      'اقرأ كلام الشخص، واللي اتقال له، وأول ردّ مباشر منه.',
                    ),
              style: TextStyle(
                color: c.onSurfaceVariant,
                fontSize: 15,
                height: 1.6,
              ),
            ),
          if (!enhanced || reflections) const SizedBox(height: 6),
          if (!reflections)
            _TalkFilters71(
              enhanced: enhanced,
              children: [
                for (final style in _DialogueScope.values)
                  ChoiceChip(
                    key: ValueKey('live-dialogues-${style.name}'),
                    label: Text(style.label(context)),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 5),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 7,
                    ),
                    showCheckmark: false,
                    selected: _dialogueScope == style,
                    onSelected: (_) => setState(() {
                      _understandingScope = null;
                      _dialogueScope = style;
                    }),
                  ),
                ChoiceChip(
                  key: const ValueKey('live-dialogues-understanding'),
                  label: Text(Understanding.check.label),
                  showCheckmark: false,
                  selected: false,
                  onSelected: (_) => setState(
                    () => _understandingScope = _UnderstandingScope.all,
                  ),
                ),
              ],
            ),
          if (reflections) ...[
            Wrap(
              spacing: 5,
              runSpacing: 2,
              children: [
                for (final v in _UnderstandingScope.values)
                  ChoiceChip(
                    key: ValueKey('live-understanding-${v.name}'),
                    label: Text(v.label(context)),
                    selected: v == _understandingScope,
                    showCheckmark: false,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 6,
                    ),
                    onSelected: (_) => setState(() => _understandingScope = v),
                  ),
              ],
            ),
          ],
        ],
        if (outcomes && !search && b.threads.any((e) => e.authorId == me.id))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.tonalIcon(
              key: const ValueKey('live-outcome-pick'),
              icon: const Icon(Icons.post_add_rounded),
              label: Text(context.tr('احكي اللي حصل بعد كده')),
              onPressed: () => _pickMyStory(context, ref),
            ),
          ),
        SizedBox(height: enhanced && dialogues ? 6 : 10),
      ],
    );
    // A short feed ends with something to do instead of an empty screen.
    final sparse =
        beforeFirst && enhanced && count > 0 && b.threads.length < _few82;
    return RefreshIndicator(
      onRefresh: ref.read(liveProvider.notifier).refresh,
      child: ListView.builder(
        controller: home ? _feed94 : null,
        key: PageStorageKey((
          'live-feed',
          page,
          bookmarks ? (_shelf94, savedPage?['after']) : null,
          mode,
          topic,
          query,
          recent ? (_splitsOnly, _sentencesOnly) : null,
          circle ? (person, _circleScope) : null,
          dialogues ? _understandingScope ?? _dialogueScope : null,
          moves ? _moveScope : null,
          effects ? _effectScope : null,
          practice ? _practiceScope : null,
        )),
        physics: const AlwaysScrollableScrollPhysics(),
        // Leave room to scroll the last action clear of a confirmation.
        padding: EdgeInsets.fromLTRB(
          w < 420 ? 12 : 18,
          home ? 0 : 14,
          w < 420 ? 12 : 18,
          32 + MediaQuery.textScalerOf(context).scale(34),
        ),
        itemCount: count == 0
            ? 2
            : count +
                  (sparse || (bookmarks && stored != null && count > 5)
                      ? 2
                      : 1),
        itemBuilder: (context, i) {
          if (bookmarks && stored != null && count > 5 && i > count) {
            return const _Pager92('items', footer: true);
          }
          if (i == 0) {
            return bookmarks && stored != null
                ? Column(children: [heading, const _Pager92('items')])
                : heading;
          }
          if (cold || count > 0 && i > count) {
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: const _Invite91(),
            );
          }
          if (count == 0) {
            final empty = Paper(
              child: Column(
                children: [
                  const SizedBox(height: 78, child: CharacterScene.listen()),
                  const SizedBox(height: 10),
                  Text(
                    query.isNotEmpty || (!bookmarks && topic != null)
                        ? context.tr('مفيش نتائج')
                        : missed
                        ? (s.following.isEmpty
                              ? context.tr(
                                  'تابع شخص من مواقفه عشان تلاقي مشاركاته هنا.',
                                )
                              : context.tr(
                                  'مفيش ردود جديدة على مواقف اللي بتتابعهم.',
                                ))
                        : bookmarks
                        ? context.tr('احفظ موقف أو ردّ عشان ترجع له هنا.')
                        : recent
                        ? (_sentencesOnly
                              ? context.tr('لسه مفيش ردود على جمل هنا.')
                              : _splitsOnly
                              ? context.tr('لسّه مفيش حد شارك ردّ من ناحيتين.')
                              : context.tr('مفيش ردود متاحة دلوقتي.'))
                        : effects
                        ? (_effectScope == _EffectScope.all
                              ? context.tr(
                                  'من «طرق تانية للردّ» اختار «فرق معايا» عشان تحكي إيه اللي فرّق معاك.',
                                )
                              : context.tr('مفيش نتائج'))
                        : practice
                        ? (_practiceScope == _PracticeScope.all
                              ? context.tr(
                                  'لسّه مفيش تجارب هنا. لما تجرّب خطوة من «لو مكاني؟» احكي عملت إيه وإيه اللي حصل بعدها.',
                                )
                              : context.tr('لسّه مفيش تجارب مطابقة.'))
                        : moves
                        ? (_moveScope == _MoveScope.all
                              ? context.tr(
                                  'هنا هتلاقي اختيارات الناس وأسبابها على نفس المنشور أو الردّ.',
                                )
                              : context.tr('لسّه مفيش اختيارات مطابقة.'))
                        : reflections
                        ? (_understandingScope == _UnderstandingScope.all
                              ? context.tr(
                                  'من قائمة أي منشور أو ردّ اختار «فهمتك صح؟» واكتب اللي فهمته بطريقتك.',
                                )
                              : context.tr('لسّه مفيش أسئلة مطابقة.'))
                        : dialogues
                        ? context.tr(
                            'جرّب «اسأل عن تفصيلة» أو «اختلف باحترام» على منشور أو ردّ. لما صاحبه يردّ عليك، هتشوف الحوار هنا.',
                          )
                        : bridges
                        ? context.tr(
                            'لما تلاقي منشور أو ردّ بيفكّرك بحاجة عشتها، اختار «احكي موقف شبهه» عشان تحكي تجربتك هنا.',
                          )
                        : outcomes
                        ? context.tr(
                            'هنا هتلاقي أصحاب المواقف بيحكوا إيه اللي اتغيّر بعد ما سمعوا ردود الناس.',
                          )
                        : catchup
                        ? context.tr(
                            'لما حد يردّ عليك، هتلاقي ردّه هنا لحد ما تجاوبه.',
                          )
                        : advice
                        ? context.tr(
                            'مفيش أسئلة جديدة ليك دلوقتي. جرّب «لو كنت مكاني».',
                          )
                        : waiting
                        ? context.tr('كل المواقف الظاهرة وصلها ردّ.')
                        : portraits
                        ? context.tr(
                            'هنا هتشوف ردود نفس الشخص في نقاشين مختلفين.',
                          )
                        : mode == _FeedMode.watched
                        ? context.tr(
                            'افتح أي نقاش واختار «تابع النقاش» عشان تلاقيه هنا.',
                          )
                        : mode == _FeedMode.exchanges
                        ? context.tr(
                            'هنا هتشوف الشخص ردّ إزاي بعد ما صاحب الموقف عقّب على كلامه.',
                          )
                        : circle && s.following.isNotEmpty
                        ? switch (_circleScope) {
                            'replies' => context.tr(
                              'مفيش ردود من الناس اللي بتتابعهم هنا.',
                            ),
                            'posts' => context.tr(
                              'مفيش منشورات من الناس اللي بتتابعهم هنا.',
                            ),
                            _ => context.tr('مفيش مشاركات متاحة دلوقتي.'),
                          }
                        : followed
                        ? context.tr(
                            'تابع شخص من مواقفه عشان تلاقي مشاركاته هنا.',
                          )
                        : context.tr(
                            'لسّه مفيش مشاركات. احكي أول موقف وادعُ حد يردّ عليك.',
                          ),
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.65,
                      color: c.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  if (advice && query.isEmpty)
                    FilledButton(
                      onPressed: () => _openPlace69(context),
                      child: Text(context.tr('لو كنت مكاني')),
                    ),
                  if (!bookmarks && query.isEmpty)
                    TextButton(
                      onPressed: filtered
                          ? () => setState(() {
                              topic = null;
                              mode = _FeedMode.all;
                            })
                          : () => _shareMember(context, me.id),
                      child: Text(
                        filtered
                            ? context.tr('الكل')
                            : context.tr('شارك رابط شخصيتي'),
                      ),
                    ),
                ],
              ),
            );
            // Nobody else is here yet, so a filter can't help. A friend can.
            if (!enhanced ||
                bookmarks ||
                query.isNotEmpty ||
                b.threads.any((e) => e.authorId != me.id)) {
              return empty;
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [empty, const SizedBox(height: 10), const _Invite91()],
            );
          }
          if (missed) {
            final exchange = resumed[i - 1];
            return _MissedCard70(
              key: ValueKey('missed70-row-${exchange.root.id}'),
              board: b,
              turn: exchange,
              hidden: hidden,
            );
          }
          if (circle) {
            final entry = circleRows[i - 1];
            return KeyedSubtree(
              key: ValueKey('circle-line-${entry.id}'),
              child: _CirclePost(entry: entry, board: b, hidden: hidden),
            );
          }
          if (recent) {
            final item = latestReplies[i - 1];
            final ground = item.ground;
            if (ground != null) {
              return _GroundCard(
                key: ValueKey('ground-card-${ground.split.id}'),
                turn: ground,
                hidden: hidden,
              );
            }
            return _RecentCard(
              key: ValueKey('recent-card-${item.reply.id}'),
              source: item.source,
              reply: item.reply,
              hidden: hidden,
            );
          }
          if (effects) {
            final x = notes[i - 1];
            return _EffectCard(
              key: ValueKey('live-effect-card-${x.reply.id}'),
              item: x,
              hidden: hidden,
            );
          }
          if (practice) {
            final item = experiences[i - 1];
            return _PracticeCard(
              key: ValueKey('live-practice-card-${item.story.id}'),
              item: item,
              hidden: hidden,
            );
          }
          if (moves) {
            final g = proposals[i - 1];
            return _MoveCard(
              key: ValueKey('live-move-card-${g.target.id}'),
              group: g,
              hidden: hidden,
              query: query,
            );
          }
          if (reflections) {
            final x = checked[i - 1];
            return _UnderstandingCard(
              key: ValueKey('live-understanding-card-${x.check.id}'),
              item: x,
              hidden: hidden,
            );
          }
          if (enhanced && dialogues) {
            final group = talkGroups[i - 1];
            return _PickTalk71(
              key: ValueKey('talks71-row-${group.first.root.id}'),
              rows: group,
              builder: (row, picker) =>
                  _TalkCard71(row: row, picker: picker, hidden: hidden),
            );
          }
          if (dialogues) {
            final d = talks[i - 1];
            return _DialogueCard(
              key: ValueKey('live-dialogue-card-${d.response.id}'),
              dialogue: d,
              hidden: hidden,
            );
          }
          if (bridges) {
            final row = stories[i - 1];
            return _BridgeCard(
              key: ValueKey('live-bridge-card-${row.story.id}'),
              bridge: row,
              hidden: hidden,
            );
          }
          if (outcomes) {
            final row = updates[i - 1];
            return _OutcomeCard(
              key: ValueKey('live-outcome-card-${row.update.id}'),
              story: row,
              hidden: hidden,
            );
          }
          if (catchup) {
            final row = mentions[i - 1];
            final author = row.response.authorId;
            return Padding(
              key: ValueKey('live-catchup-${row.response.id}'),
              padding: const EdgeInsets.only(bottom: 12),
              child: Paper(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _MemberBar(
                      memberId: author,
                      hidden: hidden,
                      fromEntry: row.response,
                    ),
                    _PublicDialogue(
                      turn: row,
                      person: author,
                      hidden: hidden,
                      shared: true,
                    ),
                  ],
                ),
              ),
            );
          }
          if (portraits) {
            final pair = pairs[i - 1];
            return _ContrastCard(
              key: ValueKey('live-contrast-${pair.first.response.authorId}'),
              pair: pair,
              hidden: hidden,
            );
          }
          final item = list[i - 1];
          Widget buildCard(_Dialogue? focus, Widget? picker) => _FeedEntry(
            key: ValueKey('live-card-${item.id}'),
            hint: plan?.hints[item.id],
            newest: () => show(_FeedMode.newest),
            focus: focus,
            picker: picker,
            latest: query.isEmpty && mode != _FeedMode.exchanges
                ? latest[item.id]?.update
                : null,
            exchange: query.isEmpty ? conversations[item.id] : null,
            item: item,
            board: b,
            hidden: hidden,
            enhanced: enhanced,
            query: query,
          );
          final group = grouped[item.id];
          final card = group == null
              ? buildCard(null, null)
              : _PickTalk71(
                  key: ValueKey('feed71-row-${item.id}'),
                  rows: group,
                  builder: buildCard,
                );
          return card;
        },
      ),
    );
  }

  Widget _activity(LiveState s) {
    final enhanced = _community72(ref);
    final board = s.board!;
    final masked = enhanced && hidden;
    final updates = {
      for (final story in _outcomes(board)) story.update.id: story,
    };
    final understanding = _understandingIndex(board);
    final allEvents = s.activity
        .where(
          (a) =>
              (enhanced ||
                  (a['kind'] != 'opinion' &&
                      a['kind'] != 'branch71' &&
                      !_isPlaceEvent70(a))) &&
              board.members.containsKey(a['actor']) &&
              _ownQuote(board, a) &&
              _validUnderstandingEvent(board, a, s.watched) &&
              (a['kind'] != 'update' ||
                  (updates[a['post']]?.update.authorId == a['actor'] &&
                      (updates[a['post']]?.source?.authorId == s.me?.id ||
                          s.watched.contains(updates[a['post']]?.root.id)))) &&
              (a['post'] == null || board.entries.containsKey(a['post'])),
        )
        .toList();
    bool fits(_ActivityScope scope, Json a) => switch (scope) {
      _ActivityScope.all => true,
      _ActivityScope.place => enhanced && _isPlaceEvent70(a),
      _ActivityScope.opinion => enhanced && a['kind'] == 'opinion',
      _ActivityScope.heard =>
        (a['kind'] == 'reply' || a['kind'] == 'watch') &&
            board.entries[a['post']]?.heard != null &&
            _heardIndex(board).byTurn.containsKey(a['post']),
      _ActivityScope.care =>
        (a['kind'] == 'reply' || a['kind'] == 'watch') &&
            _careIndex(board).contains(a['post'] as String?),
      _ActivityScope.reply =>
        a['kind'] == 'reply' ||
            a['kind'] == 'watch' ||
            a['kind'] == 'branch71' ||
            (enhanced && _isPlaceEvent70(a) && a['kind'] != 'placeReturn'),
      _ActivityScope.effects =>
        (a['kind'] == 'reply' || a['kind'] == 'watch') &&
            _effectIndex(board).byReply.containsKey(a['post']),
      _ActivityScope.understanding =>
        (a['kind'] == 'reply' || a['kind'] == 'watch') &&
            understanding.contains(a['post'] as String?),
      _ActivityScope.moves =>
        (a['kind'] == 'reply' || a['kind'] == 'watch') &&
            board.entries[a['post']]?.move != null,
      _ActivityScope.practice =>
        a['kind'] == 'quote' && board.entries[a['post']]?.practice != null,
      _ActivityScope.update =>
        a['kind'] == 'update' || (enhanced && a['kind'] == 'placeReturn'),
      _ActivityScope.quote =>
        a['kind'] == 'quote' && board.entries[a['post']]?.practice == null,
      _ActivityScope.impact => a['kind'] == 'impact' || a['kind'] == 'thanks',
      _ActivityScope.follow => a['kind'] == 'follow',
    };
    final events = allEvents
        .where((a) => fits(_activityScope, a))
        .toList(growable: false);
    final c = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: ref.read(liveProvider.notifier).refresh,
      child: ListView.builder(
        key: PageStorageKey(('live-activity', _activityScope)),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        itemCount: events.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (enhanced &&
                    s.watch71.isNotEmpty &&
                    (_activityScope == _ActivityScope.all ||
                        _activityScope == _ActivityScope.reply))
                  _WatchLink71(s.me!.id),
                if (enhanced && _activityScope == _ActivityScope.all) ...[
                  if ((s.ties67['pending'] as int? ?? 0) > 0)
                    ListTile(
                      key: const ValueKey('activity-friends67'),
                      leading: const Icon(Icons.people_alt_outlined),
                      title: Text(context.tr('أصحابي ومجموعاتي')),
                      trailing: const Icon(Icons.arrow_forward_rounded),
                      onTap: () => _openTies67(
                        context,
                        rooms: (s.ties67['rooms'] as List? ?? const [])
                            .whereType<Json>()
                            .any((r) => r['invited'] == true),
                      ),
                    ),
                  if (s.later.isNotEmpty)
                    ListTile(
                      key: const ValueKey('activity-later67'),
                      leading: const SizedBox(
                        width: 44,
                        child: CharacterScene.listen(),
                      ),
                      title: Text(context.tr('أسأل بعدين')),
                      subtitle: Text(_CareScope.later.description(context)),
                      onTap: () =>
                          _careHub(context, hidden, scope: _CareScope.later),
                    ),
                ],
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (scope, label) in [
                          (_ActivityScope.all, context.tr('الكل')),
                          (_ActivityScope.reply, context.tr('الردود')),
                          if (enhanced)
                            (_ActivityScope.place, context.tr('لو كنت مكاني')),
                          if (enhanced)
                            (_ActivityScope.heard, context.tr('من ردّ لردّ')),
                          if (enhanced)
                            (_ActivityScope.opinion, context.tr('دعوات ليّ')),
                          if (enhanced)
                            (_ActivityScope.care, CheckIn.ask.label),
                          (_ActivityScope.effects, context.tr('فرق معايا')),
                          (
                            _ActivityScope.understanding,
                            Understanding.check.label,
                          ),
                          (_ActivityScope.moves, context.tr('أول خطوة')),
                          (
                            _ActivityScope.practice,
                            context.tr('تجارب على خطوتك'),
                          ),
                          (_ActivityScope.update, context.tr('تحديثات')),
                          (_ActivityScope.quote, context.tr('مواقف مرتبطة')),
                          (_ActivityScope.impact, context.tr('التقدير')),
                          (_ActivityScope.follow, context.tr('المتابعات')),
                        ])
                          // A kind of update appears once there is one to read.
                          if (!enhanced ||
                              scope == _activityScope ||
                              scope == _ActivityScope.all ||
                              allEvents.any((a) => fits(scope, a)))
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
                              child: ChoiceChip(
                                key: ValueKey('live-activity-${scope.name}'),
                                label: scope == _activityScope
                                    ? _SelectedScopeLabel(label)
                                    : Text(label),
                                selected: scope == _activityScope,
                                onSelected: (v) => setState(
                                  () => _activityScope = v
                                      ? scope
                                      : _ActivityScope.all,
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
                if (enhanced &&
                    _activityScope == _ActivityScope.reply &&
                    (MediaQuery.sizeOf(context).width < 1200 ||
                        MediaQuery.textScalerOf(context).scale(16) > 20))
                  _Continue68(hidden: hidden),
                if (_activityScope == _ActivityScope.impact &&
                    board.impactSummary.isNotEmpty &&
                    (MediaQuery.sizeOf(context).width < 1200 ||
                        MediaQuery.textScalerOf(context).scale(16) >= 21))
                  _ImpactPanel(board: board),
                if (events.isEmpty && _activityScope != _ActivityScope.all)
                  Paper(
                    child: Text(
                      context.tr('مفيش نشاط من النوع ده لحد دلوقتي.'),
                    ),
                  )
                else if (events.isEmpty)
                  Paper(
                    child: Text(
                      context.tr(
                        'هنا هتلاقي الردود والمتابعات وأثر كلامك على الناس.',
                      ),
                    ),
                  ),
                if (allEvents.any(s.unread))
                  TextButton(
                    key: const ValueKey('live-read'),
                    onPressed: () => _act(context, ref, 'seen', {}),
                    child: Text(context.tr('تحديد الكل كمقروء')),
                  ),
              ],
            );
          }
          final a = events[i - 1];
          if (enhanced && _isPlaceEvent70(a)) {
            return _PlaceAlert70(event: a, state: s, masked: masked);
          }
          final member = board.members[a['actor']]!;
          final post = board.entries[a['post']];
          final quote = a['kind'] == 'quote' && post != null
              ? _quoteSource(board, post)
              : null;
          final effect = ImpactKind.values
              .where((type) => type.name == a['effect'])
              .firstOrNull;
          final reply =
              a['kind'] == 'update' ||
              a['kind'] == 'reply' ||
              a['kind'] == 'watch' ||
              a['kind'] == 'branch71';
          final addressed = board.entries[post?.replyTo];
          final what = switch (a['kind']) {
            'branch71' => context.tr('تكملة لردّ بتتابعه'),
            'follow' => context.tr('بدأ يتابعك'),
            'opinion' when enhanced => context.tr('طلب رأيك في نقاش'),
            'thanks' => context.tr('شكرك على تفاعلك'),
            'impact' =>
              effect == null
                  ? context.tr('اتأثّر بكلامك')
                  : '«${effect.label}»',
            'reply' when enhanced && post?.heard == Heard.note => context.tr(
              'حكى لك كلامك وصله إزاي',
            ),
            'reply' when enhanced && post?.heard == Heard.again => context.tr(
              'رجع يصيغ ردّه عليك',
            ),
            'reply' when post?.ground == Ground.split => context.tr(
              'وضح نقط الاتفاق والاختلاف معاك',
            ),
            'reply' when post?.ground == Ground.follow => context.tr(
              'رجع يردّ على رأيك',
            ),
            'reply' when post?.checkIn == CheckIn.ask => context.tr(
              'رجع يطمن عليك',
            ),
            'reply' when post?.checkIn == CheckIn.update => context.tr(
              'طمنك على اللي حصل',
            ),
            'reply' when post?.publicEffect != null => context.tr(
              'قال إزاي كلامك فرّق معاه',
            ),
            'reply' when post?.understanding == Understanding.check =>
              context.tr('سأل لو فهم كلامك صح'),
            'reply' when post?.understanding == Understanding.confirm =>
              context.tr('أكّد إنك فهمت قصده'),
            'reply' when post?.understanding == Understanding.clarify =>
              context.tr('رجع يوضّح قصده'),
            'reply' when post?.move != null =>
              post?.replyTo == null
                  ? context.tr('شارك بخطوته على موقفك')
                  : context.tr('شارك بخطوته على ردّك'),
            'reply'
                when addressed?.authorId == s.me?.id &&
                    addressed?.replyStyle == ReplyStyle.ask =>
              context.tr('ردّ على سؤالك'),
            'reply' when post?.replyStyle == ReplyStyle.ask => context.tr(
              'سألك عن تفصيلة',
            ),
            'reply' =>
              post?.replyTo == null
                  ? context.tr('ردّ على موقفك')
                  : context.tr('ردّ على تعليقك'),
            'update' =>
              updates[post?.id]?.source?.authorId == s.me?.id
                  ? context.tr('ربط تحديثه بردّك')
                  : context.tr('رجع يحكي اللي حصل'),
            'quote' when post?.practice != null => context.tr(
              'جرّب خطوة اقترحتها',
            ),
            'quote' =>
              quote?.parent == null
                  ? context.tr('حكى موقف شبه موقفك')
                  : context.tr('ردّك فكّره بموقف'),
            'watch' => context.tr('ردّ في نقاش بتتابعه'),
            _ => context.tr('ردّ عليك'),
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Paper(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    key: ValueKey('live-event-${a['id']}'),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    leading: IconButton(
                      tooltip: context.tr('شوف مواقف لنفس الشخص'),
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        unawaited(
                          ref.read(liveProvider.notifier).readAlert94(a),
                        );
                        _profile(
                          context,
                          member.id,
                          revealed: !masked,
                          fromEntry:
                              (reply || quote != null) &&
                                  post?.authorId == member.id
                              ? post
                              : null,
                        );
                      },
                      icon: Badge(
                        isLabelVisible: s.unread(a),
                        child: a['kind'] == 'thanks'
                            ? const ExpressionFace(Expression.thanks, size: 43)
                            : a['kind'] == 'impact' && effect != null
                            ? _ImpactPose(effect, size: 43)
                            : masked
                            ? const SizedBox(
                                width: 45,
                                height: 40,
                                child: CharacterScene.listen(),
                              )
                            : PersonaAvatar(index: member.avatar, size: 40),
                      ),
                    ),
                    title: Text(
                      masked ? what : '${member.name} · $what',
                      style: TextStyle(
                        fontWeight: s.unread(a)
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: effect == null ? c.onSurface : c.primary,
                        fontSize: 16,
                        height: 1.65,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (a['kind'] == 'branch71')
                          Text(
                            '«${board.entries[a['branch']]!.body}»',
                            key: ValueKey('watch71-anchor-${a['id']}'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.primary,
                              fontSize: 14,
                              height: 1.65,
                            ),
                          ),
                        if (a['kind'] == 'thanks' && effect != null)
                          Text(
                            '«${effect.label}»',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: c.primary,
                            ),
                          ),
                        if (post != null) ...[
                          if (post.passage != null)
                            _PassageQuote(post, hidden: masked, compact: true)
                          else if (quote != null) ...[
                            Text(
                              quote.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textDirection: contentDirection(quote.body, null),
                              style: TextStyle(
                                color: c.onSurfaceVariant,
                                fontSize: 14,
                                height: 1.6,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              post.practice != null
                                  ? context.tr('من اقتراحك لتجربته')
                                  : context.tr('موقف اتحكى من وحي كلامك'),
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.65,
                                fontWeight: FontWeight.w700,
                                color: c.primary,
                              ),
                            ),
                          ],
                          if (reply && updates[post.id] != null)
                            _OutcomeLabel(post.outcome!),
                          if (reply && post.move != null)
                            _MoveLabel(post.move!),
                          if (reply && post.replyStyle != null)
                            _StyleLine(post.replyStyle!),
                          if (post.practice case final report?)
                            _PracticeBody(report, compact: true)
                          else
                            Text(
                              post.body,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              textDirection: contentDirection(post.body, null),
                              style: TextStyle(
                                fontSize: 16,
                                height: 1.65,
                                color: c.onSurface,
                              ),
                            ),
                        ],
                        Text(
                          _age(
                            context,
                            DateTime.parse(a['created_at'] as String),
                          ),
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.65,
                            color: c.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    onTap: () {
                      unawaited(ref.read(liveProvider.notifier).readAlert94(a));
                      if (enhanced && a['kind'] == 'branch71') {
                        _openWatched71(
                          context,
                          ref,
                          s,
                          a['branch'] as String,
                          target: post!.id,
                          hidden: masked,
                        );
                      } else if (post == null) {
                        _profile(context, member.id, revealed: !masked);
                      } else if (enhanced && a['kind'] == 'opinion') {
                        if (ref
                            .read(liveProvider)
                            .opinionInvites
                            .any((i) => _opinionEvent(a, i))) {
                          _openOpinion(context, post, true);
                        }
                      } else {
                        _thread(context, post.id, hidden: masked);
                      }
                    },
                  ),
                  if (a['kind'] == 'impact' && post != null)
                    _ThankAction(event: a),
                  if (quote != null && post != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: _EntryActions(
                        entryId: post.id,
                        inThread: true,
                        hidden: masked,
                      ),
                    ),
                  if (reply &&
                      post != null &&
                      !post.replyTargetUnavailable &&
                      post.parent != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: _EntryActions(
                        entryId: post.id,
                        inThread: true,
                        hidden: masked,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _account(LiveState s) {
    final b = s.board!;
    final me = b.me!;
    final game = ref.watch(_playground);
    final members = s.following.map((id) => b.members[id]).whereType<Member>();
    return ListView(
      key: const PageStorageKey('live-account'),
      padding: const EdgeInsets.all(16),
      children: [
        Paper(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: PersonaAvatar(index: me.avatar, size: 78)),
              Text(
                me.name,
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('live-my-portrait'),
                onPressed: () => _profile(context, me.id, revealed: true),
                child: Text(context.tr('الصفحة الشخصية')),
              ),
              if (game != null)
                OutlinedButton(
                  onPressed: () => _pickLocal(context, ref),
                  child: Text(context.tr('بدّل الشخصية')),
                )
              else
                OutlinedButton.icon(
                  key: const ValueKey('live-invite'),
                  onPressed: () => _shareMember(context, me.id),
                  icon: const Icon(Icons.link),
                  label: Text(context.tr('شارك رابط شخصيتي')),
                ),
              const SizedBox(height: 6),
              Text(_chatRule90(context, ref), textAlign: TextAlign.center),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_community72(ref)) ...[
          if (_owner83(s))
            ListTile(
              key: const ValueKey('account-owner83'),
              leading: Badge(
                isLabelVisible: _ownerQueue83(s) > 0,
                child: const Icon(Icons.space_dashboard_outlined),
              ),
              title: Text(context.tr('لوحة المالك')),
              onTap: () => _openOwner83(context),
            ),
          ListTile(
            key: const ValueKey('account-design86'),
            leading: const Icon(Icons.brush_outlined),
            title: Text(context.tr('صمّم شخصيتك')),
            onTap: () => _openDesign86(context),
          ),
          if (!_anyStories86(s))
            ListTile(
              key: const ValueKey('account-daily86'),
              leading: const Icon(Icons.schedule_rounded),
              title: Text(context.tr('حكاية النهارده')),
              onTap: () => _openDay86(context, me.id),
            ),
          ListTile(
            key: const ValueKey('account-saved81'),
            leading: const Icon(Icons.bookmark_outline_rounded),
            title: Text(context.tr('المحفوظات')),
            onTap: () => go(1),
          ),
          if (_meetOn88(ref))
            ListTile(
              key: const ValueKey('account-met88'),
              leading: Badge(
                isLabelVisible: _meetNews88(s) > 0,
                child: const Icon(Icons.blur_on_rounded),
              ),
              title: Text(context.tr('ناس مبقوش غرباء')),
              onTap: () => _openMet88(context),
            ),
          ListTile(
            key: const ValueKey('account-friends67'),
            leading: Badge(
              isLabelVisible: (s.ties67['pending'] as int? ?? 0) > 0,
              child: const Icon(Icons.people_outline_rounded),
            ),
            title: Text(context.tr('أصحابي')),
            onTap: () => _openTies67(context),
          ),
          ListTile(
            key: const ValueKey('account-groups67'),
            leading: Badge(
              isLabelVisible: _groupNews87(s) > 0,
              child: const Icon(Icons.forum_outlined),
            ),
            title: Text(context.tr('المجموعات')),
            onTap: () => _openGroups87(context),
          ),
          ListTile(
            key: const ValueKey('account-safety67'),
            leading: Badge(
              isLabelVisible:
                  (!_owner83(s) && _ownerQueue83(s) > 0) || _held81(s.safety67),
              child: const Icon(Icons.shield_outlined),
            ),
            title: Text(context.tr('مركز الأمان')),
            subtitle: s.safety67['paused'] == true
                ? Text(context.tr('حسابك متوقف مؤقتًا'))
                : _held81(s.safety67)
                ? Text(context.tr('قرار على مشاركتك'))
                : null,
            onTap: () => _openSafety67(context),
          ),
          const Divider(),
        ],
        if (b.impactSummary.isNotEmpty) _ImpactPanel(board: b),
        if (members.isNotEmpty) ...[
          Text(
            context.tr('بتابعهم'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final m in members) _MemberBar(memberId: m.id),
          const SizedBox(height: 10),
        ],
        if (b.blocked.isNotEmpty) ...[
          Text(
            context.tr('الشخصيات المحظورة'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final m in b.blocked)
            ListTile(
              title: Text(m.name),
              trailing: TextButton(
                onPressed: () => _act(context, ref, 'block', {
                  'member': m.id,
                  'enabled': false,
                }, success: context.tr('تم إلغاء الحظر.')),
                child: Text(context.tr('إلغاء الحظر')),
              ),
            ),
        ],
        if (game == null || game.world.account != null)
          ListTile(
            key: const ValueKey('live-recovery-settings'),
            leading: const Icon(Icons.key_rounded),
            title: Text(context.tr('رمز استعادة الحساب')),
            subtitle: Text(
              context.tr('لو فقدت الرمز، اطلب رمز جديد واحفظه في مكان آمن.'),
            ),
            onTap: s.busy ? null : () => showReplaceCode(context, ref),
          ),
        if (game == null) const _Mine86(),
        const _LookTile85(),
        const LanguageButton(),
        if (game == null) ...[
          OutlinedButton(
            onPressed: invite,
            child: Text(context.tr('نسخ رابط غريب')),
          ),
          TextButton(
            onPressed: () => openSite('/?demo=1'),
            child: Text(context.tr('افتح التجربة المحلية')),
          ),
        ],
        TextButton(
          key: const ValueKey('live-logout'),
          onPressed: s.busy ? null : ref.read(liveProvider.notifier).logout,
          child: Text(context.tr('تسجيل الخروج')),
        ),
      ],
    );
  }
}

/// Changing the feed replaces the vertical list and its horizontal filter row.
/// Reveal the new selection once, without moving the reading position or
/// snapping the chips back when background refreshes arrive.
class _SelectedScopeLabel extends StatefulWidget {
  const _SelectedScopeLabel(this.name);
  final String name;

  @override
  State<_SelectedScopeLabel> createState() => _SelectedScopeLabelState();
}

class _SelectedScopeLabelState extends State<_SelectedScopeLabel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = context.findRenderObject();
      final row = Scrollable.maybeOf(context, axis: Axis.horizontal);
      if (target != null && target.attached && row != null) {
        row.position.ensureVisible(target, alignment: 0.5);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Text(widget.name);
}

class _FeedEntry extends StatelessWidget {
  const _FeedEntry({
    required this.hint,
    required this.newest,
    required super.key,
    required this.exchange,
    required this.focus,
    required this.picker,
    required this.latest,
    required this.item,
    required this.board,
    required this.hidden,
    required this.enhanced,
    required this.query,
  });
  final _Exchange? exchange;
  final HomeHint74? hint;
  final VoidCallback newest;
  final _Dialogue? focus;
  final Widget? picker;
  final Entry? latest;
  final Entry item;
  final Community board;
  final bool hidden, enhanced;
  final String query;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[item.topic]!;
    final replies = board.replies[item.id] ?? const <Entry>[];
    final sample = query.isEmpty
        ? _effectIndex(board).byTarget[item.id]?.firstOrNull?.reply ??
              replies
                  .where(
                    (e) =>
                        !e.replyTargetUnavailable &&
                        e.authorId != item.authorId &&
                        e.replyTo == null,
                  )
                  .lastOrNull
        : replies.where((e) => _search94(e.body).contains(query)).lastOrNull;
    final turn = focus?.response ?? latest ?? exchange?.returned ?? sample;
    final reader = enhanced ? _circleIndex(board) : null;
    final hasBranches =
        enhanced &&
        replies.any(
          (reply) => reply.replyTo != null && reader!.visible(reply.id),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final speaker = Row(
                  children: [
                    Expanded(
                      child: _MemberBar(
                        memberId: item.authorId,
                        time: item.created,
                        fromEntry: item,
                        hidden: hidden,
                      ),
                    ),
                    _CircleQuick(item, hidden: hidden),
                  ],
                );
                final details = Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (enhanced)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          color: topic.color.withValues(alpha: .11),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          child: Text(
                            topic.label,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.55,
                              fontWeight: FontWeight.w700,
                              color: topicInk(context, topic),
                            ),
                          ),
                        ),
                      )
                    else
                      Text(
                        topic.label,
                        style: TextStyle(
                          fontSize: 14,
                          color: topicInk(context, topic),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (item.invitesMoves)
                      Text(
                        context.tr('لو إنت مكاني، هتعمل إيه؟'),
                        style: TextStyle(
                          color: c.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    if (item.intent case final intent?)
                      Text(
                        intent.label,
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 14,
                        ),
                      ),
                    if (hint case final reason?)
                      _HomeReason74(
                        item: item,
                        hint: reason,
                        hidden: hidden,
                        newest: newest,
                      ),
                  ],
                );
                if (enhanced &&
                    box.maxWidth >= 540 &&
                    MediaQuery.textScalerOf(context).scale(14) < 18) {
                  return Row(
                    children: [
                      Expanded(flex: 3, child: speaker),
                      const SizedBox(width: 12),
                      Flexible(flex: 2, child: details),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    speaker,
                    SizedBox(height: enhanced ? 2 : 6),
                    details,
                  ],
                );
              },
            ),
            const SizedBox(height: 6),
            if (item.publicEffect case final kind?
                when _effectIndex(board).byReply.containsKey(item.id))
              _EffectStamp(kind, small: true),
            if (item.passage != null)
              _PassageQuote(item, hidden: hidden, compact: true),
            if (item.practice != null)
              _SourceQuote(story: item, hidden: hidden),
            _EntryWords(
              item,
              onOpen: () => _thread(context, item.id, hidden: hidden),
              child: item.practice != null
                  ? _PracticeBody(item.practice!, compact: true)
                  : item.ground != null && _groundIndex(board).contains(item.id)
                  ? _GroundText(item, compact: true)
                  : Text(
                      item.body,
                      textDirection: contentDirection(item.body, null),
                      maxLines: 7,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 18, height: 1.75),
                    ),
            ),
            if (item.practice == null &&
                (item.quoteId != null || item.quoteUnavailable))
              _SourceQuote(story: item, hidden: hidden),
            if (item.outcome case final outcome?) _OutcomeLabel(outcome),
            if (item.move case final move?) _MoveLabel(move),
            if (item.checkIn case final intent?
                when _careIndex(board).contains(item.id))
              _CareTag(intent),
            if (item.replyStyle case final style?) _StyleLine(style),
            const SizedBox(height: 4),
            _EntryActions(entryId: item.id, hidden: hidden),
            if (focus case final talk?) ...[
              const SizedBox(height: 8),
              _Words71(row: talk, hidden: hidden, compact: true),
              if (picker != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: picker,
                ),
              if (!enhanced)
                _EntryActions(
                  entryId: talk.response.id,
                  inThread: true,
                  hidden: hidden,
                ),
            ] else if (latest case final update?) ...[
              const SizedBox(height: 10),
              _OutcomePanel(update, hidden, compact: true),
              if (!enhanced)
                _EntryActions(
                  entryId: update.id,
                  inThread: true,
                  hidden: hidden,
                ),
            ] else if (exchange case final scene?) ...[
              const SizedBox(height: 12),
              _ExchangePreview(scene, hidden),
              if (!enhanced)
                _EntryActions(
                  entryId: scene.returned.id,
                  inThread: true,
                  hidden: hidden,
                ),
            ] else if (sample != null) ...[
              const SizedBox(height: 12),
              Material(
                color: c.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  key: _effectIndex(board).byReply.containsKey(sample.id)
                      ? ValueKey('live-effect-preview-${item.id}')
                      : null,
                  onTap: () => _thread(context, sample.id, hidden: hidden),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!hidden) _Who91(sample),
                        if (sample.checkIn case final intent?
                            when _careIndex(board).contains(sample.id))
                          _CareTag(intent)
                        else if (sample.publicEffect case final kind?
                            when _effectIndex(
                              board,
                            ).byReply.containsKey(sample.id))
                          _EffectStamp(kind, small: true)
                        else if (hidden)
                          Text(
                            context.tr('ردّ من النقاش'),
                            style: TextStyle(
                              color: c.primary,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        if (sample.passage != null)
                          _PassageQuote(sample, hidden: hidden, compact: true),
                        if (sample.move case final move?) _MoveLabel(move),
                        if (sample.replyStyle case final style?)
                          _StyleLine(style),
                        _EntryWords(
                          sample,
                          child: switch (sample) {
                            _ when sample.heard != null => _HeardWords(
                              sample,
                              compact: true,
                            ),
                            _ when sample.isVoice => _VoiceText(
                              sample,
                              compact: true,
                            ),
                            _
                                when sample.ground != null &&
                                    _groundIndex(board).contains(sample.id) =>
                              _GroundText(sample, compact: true),
                            _ => Text(
                              sample.body,
                              maxLines: 3,
                              textDirection: contentDirection(
                                sample.body,
                                null,
                              ),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                height: 1.65,
                              ),
                            ),
                          },
                        ),
                        if (hidden && sample.authorId != board.me!.id)
                          Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextButton(
                                    onPressed: () => _profile(
                                      context,
                                      sample.authorId,
                                      fromEntry: sample,
                                      revealed: !hidden,
                                    ),
                                    child: Text(
                                      context.tr('شوف مواقف لنفس الشخص'),
                                    ),
                                  ),
                                ),
                              ),
                              _CircleQuick(sample, hidden: hidden),
                            ],
                          ),
                        if (!enhanced)
                          _EntryActions(
                            entryId: sample.id,
                            inThread: true,
                            hidden: hidden,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (query.isEmpty && item.parent == null)
              _QuickReplies(
                root: item,
                hidden: hidden,
                turn: turn,
                excluded: focus != null
                    ? {focus!.source.id, focus!.prompt.id}
                    : latest == null && exchange != null
                    ? {exchange!.first.id, exchange!.feedback.id}
                    : const {},
              ),
            if (enhanced && query.isEmpty && item.parent == null) ...[
              if (hasBranches)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: ValueKey('feed-branch68-${item.id}'),
                    onPressed: () =>
                        _openBranch68(context, item.id, hidden: hidden),
                    icon: const Icon(Icons.account_tree_outlined, size: 19),
                    label: Text(context.tr('الحوار خطوة بخطوة')),
                  ),
                ),
              _Inline68(root: item, turn: turn, hidden: hidden),
            ],
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _DailyQuestion extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final daily = scenarioForDay(dayIdFor(DateTime.now()));
    return Material(
      color: const Color(0xff321c70),
      borderRadius: BorderRadius.circular(19),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('موقف اليوم · {0}', [daily.title]),
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: Color(0xffffc599),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(
                  width: 76,
                  height: 46,
                  child: CharacterScene.repair(),
                ),
              ],
            ),
            Text(
              daily.question,
              style: const TextStyle(
                fontSize: 17,
                height: 1.6,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              key: const ValueKey('live-daily'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xffffc599),
                foregroundColor: const Color(0xff331962),
              ),
              onPressed: () => _composeLive(context, prompt: daily.question),
              child: Text(context.tr('اكتب ردّك بطريقتك')),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImpactPanel extends StatelessWidget {
  const _ImpactPanel({required this.board});
  final Community board;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Paper(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('أثرك في الناس'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          if (board.impactSummary.isEmpty)
            Text(
              context.tr('هنا هتلاقي الردود والمتابعات وأثر كلامك على الناس.'),
            ),
          for (final item in board.impactSummary)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  _ImpactPose(item, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.summary,
                      style: const TextStyle(fontSize: 16, height: 1.65),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
