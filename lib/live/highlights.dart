part of 'network.dart';

List<StoryPick> _picksFor(LiveState state, String person) => state.picks
    .where(
      (p) =>
          p.author == person &&
          state.board?.entries[p.post]?.authorId == person,
    )
    .take(3)
    .toList(growable: false);

Future<void> _readStory(
  BuildContext context,
  String person, {
  required bool hidden,
  String? start,
}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  if (!_scopeCommunity72(scope)) return;
  final picks = _picksFor(scope.read(liveProvider), person);
  if (picks.isEmpty || (start != null && !picks.any((p) => p.post == start))) {
    return;
  }
  await pushPage<void>(
    context,
    (_) => _StoryReader(person: person, hidden: hidden, start: start),
    private: true,
  );
}

/// In the masked view artwork follows the topic, never the member's avatar.
Widget _lensScene(HighlightLens lens) => switch (lens) {
  HighlightLens.everyday => const CharacterScene.invite(),
  HighlightLens.support => const CharacterScene.repair(),
  HighlightLens.difference => const CharacterScene.listen(),
  HighlightLens.decision || HighlightLens.retry => ExcludeSemantics(
    child: FittedBox(
      fit: BoxFit.contain,
      child: CharacterPose(
        index: lens == HighlightLens.decision ? 1 : 0,
        size: 70,
        fallback: '',
      ),
    ),
  ),
};

class _StoryStrip extends StatelessWidget {
  const _StoryStrip({required this.state, required this.hidden});
  final LiveState state;
  final bool hidden;
  @override
  Widget build(BuildContext context) {
    final me = state.me!;
    final groups = <String, List<StoryPick>>{};
    final activity = <String, DateTime>{};
    for (final pick in state.picks) {
      (groups[pick.author] ??= []).add(pick);
      if (activity[pick.author] == null ||
          pick.created.isAfter(activity[pick.author]!)) {
        activity[pick.author] = pick.created;
      }
    }
    final others = groups.keys.where((id) => id != me.id).toList()
      ..sort((a, b) => activity[b]!.compareTo(activity[a]!));
    final ids = [me.id, ...others];
    final c = Theme.of(context).colorScheme;
    final caption = MediaQuery.textScalerOf(context).scale(13);
    final lines = caption > 15 ? 2 : 1;
    return Semantics(
      container: true,
      label: context.tr('حكايات الناس'),
      child: LayoutBuilder(
        builder: (context, box) {
          final desktop = box.maxWidth >= 540;
          final size = desktop ? 70.0 : 58.0;
          final heading = desktop ? math.min(box.maxWidth * 0.16, 110.0) : 0.0;
          final width = ((box.maxWidth - heading) / 5).clamp(76.0, 138.0);
          final height = size + caption * 1.6 * lines + 12;
          Widget tile(String id) {
            final self = id == me.id;
            final picks = groups[id] ?? const <StoryPick>[];
            final lens = picks.firstOrNull?.lens;
            final member = state.board!.members[id]!;
            final title = self
                ? context.tr('حكايتي')
                : hidden
                ? lens!.label
                : member.name;
            final accent = switch (lens) {
              HighlightLens.support => c.tertiary,
              HighlightLens.decision || HighlightLens.retry => c.secondary,
              _ => c.primary,
            };
            return SizedBox(
              width: width,
              child: InkWell(
                key: ValueKey(self ? 'story-self' : 'story-open-$id'),
                borderRadius: BorderRadius.circular(18),
                onTap: self
                    ? () => _managePicks(context)
                    : () => _readStory(context, id, hidden: hidden),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ExcludeSemantics(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: size,
                            height: size,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: SweepGradient(
                                colors: [accent, c.primary, c.tertiary, accent],
                              ),
                            ),
                            child: Container(
                              padding: EdgeInsets.all(!hidden || self ? 2 : 5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color.alphaBlend(
                                  accent.withValues(alpha: .1),
                                  c.surface,
                                ),
                                border: Border.all(color: c.surface, width: 2),
                              ),
                              child: !hidden || self
                                  ? PersonaAvatar(
                                      index: member.avatar,
                                      size: size - 9,
                                    )
                                  : _lensScene(lens!),
                            ),
                          ),
                          if (self)
                            PositionedDirectional(
                              end: -2,
                              bottom: -1,
                              child: Container(
                                width: 23,
                                height: 23,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: c.primary,
                                  border: Border.all(
                                    color: c.surface,
                                    width: 2,
                                  ),
                                ),
                                child: Icon(
                                  picks.isEmpty
                                      ? Icons.add
                                      : Icons.edit_outlined,
                                  color: c.onPrimary,
                                  size: 15,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      title,
                      maxLines: lines,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        height: 1.5,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: self ? c.primary : c.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return SizedBox(
            height: height,
            child: Row(
              children: [
                if (desktop)
                  SizedBox(
                    width: heading,
                    child: Text(
                      context.tr('حكايات'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        tile(ids.first),
                        _DailyTile67(
                          state: state,
                          hidden: hidden,
                          width: width,
                          size: size,
                        ),
                        for (final id in others) tile(id),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ProfileStory extends ConsumerWidget {
  const _ProfileStory({required this.person, required this.hidden});
  final String person;
  final bool hidden;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final mine = state.me?.id == person;
    final picks = _picksFor(state, person);
    if (!mine && picks.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FilledButton.tonal(
        key: ValueKey('profile-story-$person'),
        onPressed: mine
            ? () => _managePicks(context)
            : () => _readStory(context, person, hidden: hidden),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final p in picks)
              SizedBox(width: 34, height: 32, child: _lensScene(p.lens)),
            if (picks.isNotEmpty) const SizedBox(width: 8),
            Flexible(
              child: Text(
                mine ? context.tr('حكايتي') : context.tr('شوف حكايته'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
