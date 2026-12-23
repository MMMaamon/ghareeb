part of 'network.dart';

/// The story is a window into an existing post or reply. No additional
/// feedback store, inbox, or public reaction counts are created here.
class _StoryInteractions extends ConsumerWidget {
  const _StoryInteractions({required this.entry, required this.hidden});
  final Entry entry;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final viewer = state.me?.id;
    final board = state.board;
    if (board == null || viewer == null) return const SizedBox.shrink();
    final id = entry.id;
    final own = viewer == entry.authorId;
    final target = entry.parent == null
        ? ContentRef.post(id)
        : ContentRef.reply(id);
    final selected = board.myImpacts[target.key];
    final c = Theme.of(context).colorScheme;

    bool current() {
      if (!canOpenPage(context) || !_readCommunity72(ref)) return false;
      final latest = ref.read(liveProvider);
      final turn = latest.board?.entries[id];
      return latest.me?.id == viewer &&
          !latest.busy &&
          turn != null &&
          turn.parent == entry.parent &&
          _readTurn(turn) == _readTurn(entry) &&
          _picksFor(latest, entry.authorId).any((pick) => pick.post == id);
    }

    Future<void> react(ImpactKind kind) async {
      if (own ||
          !current() ||
          ref.read(liveProvider).board?.myImpacts[target.key] != selected) {
        return;
      }
      await _act(context, ref, 'impact', {
        'post': id,
        'kind': selected == kind ? null : kind.name,
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!own) ...[
          Text(
            context.tr('التفاعل بيوصل لصاحب الكلام بس. الردّ بيظهر في النقاش.'),
            style: TextStyle(
              fontSize: 14,
              height: 1.65,
              color: c.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, space) {
              final usable =
                  space.maxWidth *
                  13 /
                  MediaQuery.textScalerOf(context).scale(13);
              final columns = usable >= 500
                  ? 5
                  : usable >= 288
                  ? 3
                  : usable >= 185
                  ? 2
                  : 1;
              final width = ((space.maxWidth - 6 * (columns - 1)) / columns)
                  .floorToDouble();
              return Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final kind in ImpactKind.values)
                    SizedBox(
                      width: width,
                      child: Semantics(
                        button: true,
                        selected: selected == kind,
                        child: Material(
                          color: selected == kind
                              ? c.primaryContainer
                              : c.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: selected == kind
                                  ? c.primary
                                  : c.outlineVariant.withValues(alpha: .55),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: ValueKey('story-react-$id-${kind.name}'),
                            onTap: state.busy ? null : () => react(kind),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 3,
                              ),
                              child: Column(
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      _ImpactPose(
                                        kind,
                                        size: 38,
                                        active: selected == kind,
                                      ),
                                      if (selected == kind)
                                        PositionedDirectional(
                                          end: -4,
                                          bottom: -3,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: c.primary,
                                            ),
                                            child: Icon(
                                              Icons.check_rounded,
                                              color: c.onPrimary,
                                              size: 16,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    kind.label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: selected == kind
                                          ? c.onPrimaryContainer
                                          : c.onSurface,
                                      height: 1.45,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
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
              );
            },
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            if (!own)
              FilledButton.icon(
                key: ValueKey('story-reply-$id'),
                onPressed: state.busy
                    ? null
                    : () {
                        if (current()) {
                          _composeLive(
                            context,
                            parent: entry.parent ?? id,
                            replyTo: entry.parent == null ? null : id,
                          );
                        }
                      },
                icon: const Icon(Icons.reply_rounded),
                label: Text(context.tr('ردّ')),
              ),
            if (!own && _canPassage(board, entry))
              OutlinedButton.icon(
                key: ValueKey('story-passage-$id'),
                onPressed: state.busy
                    ? null
                    : () {
                        if (current()) _replyToPassage(context, entry);
                      },
                icon: const Icon(Icons.format_quote_rounded, size: 20),
                label: Text(context.tr('ردّ على جملة')),
              ),
            FilledButton.tonal(
              key: ValueKey('story-thread-$id'),
              onPressed: state.busy
                  ? null
                  : () {
                      if (current()) _thread(context, id, hidden: hidden);
                    },
              child: Text(context.tr('افتح النقاش الأصلي')),
            ),
          ],
        ),
      ],
    );
  }
}
