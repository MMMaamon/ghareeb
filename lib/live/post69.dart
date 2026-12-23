part of 'network.dart';

/// Surface one contribution from each of several voices before continuing
/// with the rest of the conversation. All children keep their exact quote.
/// Only public events attached to that reply can influence its placement.
List<Entry> _distinctReplies69(_LiveDiscussion view, String? pin) {
  final readable = _circleIndex(view.board);
  final selected = <String, Entry>{};
  final candidates = view.turns.where(
    (e) => e.authorId != view.root.authorId && readable.visible(e.id),
  );
  void take(Entry e) {
    if (selected.length < 4) selected.putIfAbsent(e.authorId, () => e);
  }

  for (final e in candidates) {
    if (e.id == pin) take(e);
  }
  for (final e in candidates) {
    if (view.effects.byTarget[e.id]?.isNotEmpty == true ||
        view.children[e.id]?.any(
              (child) =>
                  child.authorId == view.root.authorId &&
                  view.updateIds.contains(child.id),
            ) ==
            true) {
      take(e);
    }
  }
  for (final e in candidates) {
    if (e.replyTo == null) take(e);
  }
  for (final e in candidates) {
    take(e);
    if (selected.length == 4) break;
  }
  return selected.values.toList(growable: false);
}

String? _pin69(LiveState s, String root) {
  final id = s.post69[root];
  final board = s.board;
  final reply = board?.entries[id];
  if (board == null ||
      id is! String ||
      reply == null ||
      reply.parent != root ||
      board.entries[root]?.authorId == reply.authorId ||
      !_circleIndex(board).visible(id)) {
    return null;
  }
  return id;
}

bool _canPin69(LiveState s, Entry reply) {
  final b = s.board;
  return b != null &&
      b.me != null &&
      reply.kind == 'reply' &&
      b.me!.id != reply.authorId &&
      reply.parent != null &&
      b.entries[reply.parent]?.authorId == b.me!.id &&
      _circleAnchorMatches(b, reply);
}

Future<void> _chooseReply69(
  BuildContext context,
  WidgetRef ref,
  Entry reply,
) async {
  final before = ref.read(liveProvider);
  final root = reply.parent;
  if (root == null ||
      !_readCommunity72(ref) ||
      before.busy ||
      before.offline ||
      !_canPin69(before, reply)) {
    return;
  }
  final previous = _pin69(before, root);
  final remove = previous == reply.id;
  if (!remove) {
    final yes = await _confirmAction(
      context,
      context.tr('تثبيت ردّ ساعدني'),
      previous == null
          ? context.tr('هيظهر في أول النقاش إن الردّ ده ساعدك.')
          : context.tr(
              'الردّ ده هياخد مكان الردّ المثبّت. الاتنين هيفضلوا في النقاش.',
            ),
      context.tr('تثبيت'),
    );
    if (!context.mounted || !yes) return;
  }
  if (!context.mounted) return;
  final latest = ref.read(liveProvider);
  if (latest.busy ||
      latest.offline ||
      latest.me?.id != before.me?.id ||
      !_readCommunity72(ref) ||
      !_canPin69(latest, reply) ||
      _pin69(latest, root) != previous) {
    return;
  }
  await _act(
    context,
    ref,
    'post69',
    {'root': root, 'reply': reply.id, 'enabled': !remove, 'previous': previous},
    success: remove
        ? context.tr('اتشال التثبيت')
        : context.tr('الردّ اتثبّت في أول النقاش'),
  );
}

class _ReplyOrder69 extends StatelessWidget {
  const _ReplyOrder69({required this.diverse, required this.onChange});
  final bool diverse;
  final ValueChanged<bool> onChange;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget choice(bool picked, String title) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: TextButton(
          key: ValueKey(picked ? 'different69' : 'by-time69'),
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.standard,
            minimumSize: const Size(48, 44),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            foregroundColor: picked == diverse ? c.primary : c.onSurfaceVariant,
            backgroundColor: picked == diverse ? c.surface : null,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => onChange(picked),
          child: Semantics(
            selected: picked == diverse,
            child: Text(title, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: Color.alphaBlend(c.primary.withValues(alpha: .09), c.surface),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          choice(true, context.tr('ردود متنوّعة')),
          choice(false, context.tr('بالترتيب الزمني')),
        ],
      ),
    );
  }
}

class _PinBadge69 extends StatelessWidget {
  const _PinBadge69(this.entry);
  final String entry;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: ValueKey('pinned69-$entry'),
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: c.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.push_pin_rounded, size: 19, color: c.onSecondaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.tr('صاحب الموقف ثبّت الردّ ده لأنه ساعده'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: c.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
