import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/moderation/review_queue.dart';
import '../l10n/catalog.dart';
import '../navigation/page_actions.dart';
import '../navigation/search_shortcut.dart';
import '../styles/brand.dart';
import '../widgets/common/tab_viewport.dart';
import 'compose.dart';
import 'desktop_sidebar.dart';
import 'explore.dart';
import 'feed.dart';
import 'following.dart';
import 'navigation.dart';
import 'profile.dart';
import 'search_destinations.dart';
import 'search_session.dart';
import 'shell_controls.dart';
import 'state.dart';

class Home extends ConsumerStatefulWidget {
  const Home({super.key});
  @override
  ConsumerState<Home> createState() => _HomeState();
}

class _HomeState extends ConsumerState<Home> {
  late final search = FeedSearchSession()..addListener(_refreshSearch);

  void _refreshSearch() => setState(() {});

  TabNavigation get navigation => ref.read(navigationProvider.notifier);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleSearchKey);
  }

  // Closing a route via accessibility can leave the navigator focused instead
  // of a feed child. Only the visible, searchable tab may claim the shortcut.
  bool _handleSearchKey(KeyEvent event) {
    if (!isSearchShortcut(event)) return false;
    if (!canOpenPage(context) ||
        !ref.read(navigationProvider).tab.supportsSearch ||
        ref.read(communityProvider).value?.me == null) {
      return false;
    }
    search.open();
    return true;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleSearchKey);
    search.dispose();
    super.dispose();
  }

  void back() {
    if (!canOpenPage(context)) return;
    if (search.active) return search.close();
    search.shortcuts.requestFocus();
    final leavingTopic = ref.read(navigationProvider).tab == CommunityTab.home;
    navigation.back();
    if (leavingTopic) search.resume();
  }

  void switchTab(int index) {
    final tab = CommunityTab.values[index];
    final current = ref.read(navigationProvider).tab;
    final closingSearch = search.active && current == tab;
    final resetting = current == CommunityTab.home && tab == current;
    search.close(forgetOrigin: resetting && !closingSearch);
    if (!closingSearch) navigation.select(tab);
  }

  void showTopic(String? topic) {
    search.close(forgetOrigin: true);
    navigation.showFeed(topic: topic);
  }

  void visitMatch(String topic) {
    if (!canOpenPage(context) ||
        !search.active ||
        !ref.read(navigationProvider).atRoot) {
      return;
    }
    search.park();
    navigation.showFeed(topic: topic);
  }

  void home() {
    search.close(forgetOrigin: true);
    navigation.resetHome();
  }

  Future<void> openExplore() async {
    final target = await pushPage<({String? topic})>(
      context,
      (route) => Scaffold(
        body: ExploreView(
          onTopic: (id) => closePage(route, (topic: id)),
          onSearch: () => closePage(route, (topic: null)),
          onManage: () {
            if (!mounted) return;
            final board = ref.read(communityProvider).asData?.value;
            if (board != null) manageTopics(route, board.topicCounts);
          },
        ),
      ),
    );
    if (target == null || !mounted || !canOpenPage(context)) return;
    showTopic(target.topic);
    if (target.topic == null) search.open();
  }

  Future<void> manage() async {
    final counts = ref.read(communityProvider).requireValue.topicCounts;
    if (!await manageTopics(context, counts) || !mounted) return;
    search.close(forgetOrigin: true);
    navigation.showFeed(following: ref.read(followedProvider).isNotEmpty);
  }

  Future<void> openFollowed() async {
    if (ref.read(followedProvider).isEmpty) return manage();
    search.close(forgetOrigin: true);
    navigation.showFeed(following: true);
  }

  Future<void> write([String kind = 'ask']) async {
    final selection = ref.read(navigationProvider);
    final posted = await compose(
      context,
      topic: selection.tab == CommunityTab.home ? selection.topic : null,
      kind: kind,
    );
    if (!mounted || !posted) return;
    home();
    notice(
      context,
      ref.read(repositoryProvider).demo
          ? tr('اتحفظت مشاركتك في التجربة المحلية.')
          : tr('تم نشر مشاركتك.'),
    );
  }

  Widget _panels(
    TabSelection selected, {
    required bool desktop,
    required bool moderator,
  }) {
    final followed = selected.following ? ref.watch(followedProvider) : null;
    final inHome = selected.tab == CommunityTab.home;
    DiscussionFeed feed({bool scoped = false}) => DiscussionFeed(
      key: ValueKey((
        scoped ? selected.topic : null,
        scoped && selected.following,
      )),
      topic: scoped ? selected.topic : null,
      followedTopics: scoped ? followed : null,
      onFollowed: openFollowed,
      onManage: manage,
      onSearchAllTopics: () {
        search.forgetOrigin();
        navigation.showFeed();
      },
      onVisitMatch: scoped ? null : visitMatch,
      query: inHome && selected.scoped == scoped
          ? search.query
          : scoped
          ? ''
          : search.parkedQuery,
      onClearSearch: search.close,
      compact: !desktop,
      onTopic: showTopic,
      write: write,
    );

    final padding = EdgeInsets.symmetric(horizontal: desktop ? 0 : 12);
    return TabViewport(
      current: selected.current,
      homeEpoch: selected.homeEpoch,
      compact: !desktop,
      panels: [
        // Retain one original feed while browsing a community. Switching
        // communities replaces the second slot rather than growing a stack.
        IndexedStack(
          index: selected.scoped ? 1 : 0,
          sizing: StackFit.expand,
          children: [
            TickerMode(enabled: !selected.scoped, child: feed()),
            if (selected.scoped) feed(scoped: true),
          ],
        ),
        DiscussionFeed(
          saved: true,
          query: selected.tab == CommunityTab.saved ? search.query : '',
          onClearSearch: search.close,
          compact: !desktop,
          onTopic: showTopic,
          write: write,
        ),
        Padding(padding: padding, child: const ProfilePage()),
        if (moderator) Padding(padding: padding, child: const ReviewQueue()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(communityProvider).value;
    if (board == null || board.me == null) return const SizedBox.shrink();
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= 880;
    final wide = width >= 1150;
    final demo = ref.watch(repositoryProvider).demo;
    final colors = Theme.of(context).colorScheme;
    final selected = ref.watch(navigationProvider);
    final tab = selected.tab;
    final searching = search.active;
    final finding = selected.atRoot && search.browsing;
    final onBack = selected.atRoot && !searching ? null : back;
    final field = DiscussionSearchField(
      controller: search.input,
      focus: search.focus,
      desktop: desktop,
      saved: tab == CommunityTab.saved,
      onClose: search.close,
      onOpen: search.open,
      onChanged: search.changed,
    );
    return Focus(
      focusNode: search.shortcuts,
      autofocus: true,
      skipTraversal: true,
      child: Scaffold(
        backgroundColor: !desktop && tab.supportsSearch ? colors.surface : null,
        bottomNavigationBar:
            desktop || MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : CommunityDock(
                page: selected.current,
                select: switchTab,
                write: write,
              ),
        body: SafeArea(
          bottom: desktop,
          child: Column(
            children: [
              if (!desktop)
                CommunityBar(
                  page: selected.current,
                  demo: demo,
                  moderator: board.moderator,
                  searching: searching,
                  searchField: field,
                  select: switchTab,
                  onBack: onBack,
                  onSearch: search.open,
                  onExplore: openExplore,
                ),
              Expanded(
                child: TabShell(
                  onBack: onBack,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: wide
                            ? 1320
                            : desktop
                            ? 1100
                            : 740,
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: desktop ? 18 : 0,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (desktop) ...[
                              SizedBox(
                                width: wide ? 238 : 222,
                                child: DesktopSidebar(
                                  selected: selected,
                                  board: board,
                                  demo: demo,
                                  searchField: field,
                                  onBack: selected.atRoot ? null : back,
                                  searching: searching,
                                  onTab: switchTab,
                                  onHome: home,
                                  onExplore: openExplore,
                                  onWrite: write,
                                  onManage: manage,
                                  onFollowed: openFollowed,
                                  onTopic: showTopic,
                                ),
                              ),
                              VerticalDivider(
                                width: 1,
                                thickness: 1,
                                color: colors.outlineVariant,
                              ),
                              const SizedBox(width: 18),
                            ],
                            Expanded(
                              child: IndexedStack(
                                index: finding ? 1 : 0,
                                sizing: StackFit.expand,
                                children: [
                                  TickerMode(
                                    enabled: !finding,
                                    child: _panels(
                                      selected,
                                      desktop: desktop,
                                      moderator: board.moderator,
                                    ),
                                  ),
                                  if (finding)
                                    SearchLanding(
                                      board: board,
                                      demo: demo,
                                      onTopic: visitMatch,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
