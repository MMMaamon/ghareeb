part of 'network.dart';

// These controls share one protocol. Real accounts require explicit server
// support, and keep using the authenticated transport for every action.
bool _scopeCommunity72(ProviderContainer scope) =>
    scope.read(_playground) != null || scope.read(liveProvider).extended72;

/// Compose and profile routes preserve the feed's scroll offset.
class _Shell67 extends ConsumerWidget {
  const _Shell67({
    required this.home,
    this.detail = false,
    required this.page,
    required this.go,
    required this.child,
    required this.search,
    required this.toggleSearch,
    required this.toggleAliases,
    required this.query,
    required this.topic,
    required this.hidden,
  });
  final _SocialHomeState home;
  final bool detail;
  final int page;
  final ValueChanged<int> go;
  final Widget child;
  final bool search, hidden;
  final VoidCallback toggleSearch, toggleAliases;
  final ValueChanged<String> query;
  final String? topic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final c = Theme.of(context).colorScheme;
    final me = s.me;
    if (me == null || s.board == null) return const SizedBox.shrink();
    final width = MediaQuery.sizeOf(context).width;
    final large = MediaQuery.textScalerOf(context).scale(16) > 20;
    final wide = width >= 950 && !large;
    final names = [
      context.tr('الرئيسية'),
      context.tr('المحفوظات'),
      context.tr('النشاط'),
      context.tr('الرسائل'),
      context.tr('إعدادات الحساب'),
      context.tr('اكتشف'),
      context.tr('انشر'),
      context.tr('شخصيتي'),
    ];
    final icons = [
      Icons.home_rounded,
      Icons.bookmark_rounded,
      Icons.notifications_rounded,
      Icons.chat_bubble_rounded,
      Icons.settings_rounded,
      Icons.explore_rounded,
      Icons.add_rounded,
      Icons.person_rounded,
    ];
    final outlines = [
      Icons.home_outlined,
      Icons.bookmark_outline_rounded,
      Icons.notifications_none_rounded,
      Icons.chat_bubble_outline_rounded,
      Icons.settings_outlined,
      Icons.explore_outlined,
      Icons.add_rounded,
      Icons.person_outline_rounded,
    ];
    const destinations = [0, 5, 6, 3, 7];
    final review = _ownerQueue83(s) > 0 || _held81(s.safety67);
    final pending = (s.ties67['pending'] as int? ?? 0) > 0;
    Key k(int i) => ValueKey(switch (i) {
      5 => 'nav-discover67',
      6 => 'nav-publish67',
      7 => 'nav-portrait67',
      _ => 'live-tab-$i',
    });
    void open(int i) {
      if (i == 6) {
        _createPost67(context, topic: page == 0 ? topic : null);
        return;
      }
      if (i == 7 && page == 7) return;
      if (i == 7) {
        _profile(context, me.id, revealed: true);
        return;
      }
      go(i);
    }

    Widget glyph(int i) => Badge(
      key: ValueKey('live-badge-$i'),
      isLabelVisible:
          (i == 2 && (pending || s.activity.any(s.unread))) ||
          (i == 0 && _meetNews88(s) > 0) ||
          (i == 3 && (s.hasUnreadDirect || _groupNews87(s) > 0)) ||
          (i == 4 && (pending || review)),
      child: i == 7
          ? PersonaAvatar(index: me.avatar, size: 27)
          : Icon(page == i ? icons[i] : outlines[i], size: 24),
    );
    Widget side(int i) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: ListTile(
        key: k(i),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        selected: i == page,
        selectedTileColor: c.primaryContainer,
        leading: glyph(i),
        title: Text(
          names[i],
          style: TextStyle(
            fontSize: 16,
            fontWeight: i == page ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        onTap: () => open(i),
      ),
    );
    Widget friends() => ListTile(
      key: const ValueKey('friends67'),
      leading: Badge(
        isLabelVisible: pending,
        child: const Icon(Icons.people_outline_rounded),
      ),
      title: Text(context.tr('أصحابي')),
      onTap: () => _openTies67(context),
    );
    Widget safety() => ListTile(
      key: const ValueKey('safety67-hub'),
      leading: Badge(
        // The owner's reviews are marked on the owner page instead.
        isLabelVisible: _owner83(s) ? _held81(s.safety67) : review,
        child: const Icon(Icons.shield_outlined),
      ),
      title: Text(context.tr('مركز الأمان')),
      onTap: () => _openSafety67(context),
    );
    Widget barButton(int i) => IconButton(
      key: k(i),
      tooltip: names[i],
      onPressed: () => open(i),
      icon: glyph(i),
    );
    Widget rail() => SizedBox(
      width: 220,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        children: [
          // Detail pages have their own app bar and no persona picker.
          // Keep the targets aligned with the rail on the root page.
          if (detail)
            SizedBox(
              height:
                  kToolbarHeight +
                  (ref.watch(_playground) == null
                      ? 0
                      : 12 +
                            2 *
                                (MediaQuery.textScalerOf(context).scale(14) *
                                        1.4)
                                    .round()),
              child: const Center(
                child: FittedBox(fit: BoxFit.scaleDown, child: Wordmark()),
              ),
            ),
          side(0),
          side(5),
          side(3),
          side(7),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: FilledButton.icon(
              key: k(6),
              onPressed: () => open(6),
              icon: const Icon(Icons.edit_outlined),
              label: Text(context.tr('انشر')),
            ),
          ),
          const Divider(height: 26),
          side(1),
          friends(),
          if (_meetOn88(ref))
            ListTile(
              key: const ValueKey('rail-met88'),
              leading: Badge(
                isLabelVisible: _meetNews88(s) > 0,
                child: const Icon(Icons.blur_on_rounded),
              ),
              title: Text(context.tr('ناس مبقوش غرباء')),
              onTap: () => _openMet88(context),
            ),
          ListTile(
            key: const ValueKey('groups67'),
            leading: Badge(
              isLabelVisible: _groupNews87(s) > 0,
              child: const Icon(Icons.forum_outlined),
            ),
            title: Text(context.tr('المجموعات')),
            onTap: () => _openGroups87(context),
          ),
          safety(),
          if (_owner83(s))
            ListTile(
              key: const ValueKey('rail-owner83'),
              leading: Badge(
                isLabelVisible: _ownerQueue83(s) > 0,
                child: const Icon(Icons.space_dashboard_outlined),
              ),
              title: Text(context.tr('لوحة المالك')),
              onTap: () => _openOwner83(context),
            ),
          const Divider(height: 22),
          ListTile(
            key: const ValueKey('rail-look85'),
            leading: const Icon(Icons.palette_outlined),
            title: Text(context.tr('المظهر')),
            onTap: () => _openLook85(context),
          ),
          const LanguageButton(),
        ],
      ),
    );
    final content = Column(
      children: [
        if (search)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: _SearchBox94(onQuery: query, saved: page == 1),
          ),
        Expanded(child: child),
      ],
    );
    return PopScope(
      canPop: detail || (page == 0 && !search),
      onPopInvokedWithResult: (pop, _) {
        if (!pop && !detail) {
          if (page == 5 && home._discover94 != 'people-tab94') {
            go(5);
          } else {
            go(search ? page : 0);
          }
        }
      },
      child: Scaffold(
        key: detail ? const ValueKey('detail94') : const ValueKey('live-home'),
        appBar: detail
            ? null
            : AppBar(
                automaticallyImplyLeading: false,
                titleSpacing: 12,
                title: page == 0
                    ? (width < 416 || large
                          ? const GhareebMark(width: 35)
                          : const Wordmark())
                    : Text(
                        names[page],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                actions: [
                  // Names are shown unless the reader chose otherwise. The way
                  // back stands here, and the choice itself is with the colours.
                  if (hidden && (page == 0 || page == 2 || page == 5))
                    IconButton(
                      key: const ValueKey('social-mask68'),
                      tooltip: context.tr('إظهار الألقاب'),
                      icon: const Icon(Icons.visibility_outlined),
                      onPressed: toggleAliases,
                    ),
                  if (page == 0 || page == 1)
                    IconButton(
                      key: const ValueKey('live-search-button'),
                      tooltip: search ? context.tr('إغلاق') : context.tr('بحث'),
                      onPressed: toggleSearch,
                      icon: Icon(
                        search ? Icons.close_rounded : Icons.search_rounded,
                      ),
                    ),
                  if (wide)
                    IconButton(
                      key: const ValueKey('live-refresh'),
                      tooltip: context.tr('تحديث'),
                      onPressed: s.busy
                          ? null
                          : () => ref.read(liveProvider.notifier).refresh(),
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  barButton(2),
                  barButton(4),
                  const SizedBox(width: 6),
                ],
              ),
        body: SafeArea(
          child: Column(
            children: [
              if (!detail && s.offline)
                Material(
                  color: c.errorContainer,
                  child: ListTile(
                    title: Text(_liveError(s.error)),
                    subtitle: Text(context.tr('إعادة المحاولة')),
                    onTap: () => ref.read(liveProvider.notifier).refresh(),
                  ),
                )
              else if (!detail && s.busy)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (wide) rail(),
                    Flexible(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: detail && wide && width >= 1200
                              ? 746 + 270
                              : 746,
                        ),
                        child: content,
                      ),
                    ),
                    if (!detail && wide && width >= 1200)
                      SizedBox(
                        width: 270,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(12, 17, 12, 18),
                          children: [
                            // Explore itself holds the same links.
                            if (page != 5) ...[
                              Paper(
                                padding: const EdgeInsets.all(13),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      context.tr('اكتشف'),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 7),
                                    _CircleHome(hidden: hidden),
                                    _RoleLink68(hidden: hidden, rail: true),
                                    Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: _OpinionHome(hidden: hidden),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],
                            _ImpactPanel(board: s.board!),
                            if (page == 0 || page == 2)
                              _Continue68(hidden: hidden),
                            // These pages are for what people wrote.
                            if (page != 5 && !_meetOn88(ref)) _DailyQuestion(),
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
            : Material(
                color: c.surface,
                child: SafeArea(
                  top: false,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: c.outlineVariant)),
                    ),
                    padding: const EdgeInsets.fromLTRB(3, 6, 3, 5),
                    child: Row(
                      children: [
                        for (final i in destinations)
                          Expanded(
                            child: Semantics(
                              selected: i == page,
                              button: true,
                              label: names[i],
                              onTap: () => open(i),
                              excludeSemantics: true,
                              child: InkWell(
                                key: k(i),
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => open(i),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 54,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (i == 6)
                                        Container(
                                          width: 48,
                                          height: 43,
                                          decoration: BoxDecoration(
                                            color: c.primary,
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.add_rounded,
                                            size: 30,
                                            color: c.onPrimary,
                                          ),
                                        )
                                      else ...[
                                        IconTheme(
                                          data: IconThemeData(
                                            color: i == page
                                                ? c.primary
                                                : c.onSurfaceVariant,
                                          ),
                                          child: glyph(i),
                                        ),
                                        const SizedBox(height: 2),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              names[i],
                                              maxLines: 1,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: i == page
                                                    ? FontWeight.w800
                                                    : FontWeight.w500,
                                                color: i == page
                                                    ? c.primary
                                                    : c.onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _StartPost67 extends StatelessWidget {
  const _StartPost67({required this.me, required this.topic});
  final Member me;
  final String? topic;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final compact =
        MediaQuery.sizeOf(context).width < 370 ||
        MediaQuery.textScalerOf(context).scale(16) > 18;
    return Paper(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        children: [
          if (!compact) ...[
            PersonaAvatar(index: me.avatar, size: 39),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: InkWell(
              key: const ValueKey('live-create'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => _composeLive(context, topic: topic),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  compact
                      ? context.tr('احكي موقف عشته')
                      : context.tr('إيه الموقف اللي شاغلك؟'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.onSurfaceVariant,
                    fontSize: compact ? 15 : 16,
                  ),
                ),
              ),
            ),
          ),
          // On a phone the same list opens from the button below.
          if (MediaQuery.sizeOf(context).width >= 600)
            IconButton.filledTonal(
              key: const ValueKey('ideas67'),
              onPressed: () => _createPost67(context, topic: topic),
              tooltip: context.tr('أفكار للكتابة'),
              icon: const Icon(Icons.edit_outlined, size: 21),
            ),
        ],
      ),
    );
  }
}

class _JoinTopic67 extends ConsumerWidget {
  const _JoinTopic67({required this.topic});
  final String topic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final interested = (s.daily67['topics'] as List? ?? const []).contains(
      topic,
    );
    return TextButton.icon(
      key: const ValueKey('topic-follow67'),
      onPressed: s.busy
          ? null
          : () => _act(context, ref, 'daily67', {
              'task': 'topic',
              'topic': topic,
              'enabled': !interested,
            }),
      icon: Icon(interested ? Icons.check_rounded : Icons.add_rounded),
      label: Text(
        interested ? context.tr('بتابع الموضوع') : context.tr('تابع الموضوع'),
      ),
    );
  }
}
