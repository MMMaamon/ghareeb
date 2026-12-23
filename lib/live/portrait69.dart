part of 'network.dart';

/// Exclude whole threads, not just the selected comment. A different reply
/// on a pinned conversation does not count as an independent example.
List<_PortraitExample> _otherConversations69(
  List<_PortraitExample> rows,
  List<_Spotlight> reel,
  List<StoryPick> picks,
  Community board,
) {
  final used = <String>{
    for (final item in reel) item.own.parent ?? item.own.id,
    for (final pick in picks)
      if (board.entries[pick.post] case final entry?) entry.parent ?? entry.id,
  };
  final result = <_PortraitExample>[];
  // Show one authored response per thread, preferring conversations where
  // the other speaker answered, then other responses and original posts.
  final ordered = [
    for (final row in rows)
      if (row.own.parent != null && row.after != null) row,
    for (final row in rows)
      if (row.own.parent != null && row.after == null) row,
    for (final row in rows)
      if (row.own.parent == null) row,
  ];
  for (final row in ordered) {
    if (used.add(row.own.parent ?? row.own.id)) result.add(row);
  }
  return result;
}

/// A profile follow refers to the same contribution the reader has in front
/// of them. The shared confirmation also rechecks the viewer, target and
/// mutual status and explains the notification before anything is sent.
class _PortraitFollow69 extends ConsumerWidget {
  const _PortraitFollow69(this.entry, {required this.hidden});
  final Entry entry;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final viewer = state.me?.id;
    final board = state.board;
    if (viewer == null ||
        board == null ||
        viewer == entry.authorId ||
        !_community72(ref) ||
        !_circleAnchorMatches(board, entry)) {
      return const SizedBox.shrink();
    }
    final following = state.following.contains(entry.authorId);
    final c = Theme.of(context).colorScheme;
    return FilledButton.icon(
      key: ValueKey('portrait-follow69-${entry.authorId}'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        backgroundColor: following ? c.primaryContainer : c.primary,
        foregroundColor: following ? c.onPrimaryContainer : c.onPrimary,
      ),
      icon: Icon(following ? Icons.done_rounded : Icons.add_rounded, size: 19),
      label: Text(
        following ? context.tr('بتابع الشخصية دي') : context.tr('تابع مواقفه'),
        textAlign: TextAlign.center,
      ),
      onPressed: state.busy || state.offline
          ? null
          : () => _changeCircleFollow(
              context,
              ref,
              entry,
              hidden: hidden,
              viewer: viewer,
              following: following,
            ),
    );
  }
}

/// Use literal descriptions of the evidence. A statement that someone
/// repaired a situation belongs to the writer, not to the platform.
class _PortraitCaption69 extends StatelessWidget {
  const _PortraitCaption69(this.section);
  final _PortraitSection section;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final label = switch (section) {
      _PortraitSection.stories => context.tr('من نقاشات تانية'),
      _PortraitSection.support => context.tr('كلمة سند أو سؤال للاطمئنان'),
      _PortraitSection.repair => context.tr('إيه اللي حصل بعد الغلط؟'),
      _PortraitSection.impact => context.tr('إيه اللي فرّق مع الناس؟'),
      _PortraitSection.changes => context.tr('إيه اللي غيّر رأيه؟'),
      _PortraitSection.conflict => context.tr('وقت الاختلاف'),
      _PortraitSection.people => context.tr('مع الناس'),
      _PortraitSection.together => context.tr('بينكم'),
    };
    final scene = switch (section) {
      _PortraitSection.support ||
      _PortraitSection.repair => const CharacterScene.repair(),
      _PortraitSection.impact ||
      _PortraitSection.changes => const CharacterScene.listen(),
      _ => const CharacterScene.invite(),
    };
    return Padding(
      key: ValueKey('portrait-caption69-${section.name}'),
      padding: const EdgeInsetsDirectional.fromSTEB(4, 9, 4, 2),
      child: Row(
        children: [
          SizedBox(width: 44, height: 32, child: scene),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: c.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}

/// A host may explicitly pin the reply that helped them. Show the current
/// pin alongside other publicly confirmed results; never count private taps.
List<_PortraitExample> _withPins69(
  LiveState state,
  String person,
  List<_PortraitExample> impact,
) {
  final board = state.board;
  if (board == null || state.post69.isEmpty) return impact;
  final seen = {for (final row in impact) row.own.id};
  final added = <_PortraitExample>[];
  for (final root in state.post69.keys) {
    final e = board.entries[_pin69(state, root)];
    if (e == null || e.authorId != person || !seen.add(e.id)) continue;
    final before = _circleIndex(board).contextFor(e);
    if (before != null) added.add(_PortraitExample(e, before: before));
  }
  if (added.isEmpty) return impact;
  return [...impact, ...added]..sort((a, b) => _byNewest(a.own, b.own));
}
