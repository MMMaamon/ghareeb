part of 'entry_card.dart';

/// Inbox items are newest first. Read a single conversation chronologically,
/// independent of how its replies are currently sorted on screen.
typedef _Pending = ({String id, String author, int count});

_Pending? _nextPending(
  List<ReplyActivity> activity,
  Set<String> read,
  String thread,
) {
  Entry? oldest;
  var count = 0;
  for (final row in activity) {
    if (row.thread.id != thread || read.contains(row.reply.id)) continue;
    oldest = row.reply;
    count++;
  }
  if (oldest == null) return null;
  return (id: oldest.id, author: oldest.authorId, count: count);
}

/// Explicit navigation only. Reading a preview or entering the discussion
/// through another control leaves the inbox untouched.
class _UnreadJump extends ConsumerWidget {
  const _UnreadJump({
    required this.scope,
    required this.visit,
    this.inline = false,
  });
  final _ThreadScope scope;
  final ValueChanged<Entry> visit;
  final bool inline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(readRepliesProvider);
    final pending = ref.watch(
      activityProvider.select((rows) => _nextPending(rows, read, scope.id)),
    );
    if (pending == null) return const SizedBox.shrink();

    void open() {
      if (!context.mounted || !canOpenPage(context)) return;
      final reply = scope.read(ref)?.entries[pending.id];
      if (reply == null ||
          reply.parent != scope.id ||
          reply.authorId != pending.author) {
        return;
      }
      final current = _nextPending(
        ref.read(activityProvider),
        ref.read(readRepliesProvider),
        scope.id,
      );
      if (current?.id != reply.id) return;
      final receipts = ref.read(readRepliesProvider.notifier);
      final page = Scaffold.of(context).context;
      visit(reply);
      unawaited(tryAction(page, () => receipts.mark([reply.id])));
    }

    final count = MaterialLocalizations.of(
      context,
    ).formatDecimal(pending.count);
    final label = context.tr('افتح أول ردّ غير مقروء، المتبقي {0}', [count]);
    final colors = Theme.of(context).colorScheme;
    final icon = Badge.count(
      count: pending.count,
      maxCount: 99,
      backgroundColor: colors.primary,
      textColor: colors.onPrimary,
      child: const Icon(Icons.mark_unread_chat_alt_outlined, size: 21),
    );
    final key = ValueKey(
      inline ? 'inline-unread-${scope.id}' : 'thread-unread',
    );
    if (MediaQuery.sizeOf(context).width < 620 ||
        MediaQuery.textScalerOf(context).scale(16) >= 22) {
      return IconButton(
        key: key,
        tooltip: label,
        onPressed: open,
        icon: icon,
        color: colors.primary,
      );
    }
    return Tooltip(
      message: label,
      child: TextButton.icon(
        key: key,
        onPressed: open,
        icon: icon,
        label: Text(context.tr('غير المقروء')),
      ),
    );
  }
}
