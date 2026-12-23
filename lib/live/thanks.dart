part of 'network.dart';

/// Private acknowledgements belong to a single reaction, never the whole
/// discussion. The server replaces its ID when the reaction changes.
class _ThankAction extends ConsumerWidget {
  const _ThankAction({required this.event});
  final Json event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final viewer = state.me?.id;
    final id = event['id'];
    final actor = state.board?.members[event['actor']];
    final entry = state.board?.entries[event['post']];
    if (event['kind'] != 'impact' ||
        id is! String ||
        id.isEmpty ||
        viewer == null ||
        actor == null ||
        actor.id == viewer ||
        entry?.authorId != viewer ||
        event['thanked'] is! bool ||
        !ImpactKind.values.any((kind) => kind.name == event['effect'])) {
      return const SizedBox.shrink();
    }
    final sent = event['thanked'] == true;
    final c = Theme.of(context).colorScheme;

    Future<void> change() async {
      if (!context.mounted) return;
      final latest = ref.read(liveProvider);
      // Do not retarget a tap if a poll replaced the notification, the
      // reaction was withdrawn or the current account changed.
      if (latest.busy ||
          latest.offline ||
          latest.me?.id != viewer ||
          !latest.activity.contains(event)) {
        return;
      }
      await _act(context, ref, 'thank', {'impact': id, 'enabled': !sent});
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 10),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          if (sent)
            TextButton.icon(
              key: ValueKey('live-unthank-$id'),
              onPressed: state.busy || state.offline ? null : change,
              icon: const Icon(Icons.undo_rounded, size: 19),
              label: Text(context.tr('إلغاء الشكر')),
            )
          else
            FilledButton.tonalIcon(
              key: ValueKey('live-thank-$id'),
              onPressed: state.busy || state.offline ? null : change,
              icon: const ExpressionFace(Expression.thanks, size: 32),
              label: Text(context.tr('ابعث شكر')),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                sent ? Icons.check_circle_outline : Icons.lock_outline_rounded,
                size: 16,
                color: sent ? c.primary : c.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  sent
                      ? context.tr('شكرت {0} على التفاعل.', [actor.name])
                      : context.tr('الشكر بينك وبين {0} بس.', [actor.name]),
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.6,
                    color: sent ? c.primary : c.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
