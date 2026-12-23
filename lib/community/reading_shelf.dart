import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';
import '../topics/topics.dart';
import 'entry_card.dart';
import 'highlights.dart';
import 'post_artwork.dart';
import 'state.dart';

/// Only the current board supplies text or names. Route arguments never carry
/// a private snapshot. Hiding a post removes it from the open sheet as well.
List<Entry> _visibleShelf(WidgetRef ref) {
  final ids = ref.watch(readingTrailProvider);
  if (ids.isEmpty) return const [];
  final board = ref.watch(communityProvider).asData?.value;
  if (board?.me == null) return const [];
  return [
    for (final id in ids)
      if (board!.entries[id] case final post? when post.parent == null) post,
  ];
}

void _showReading(BuildContext context, WidgetRef ref) {
  final owner = ref.read(communityProvider).asData?.value.me?.id;
  if (owner == null || ref.read(readingTrailProvider).isEmpty) return;
  final repo = ref.read(repositoryProvider);
  showPageSheet<void>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 580),
    showDragHandle: true,
    builder: (_) => _ReadingSheet(owner: owner, repository: repo),
  );
}

class ReadingShortcut extends ConsumerWidget {
  const ReadingShortcut({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    void open() => _showReading(context, ref);
    return Semantics(
      key: const ValueKey('reading-open'),
      button: true,
      label: context.tr('كمّل القراءة'),
      excludeSemantics: true,
      onTap: open,
      child: HighlightPortrait(
        caption: context.tr('كمّل قراءة'),
        colors: [c.primary, c.tertiary, c.primary],
        illustration: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.primaryContainer,
          ),
          child: Center(
            child: Icon(
              Icons.history_rounded,
              size: 33,
              color: c.onPrimaryContainer,
            ),
          ),
        ),
        onTap: open,
      ),
    );
  }
}

/// The wide layout has room for an immediate return to the latest thread.
class ReadingRail extends ConsumerWidget {
  const ReadingRail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final post = _visibleShelf(ref).firstOrNull;
    if (post == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        child: Column(
          children: [
            TextButton(
              key: const ValueKey('reading-open'),
              onPressed: () => _showReading(context, ref),
              child: Row(
                children: [
                  Icon(Icons.history_rounded, size: 22),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr('كمّل القراءة'),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
            _ReadingRow(post: post, rail: true),
          ],
        ),
      ),
    );
  }
}

class _ReadingSheet extends ConsumerWidget {
  const _ReadingSheet({required this.owner, required this.repository});
  final String owner;
  final Object repository;

  bool _current(WidgetRef ref) =>
      ref.context.mounted &&
      identical(ref.read(repositoryProvider), repository) &&
      ref.read(communityProvider).asData?.value.me?.id == owner;

  Future<void> _clear(WidgetRef ref) async {
    final context = ref.context;
    if (!_current(ref)) return;
    final result = await showPageDialog<bool>(
      context: ref.context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('تمسح أماكن القراءة؟')),
        content: Text(tr('هتفضل نقاشاتك المحفوظة زي ما هي.')),
        actions: [
          TextButton(
            onPressed: () => closePage(dialog, false),
            child: Text(tr('إلغاء')),
          ),
          FilledButton(
            key: const ValueKey('reading-confirm-clear'),
            onPressed: () => closePage(dialog, true),
            child: Text(tr('امسح الكل')),
          ),
        ],
      ),
    );
    if (result == true &&
        context.mounted &&
        _current(ref) &&
        canOpenPage(context)) {
      ThreadPage.clearReading(ref);
      closePage(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current =
        identical(ref.watch(repositoryProvider), repository) &&
        ref.watch(communityProvider).asData?.value.me?.id == owner;
    final rows = current ? _visibleShelf(ref) : const <Entry>[];
    final c = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        key: const ValueKey('reading-sheet'),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .76,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Icon(Icons.history_rounded, color: c.primary, size: 26),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      context.tr('كمّل القراءة'),
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('reading-close'),
                    tooltip: context.tr('إغلاق'),
                    onPressed: () => closePage(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                primary: false,
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  if (rows.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Text(
                        context.tr('مفيش نقاشات تكمّلها دلوقتي.'),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else ...[
                    Text(
                      context.tr(
                        'ارجع لنفس الردّ اللي وقفت عنده في الجلسة دي.',
                      ),
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        height: 1.7,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final (index, post) in rows.indexed) ...[
                      if (index > 0) const Divider(height: 14),
                      _ReadingRow(
                        key: ValueKey('reading-row-${post.id}'),
                        post: post,
                        featured: index == 0,
                      ),
                    ],
                    const Divider(height: 20),
                    TextButton.icon(
                      key: const ValueKey('reading-clear'),
                      onPressed: () => _clear(ref),
                      icon: const Icon(Icons.delete_sweep_outlined),
                      label: Text(context.tr('امسح أماكن القراءة')),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadingRow extends ConsumerWidget {
  const _ReadingRow({
    super.key,
    required this.post,
    this.featured = false,
    this.rail = false,
  });
  final Entry post;
  final bool featured, rail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final author = ref.watch(
      communityProvider.select((b) => b.asData?.value.members[post.authorId]),
    );
    if (author == null) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final topic = topics[post.topic];
    final title = post.body.trim().split('\n').first;
    final small = MediaQuery.textScalerOf(context).scale(14) > 19;
    final art = CommunityArtwork(
      topic: post.topic,
      avatar: author.avatar,
      child: SizedBox(
        height: featured ? 96 : 62,
        width: featured ? double.infinity : 76,
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (topic != null)
          Text(
            topic.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: topicInk(context, topic),
            ),
          ),
        const SizedBox(height: 3),
        Text(
          title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16,
            height: 1.6,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            PersonaAvatar(index: author.avatar, size: 25),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                author.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
              ),
            ),
            Icon(Icons.arrow_forward_rounded, size: 20, color: c.primary),
          ],
        ),
      ],
    );
    final open = InkWell(
      key: ValueKey(
        rail ? 'reading-rail-${post.id}' : 'reading-resume-${post.id}',
      ),
      borderRadius: BorderRadius.circular(16),
      onTap: () => ThreadPage.resumeReading(context, post),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (featured) art,
          Padding(
            padding: EdgeInsets.all(featured ? 12 : 6),
            child: Row(
              children: [
                if (!featured && !rail && !small) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: art,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(child: details),
              ],
            ),
          ),
        ],
      ),
    );
    if (rail) return open;
    final remove = IconButton(
      key: ValueKey('reading-forget-${post.id}'),
      tooltip: context.tr('امسح مكان القراءة'),
      onPressed: () {
        if (canOpenPage(context)) ThreadPage.forgetReading(ref, post.id);
      },
      icon: const Icon(Icons.close_rounded, size: 20),
      style: featured
          ? IconButton.styleFrom(
              backgroundColor: c.surface,
              foregroundColor: c.onSurface,
            )
          : null,
    );
    if (!featured) {
      return Row(
        children: [
          Expanded(child: open),
          remove,
        ],
      );
    }
    return Material(
      color: c.surfaceContainerLow,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          open,
          PositionedDirectional(top: 4, start: 5, child: remove),
        ],
      ),
    );
  }
}
