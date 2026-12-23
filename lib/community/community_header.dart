import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/messages.dart';
import '../topics/topics.dart';
import 'actions.dart';
import 'following.dart';
import 'post_artwork.dart';
import 'state.dart';

/// Topic navigation uses the same visible snapshot and the same local
/// preferences as Explore. Counts never include blocked or unavailable posts.
class CommunityHeader extends ConsumerStatefulWidget {
  const CommunityHeader({super.key, required this.id});

  final String id;

  @override
  ConsumerState<CommunityHeader> createState() => _CommunityHeaderState();
}

class _CommunityHeaderState extends ConsumerState<CommunityHeader> {
  bool busy = false;

  Future<void> toggle(String owner, bool wasFollowing) async {
    if (busy ||
        !mounted ||
        ref.read(communityProvider).asData?.value.me?.id != owner) {
      return;
    }
    final next = Set.of(ref.read(followedProvider));
    if (next.contains(widget.id) != wasFollowing) return;
    if (wasFollowing) {
      next.remove(widget.id);
    } else {
      next.add(widget.id);
    }
    setState(() => busy = true);
    try {
      await tryAction(
        context,
        () => ref.read(followedProvider.notifier).save(next),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(communityProvider).asData?.value;
    final owner = board?.me?.id;
    final id = widget.id;
    final info = topics[id];
    if (board == null || owner == null || info == null) {
      return const SizedBox.shrink();
    }
    final isFollowing = ref.watch(
      followedProvider.select((set) => set.contains(id)),
    );
    int posts = 0, replies = 0;
    for (final thread in board.threads) {
      if (thread.topic != id) continue;
      posts++;
      replies += board.replies[thread.id]?.length ?? 0;
    }
    final local = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final description = switch (id) {
      'work' => context.tr('من أول مقابلة لتغيير المجال'),
      'relations' => context.tr('عن القرب والحدود بين الناس'),
      'mind' => context.tr('مساحة نحكي فيها عن اللي حاسّين بيه'),
      'money' => context.tr('اختياراتنا بين الصرف والتوفير'),
      _ => context.tr('حكايات من تفاصيل يومنا'),
    };
    final title = Text(
      info.label,
      key: ValueKey('community-name-$id'),
      style: const TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.bold,
        height: 1.5,
        color: Colors.white,
      ),
    );
    final follow = Tooltip(
      message: isFollowing
          ? context.tr('إلغاء متابعة مجتمع {0}', [info.label])
          : context.tr('متابعة مجتمع {0}', [info.label]),
      child: FilledButton.icon(
        key: ValueKey('community-follow-$id'),
        style: FilledButton.styleFrom(
          backgroundColor: isFollowing
              ? colors.primaryContainer
              : colors.primary,
          foregroundColor: isFollowing
              ? colors.onPrimaryContainer
              : colors.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 8),
          minimumSize: const Size(48, 48),
          shape: const StadiumBorder(),
        ),
        onPressed: busy ? null : () => toggle(owner, isFollowing),
        icon: busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                isFollowing ? Icons.check_rounded : Icons.add_rounded,
                size: 20,
              ),
        label: Text(
          isFollowing ? context.tr('بتتابعه') : context.tr('متابعة'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
    );
    final totals = Wrap(
      key: ValueKey('community-counts-$id'),
      spacing: 16,
      runSpacing: 6,
      children: [
        for (final (label, count) in [
          (context.tr('النقاشات'), posts),
          (context.tr('الردود'), replies),
        ])
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: local.formatDecimal(count),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                    fontSize: 16,
                  ),
                ),
                TextSpan(text: '  $label'),
              ],
            ),
            style: TextStyle(
              fontSize: 14,
              height: 1.55,
              color: colors.onSurfaceVariant,
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final big = MediaQuery.textScalerOf(context).scale(14) > 18;
        final wide = bounds.maxWidth >= 540;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RepaintBoundary(
              child: CommunityArtwork(
                topic: id,
                stacked: big && !wide,
                avatar: topics.keys.toList().indexOf(id),
                child: Container(
                  alignment: AlignmentDirectional.centerStart,
                  constraints: BoxConstraints(minHeight: wide ? 164 : 130),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color(0x00100b24),
                        Color(0x17100b24),
                        Color(0x95100b24),
                      ],
                      stops: [0, .32, 1],
                    ),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    big && !wide ? 16 : bounds.maxWidth * .34,
                    big && !wide ? 66 : 17,
                    wide ? 26 : 16,
                    18,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(info.icon, color: Colors.white, size: 24),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Semantics(header: true, child: title),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        description,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          height: 1.65,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child:
                  bounds.maxWidth <
                      23 * MediaQuery.textScalerOf(context).scale(14)
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [totals, const SizedBox(height: 10), follow],
                    )
                  : Row(
                      children: [
                        Expanded(child: totals),
                        const SizedBox(width: 10),
                        follow,
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}
