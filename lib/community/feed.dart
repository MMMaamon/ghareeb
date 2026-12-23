import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coffee/coffee.dart';
import '../data/models.dart';
import '../discovery/demo_walkthrough.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../scenarios/scenario_card.dart';
import '../scenarios/scenario_editor.dart';
import '../styles/brand.dart';
import '../topics/topics.dart';
import 'actions.dart';
import 'activity_state.dart';
import 'bookmark_actions.dart';
import 'community_header.dart';
import 'drafts.dart';
import 'entry_card.dart';
import 'encounter_reader.dart';
import 'encounter_shortcut.dart';
import 'highlights.dart';
import 'post_artwork.dart';
import 'reading_body.dart';
import 'reading_controls.dart';
import 'reading_shelf.dart';
import 'recent_replies.dart';
import 'saved_unread.dart';
import 'search.dart';
import 'search_controls.dart';
import 'search_destinations.dart';
import 'state.dart';

part 'feed_actions.dart';
part 'feed_empty.dart';
part 'feed_layout.dart';
part 'feed_return.dart';
part 'saved_collections.dart';
part 'saved_filter.dart';

final _searchProvider = Provider<DiscussionSearch?>((ref) {
  final board = ref.watch(communityProvider).value;
  return board == null || board.me == null ? null : DiscussionSearch(board);
});

class DiscussionFeed extends ConsumerStatefulWidget {
  const DiscussionFeed({
    super.key,
    required this.query,
    required this.onTopic,
    required this.write,
    required this.compact,
    this.saved = false,
    this.topic,
    this.followedTopics,
    this.onFollowed,
    this.onManage,
    this.onClearSearch,
    this.onSearchAllTopics,
    this.onVisitMatch,
  });
  final bool saved, compact;
  final String? topic;
  final Set<String>? followedTopics;
  final VoidCallback? onFollowed, onManage;
  final VoidCallback? onClearSearch, onSearchAllTopics;
  final String query;
  final ValueChanged<String?> onTopic;
  final ValueChanged<String>? onVisitMatch;
  final Future<void> Function(String) write;
  @override
  ConsumerState<DiscussionFeed> createState() => _FeedState();
}

class _FeedState extends ConsumerState<DiscussionFeed> {
  // Reopen a completed day only on request. A new submission still reveals
  // the answers immediately without burying the feed on the next visit.
  String? expandedAnswer;
  String? collection;
  bool grid = false;
  bool unreadOnly = false;

  void toggleUnread() {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => unreadOnly = !unreadOnly);
  }

  void chooseCollection(String? next) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => collection = next);
  }

  DiscussionOrder order = DiscussionOrder.newest;
  DiscussionFilter filter = DiscussionFilter.all;
  // Keep the viewport when only its desktop frame changes. Each feed owns
  // one reading position. Search results have a separate transient list.
  final _viewportKey = GlobalKey();
  final _positions = PageStorageBucket();
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(DiscussionFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newResults =
        oldWidget.query.isNotEmpty &&
        widget.query.isNotEmpty &&
        oldWidget.query != widget.query;
    final scopeChanged =
        oldWidget.topic != widget.topic ||
        oldWidget.followedTopics != widget.followedTopics;
    if ((newResults || scopeChanged) && scroll.hasClients) {
      scroll.jumpTo(0);
      expandedAnswer = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(_searchProvider);
    if (index == null) return const SizedBox.shrink();
    final board = index.board;
    final searching = widget.query.isNotEmpty;
    final draft = ref.watch(draftsProvider.select((d) => d.containsKey(null)));
    final noTopics = widget.followedTopics?.isEmpty ?? false;
    final unread = widget.saved ? ref.watch(savedUnreadProvider) : null;
    final onlyNew = unread != null && unreadOnly;
    final saved = onlyNew
        ? unread.keys.toSet()
        : widget.saved
        ? ref.watch(savedProvider)
        : null;
    final counts = widget.saved
        ? ref.watch(_collectionCounts)
        : const <String, int>{};
    if (widget.saved) {
      ref.listen(_collectionCounts, (_, next) {
        if (next.isEmpty && unreadOnly) setState(() => unreadOnly = false);
        if (collection != null &&
            (!next.containsKey(collection) || next.length < 2)) {
          setState(() => collection = null);
        }
      });
    }
    final selected = counts.length > 1 && counts.containsKey(collection)
        ? collection
        : null;
    final currentTopic = widget.saved ? selected : widget.topic;
    final showGrid = widget.saved && grid && !searching;
    final rows = index.find(
      query: widget.query,
      saved: saved,
      topic: currentTopic,
      followedTopics: widget.followedTopics,
      filter: filter,
      order: order,
    );
    final title = widget.saved
        ? context.tr('المحفوظات')
        : widget.followedTopics != null
        ? context.tr('مجتمعاتي')
        : topics[widget.topic]?.label ?? context.tr('ساحة النقاش');
    Future<void> refresh() =>
        tryAction(context, ref.read(communityProvider.notifier).refresh);
    void applyFilter(DiscussionFilter next) {
      // Hiding the daily card shortens the header. Keep the controls and
      // first matching discussion reachable at the new top of the list.
      if (scroll.hasClients) scroll.jumpTo(0);
      setState(() {
        expandedAnswer = null;
        filter = next;
      });
    }

    final filtered = filter != DiscussionFilter.all;
    final scoped = widget.topic != null || widget.followedTopics != null;

    final isHome = !widget.saved && !searching && !scoped && !filtered;
    final daily = isHome && board.scenario != null;
    final answerId = board.scenario?.mine?.id;
    final viewing = daily && answerId != null && expandedAnswer == answerId;
    final desktopRail =
        MediaQuery.sizeOf(context).width >= 1150 &&
        !widget.saved &&
        !searching &&
        rows.isNotEmpty &&
        rows.any((r) => board.replies[r.post.id]?.isNotEmpty ?? false);
    void toggleDay() {
      if (scroll.hasClients) scroll.jumpTo(0);
      setState(() => expandedAnswer = viewing ? null : answerId);
    }

    final showComposer = !widget.saved && !searching && !noTopics;
    final mobile = widget.compact;
    if (isHome) {
      ref.listen(
        communityProvider.select((value) => value.value?.scenario?.mine?.id),
        (before, after) {
          if (before == null && after != null) {
            setState(() => expandedAnswer = after);
            if (scroll.hasClients) scroll.jumpTo(0);
          }
        },
      );
    }
    final hasPeople =
        isHome && board.threads.any((post) => post.authorId != board.me!.id);
    final showReading =
        isHome &&
        !desktopRail &&
        ref.watch(readingTrailProvider.select((ids) => ids.isNotEmpty));
    final dayId = board.scenario?.dayId;

    // Restoring a collapsed prompt brings its question back into view.
    if (isHome) {
      ref.listen(scenarioSkipProvider, (previous, next) {
        if (previous != null && next == null && scroll.hasClients) {
          scroll.jumpTo(0);
        }
      });
    }
    final demo = ref.watch(repositoryProvider).demo;
    final firstPerson = daily && demo && !viewing
        ? encounterAuthors(board).firstOrNull
        : null;
    final direct =
        searching && !scoped && !widget.saved && widget.onVisitMatch != null
        ? searchDestinations(board, widget.query, demo)
        : const DestinationMatches([], []);
    final inlineTopics =
        mobile &&
        isHome &&
        MediaQuery.sizeOf(context).width >=
            206 + 11 * MediaQuery.textScalerOf(context).scale(14);
    final topicStrip = TopicChips(
      headline: inlineTopics,
      selected: widget.topic,
      onChange: widget.onTopic,
      following: widget.followedTopics != null,
      onFollowed: widget.onFollowed,
      onManage: inlineTopics ? null : widget.onManage,
    );
    final desktopTabs =
        !mobile && !widget.saved && !searching && widget.topic == null;
    final showCommunity =
        !widget.saved && !searching && topics.containsKey(widget.topic);
    final controls = Padding(
      padding: EdgeInsetsDirectional.only(start: inlineTopics ? 4 : 16, end: 6),
      child: DiscussionControls(
        tabs: inlineTopics ? topicStrip : null,
        title: searching
            ? '${direct.isEmpty ? title : context.tr('النقاشات')} (${rows.length})'
            : showCommunity
            ? context.tr('النقاشات')
            : title,
        followed: widget.followedTopics != null,
        saved: widget.saved,
        onFollowing: desktopTabs ? widget.onFollowed : null,
        onAll: () => widget.onTopic(null),
        filter: filter,
        order: order,
        onRefresh: refresh,
        onFilter: applyFilter,
        onOrder: (next) {
          if (scroll.hasClients) scroll.jumpTo(0);
          setState(() => order = next);
        },
      ),
    );
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!direct.isEmpty)
          SearchShortcuts(
            board: board,
            matches: direct,
            onTopic: widget.onVisitMatch!,
          ),
        if (showCommunity)
          CommunityHeader(
            key: ValueKey(('community', widget.topic, board.me!.id)),
            id: widget.topic!,
          ),
        if (!mobile) ...[controls, const Divider()],
        if (daily) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: ScenarioCard(showResults: viewing, onToggle: toggleDay),
          ),
        ],
        if (hasPeople || showReading || firstPerson != null)
          Padding(
            padding: EdgeInsets.fromLTRB(
              mobile ? 8 : 12,
              mobile ? 3 : 6,
              mobile ? 8 : 12,
              5,
            ),
            child: CommunityHighlights(
              key: ValueKey((dayId, showReading)),
              leading: [
                if (showReading) const ReadingShortcut(),
                if (firstPerson != null)
                  EncounterShortcut(memberId: firstPerson),
                if (daily && demo && !viewing) const DilemmaShortcut(),
              ],
            ),
          ),
        if (showComposer)
          _ComposerShortcut(
            avatar: board.me!.avatar,
            write: widget.write,
            draft: draft,
            coffee: !mobile && isHome && demo,
            explore: isHome && demo && !viewing,
          ),
        if (mobile) controls,
        if (!searching) const ReadingLanguageBar(),
        if (!widget.saved && mobile && !inlineTopics && direct.isEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 10, end: 6),
            child: topicStrip,
          ),
        if (counts.isNotEmpty)
          _CollectionBar(
            counts: counts,
            topic: selected,
            choose: chooseCollection,
            options: _UnreadFilter(
              active: onlyNew,
              count: unread!.length,
              onToggle: toggleUnread,
            ),
            grid: grid,
            onToggle: searching
                ? null
                : () {
                    if (scroll.hasClients) scroll.jumpTo(0);
                    setState(() => grid = !grid);
                  },
          ),
        if (onlyNew && counts.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 14, bottom: 6),
              child: InputChip(
                key: const ValueKey('saved-unread-clear'),
                label: Text(context.tr('ردود جديدة')),
                onDeleted: toggleUnread,
                deleteButtonTooltipMessage: context.tr('كل المحفوظات'),
              ),
            ),
          ),
        if (rows.isNotEmpty && (mobile || hasPeople || showComposer))
          const Divider(),
        if (rows.isEmpty) ...[
          const SizedBox(height: 16),
          _EmptyFeed(
            feed: widget,
            index: index,
            saved: saved,
            collection: selected,
            clearCollection: () => chooseCollection(null),
            clearFilter: filtered
                ? () => applyFilter(DiscussionFilter.all)
                : null,
            showRead: onlyNew ? toggleUnread : null,
          ),
        ],
      ],
    );
    return _FeedLayout(
      compact: mobile,
      rail: desktopRail,
      board: board,
      rows: rows,
      child: PageStorage(
        key: _viewportKey,
        bucket: _positions,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: _FeedReturn(
            scroll: scroll,
            scope: (
              widget.query,
              currentTopic,
              widget.followedTopics,
              filter,
              order,
              onlyNew,
              showGrid,
            ),
            rows: rows,
            child: _DiscussionList(
              header: header,
              rows: rows,
              grid: showGrid,
              board: board,
              feed: widget,
              scroll: scroll,
              previewReplies: isHome,
            ),
          ),
        ),
      ),
    );
  }
}
