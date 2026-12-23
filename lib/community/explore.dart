import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../topics/topics.dart';
import 'entry_card.dart';
import 'encounter_shortcut.dart';
import 'following.dart';
import 'post_artwork.dart';
import 'state.dart';

part 'explore_navigation.dart';
part 'explore_topics.dart';
part 'explore_lists.dart';

/// Only the board's current visible roots and replies participate. The
/// carousel stores a scroll position, never a copy of a discussion.
class ExploreView extends ConsumerWidget {
  const ExploreView({
    super.key,
    required this.onTopic,
    required this.onManage,
    required this.onSearch,
  });
  final ValueChanged<String> onTopic;
  final VoidCallback onManage, onSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(communityProvider);
    final board = snapshot.asData?.value;
    final ready = board != null && board.me != null;
    return Column(
      children: [
        SizedBox(
          height: kToolbarHeight + MediaQuery.paddingOf(context).top,
          child: AppBar(
            leading: const BackButton(),
            title: Text(context.tr('اكتشف')),
            actions: [
              IconButton(
                key: const ValueKey('explore-search'),
                tooltip: context.tr('ابحث في النقاشات'),
                icon: const Icon(Icons.search_rounded),
                onPressed: ready ? onSearch : null,
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        Expanded(
          child: SafeArea(
            top: false,
            child: !ready
                ? Center(
                    child: snapshot.isLoading
                        ? const CircularProgressIndicator()
                        : Text(context.tr('النقاشات مش متاحة حاليًا.')),
                  )
                : _ExploreContent(
                    key: ValueKey(board.me!.id),
                    board: board,
                    followed: ref.watch(followedProvider),
                    onTopic: onTopic,
                    onManage: onManage,
                  ),
          ),
        ),
      ],
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.board, required this.communities});
  final Community board;
  final Widget communities;

  @override
  Widget build(BuildContext context) {
    final active = <Entry>[];
    for (final root in board.threads) {
      if (board.replies[root.id]?.isNotEmpty ?? false) active.add(root);
    }
    DateTime latest(Entry post) => board.replies[post.id]!.last.created;
    active.sort((a, b) {
      final order = latest(b).compareTo(latest(a));
      return order == 0 ? a.id.compareTo(b.id) : order;
    });
    final featured = active.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (active.isNotEmpty) ...[
          const ExploreEncounters(),
          const ConversationShortcut(),
          _ActiveDiscussions(board: board, posts: featured),
          const SizedBox(height: 16),
        ],
        communities,
        _MoreDiscussions(
          board: board,
          featured: {for (final item in featured) item.id},
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, {this.action});
  final String title;
  final Widget? action;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 20,
                height: 1.5,
              ),
            ),
          ),
        ),
        if (action != null) action!,
      ],
    ),
  );
}

class _ActiveDiscussions extends StatefulWidget {
  const _ActiveDiscussions({required this.board, required this.posts});
  final Community board;
  final List<Entry> posts;
  @override
  State<_ActiveDiscussions> createState() => _ActiveDiscussionsState();
}

class _ActiveDiscussionsState extends State<_ActiveDiscussions> {
  final scroll = ScrollController();
  static const gap = 12.0;

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void step(double distance) {
    if (!scroll.hasClients) return;
    final p = scroll.position;
    final target = (p.pixels + distance)
        .clamp(0.0, p.maxScrollExtent)
        .toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(target);
    } else {
      scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final count = widget.posts.length;
      final max = box.maxWidth;
      final visible =
          (max >= 900
                  ? 3
                  : max >= 620
                  ? 2
                  : 1)
              .clamp(1, count);
      final paging = visible < count;
      final width =
          (max - gap * (visible - 1) - (paging && max > 300 ? 28 : 0)) /
          visible;
      return Column(
        children: [
          _Heading(
            context.tr('نقاشات نشطة'),
            action: paging
                ? ListenableBuilder(
                    listenable: scroll,
                    builder: (context, _) {
                      final ready =
                          scroll.hasClients &&
                          scroll.position.hasContentDimensions;
                      final previous =
                          ready && scroll.position.extentBefore > 1;
                      final next = !ready || scroll.position.extentAfter > 1;
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: const ValueKey('explore-previous'),
                            tooltip: context.tr('النقاش السابق'),
                            onPressed: previous
                                ? () => step(-width - gap)
                                : null,
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 21,
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('explore-next'),
                            tooltip: context.tr('النقاش التالي'),
                            onPressed: next ? () => step(width + gap) : null,
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 21,
                            ),
                          ),
                        ],
                      );
                    },
                  )
                : null,
          ),
          const SizedBox(height: 8),
          // Restoring a carousel offset and changing its width can both
          // change arrow availability without emitting a scroll event.
          NotificationListener<ScrollMetricsNotification>(
            onNotification: (event) {
              if (mounted && event.metrics.axis == Axis.horizontal) {
                setState(() {});
              }
              return false;
            },
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(
                context,
              ).copyWith(scrollbars: false),
              child: SingleChildScrollView(
                key: const PageStorageKey('active-discussions'),
                scrollDirection: Axis.horizontal,
                controller: scroll,
                child: Row(
                  spacing: gap,
                  children: [
                    for (final post in widget.posts)
                      _DiscussionBanner(
                        key: ValueKey('explore-entry-${post.id}'),
                        post: post,
                        width: width,
                        author: widget.board.members[post.authorId]!,
                        count: widget.board.replies[post.id]!.length,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

void _openDiscussion(BuildContext context, WidgetRef ref, Entry post) {
  final visible = ref.read(communityProvider).asData?.value;
  final current = visible?.entries[post.id];
  if (visible?.me == null ||
      current == null ||
      current.authorId != post.authorId) {
    return;
  }
  ThreadPage.openEntry(context, current);
}

class _DiscussionBanner extends ConsumerWidget {
  const _DiscussionBanner({
    super.key,
    required this.post,
    required this.author,
    required this.count,
    required this.width,
  });
  final Entry post;
  final Member author;
  final int count;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final title = post.body.split('\n').first;
    final topic = topics[post.topic];
    final scale = MediaQuery.textScalerOf(context);
    final digits = MaterialLocalizations.of(context).formatDecimal(count);
    void open() => _openDiscussion(context, ref, post);

    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        excludeSemantics: true,
        onTap: open,
        label: context.tr('{0}، {1}، {2}، الردود {3}', [
          title,
          author.name,
          topic?.label ?? '',
          digits,
        ]),
        child: Material(
          color: c.surface,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CommunityArtwork(
                    topic: post.topic,
                    avatar: author.avatar,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(width * .30, 15, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              if (topic != null) ...[
                                Icon(topic.icon, color: Colors.white, size: 17),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    topic.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 9),
                          SizedBox(
                            height: scale.scale(18) * 4.6 + 4,
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                title,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  height: 1.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        PersonaAvatar(index: author.avatar, size: 34),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            author.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(
                          Icons.mode_comment_outlined,
                          color: c.onSurfaceVariant,
                          size: 17,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          digits,
                          style: TextStyle(
                            fontSize: 14,
                            color: c.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(onTap: open),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
