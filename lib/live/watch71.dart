part of 'network.dart';

DateTime? _watchTime71(Object? raw) =>
    raw is String ? DateTime.tryParse(raw) : null;

Map<String, Json> _readWatch71(Community board, Object? raw) {
  if (raw is! Json || raw.isEmpty) return const {};
  final values = <String, Json>{};
  for (final record in raw.entries) {
    final binding = record.value;
    final answer = board.entries[record.key];
    if (binding is! Json ||
        binding['actor'] != board.me?.id ||
        answer == null ||
        answer.parent == null ||
        !_circleIndex(board).visible(record.key)) {
      continue;
    }
    final first = _watchTime71(binding['created_at']);
    final last = _watchTime71(binding['changed']);
    if (first == null ||
        last == null ||
        !first.isAfter(answer.created) ||
        last.isBefore(first) ||
        binding['muted'] is! bool) {
      continue;
    }
    values[record.key] = {
      'created_at': binding['created_at'],
      'changed': binding['changed'],
      'muted': binding['muted'],
    };
  }
  return Map.unmodifiable(values);
}

bool _branchBadge71(Map<String, Json> watches, Json event) {
  final binding = watches[event['branch']];
  final latest = _watchTime71(binding?['changed']);
  final received = _watchTime71(event['created_at']);
  return binding?['muted'] == false &&
      latest != null &&
      received != null &&
      received.isAfter(latest);
}

/// Re-check exact ancestry before rendering an activity from restored state.
/// The direct recipient already has a personal reply notification.
bool _validBranchEvent71(
  Community board,
  Map<String, Json> watches,
  Json event,
) {
  final target = board.entries[event['post']];
  final viewer = board.me?.id;
  if (viewer == null ||
      target == null ||
      target.replyTo == null ||
      target.authorId == viewer ||
      target.authorId != event['actor'] ||
      target.id != event['id'] ||
      target.created != _watchTime71(event['created_at']) ||
      board.entries[target.replyTo]?.authorId == viewer ||
      !_circleIndex(board).visible(target.id)) {
    return false;
  }
  final chain = _circleIndex(board);
  var parent = chain.contextFor(target);
  while (parent != null && parent.parent != null) {
    final since = _watchTime71(watches[parent.id]?['created_at']);
    if (since != null && target.created.isAfter(since)) {
      return parent.id == event['branch'];
    }
    parent = chain.contextFor(parent);
  }
  return false;
}

PopupMenuItem<String>? _branchWatchMenu71(
  BuildContext context,
  LiveState state,
  Entry entry,
) {
  final board = state.board;
  if (board == null ||
      entry.parent == null ||
      !_circleAnchorMatches(board, entry)) {
    return null;
  }
  final following = state.watch71.containsKey(entry.id);
  return PopupMenuItem<String>(
    value: 'watch71',
    key: ValueKey('watch71-${entry.id}'),
    child: Text(
      following
          ? context.tr('إلغاء متابعة الردّ')
          : context.tr('تابع الردّ ده'),
    ),
  );
}

Future<void> _branchWatchAction71(
  BuildContext context,
  WidgetRef ref,
  LiveState state,
  Entry entry, {
  bool? mute,
}) async {
  if (!context.mounted) return;
  final current = ref.read(liveProvider);
  final board = current.board;
  final old = state.watch71[entry.id];
  if (board == null ||
      current.busy ||
      current.offline ||
      state.me?.id != current.me?.id ||
      !_readCommunity72(ref) ||
      (ref.read(_playground) != null &&
          ref.read(_playground)?.world.viewer != current.me?.id) ||
      !_circleAnchorMatches(board, entry) ||
      current.watch71[entry.id]?['changed'] != old?['changed']) {
    return;
  }
  await _act(
    context,
    ref,
    'watch71',
    {
      'post': entry.id,
      'previous': old?['changed'],
      'enabled': mute ?? (old == null),
      if (mute != null) 'choice': 'mute',
    },
    success: mute != null
        ? null
        : old == null
        ? context.tr('هتلاقي تكملة الردّ ده في النشاط.')
        : context.tr('اتلغت متابعة الردّ.'),
  );
}

Future<void> _openWatched71(
  BuildContext context,
  WidgetRef ref,
  LiveState original,
  String branch, {
  String? target,
  required bool hidden,
}) async {
  if (!canOpenPage(context)) return;
  final fresh = await _latestCommunity72(context, ref, original.me?.id);
  if (!context.mounted || fresh == null) return;
  final item = original.board?.entries[target ?? branch];
  if (item == null ||
      fresh.board == null ||
      fresh.watch71[branch] == null ||
      fresh.watch71[branch]?['created_at'] !=
          original.watch71[branch]?['created_at'] ||
      !_circleAnchorMatches(fresh.board!, item) ||
      (target != null &&
          !fresh.activity.any(
            (r) =>
                r['kind'] == 'branch71' &&
                r['post'] == target &&
                r['branch'] == branch,
          ))) {
    notice(context, context.tr('المشاركة دي مبقتش متاحة.'));
    return;
  }
  await _thread(context, item.id, hidden: hidden);
}

class _WatchLink71 extends StatelessWidget {
  const _WatchLink71(this.owner);
  final String owner;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      key: const ValueKey('watch71-manage'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      tileColor: Theme.of(
        context,
      ).colorScheme.secondaryContainer.withValues(alpha: .45),
      leading: const SizedBox(
        width: 45,
        height: 36,
        child: CharacterScene.listen(),
      ),
      title: Text(context.tr('ردود بتابعها')),
      trailing: const Icon(Icons.arrow_forward_rounded),
      onTap: () {
        if (canOpenPage(context)) {
          pushPage<void>(
            context,
            (_) => _WatchedReplies71(owner),
            private: true,
          );
        }
      },
    ),
  );
}

class _WatchedReplies71 extends ConsumerWidget {
  const _WatchedReplies71(this.owner);
  final String owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final board = state.board;
    if (board == null ||
        state.me?.id != owner ||
        !_community72(ref) ||
        (ref.watch(_playground) != null &&
            ref.watch(_playground)?.world.viewer != owner)) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final c = Theme.of(context).colorScheme;
    final ids = state.watch71.keys.toList().reversed.toList();
    final locked = state.busy || state.offline;
    return Scaffold(
      key: const ValueKey('watch71-page'),
      appBar: AppBar(title: Text(context.tr('ردود بتابعها'))),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: ids.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Paper(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(
                          height: 60,
                          child: CharacterScene.listen(),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          ids.isEmpty
                              ? context.tr(
                                  'من قائمة أي ردّ اختار «تابع الردّ ده».',
                                )
                              : context.tr(
                                  'هنا بتتابع الكلام اللي اتبنى على ردّ محدّد. الكتم بيشيل علامة الجديد بس.',
                                ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(height: 1.7),
                        ),
                      ],
                    ),
                  );
                }
                final id = ids[i - 1];
                final item = board.entries[id]!;
                final before = _circleIndex(board).contextFor(item);
                final muted = state.watch71[id]?['muted'] == true;
                return Paper(
                  key: ValueKey('watch71-row-$id'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (before != null)
                        Text(
                          '«${before.body}»',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textDirection: contentDirection(before.body, null),
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            height: 1.62,
                          ),
                        ),
                      const SizedBox(height: 8),
                      _EntryWords(
                        item,
                        child: Text(
                          item.body,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          textDirection: contentDirection(item.body, null),
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.62,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilledButton.tonal(
                            key: ValueKey('watch71-open-$id'),
                            onPressed: () => _openWatched71(
                              context,
                              ref,
                              state,
                              id,
                              hidden: _nameless91(context),
                            ),
                            child: Text(context.tr('افتح النقاش كامل')),
                          ),
                          IconButton(
                            key: ValueKey('watch71-mute-$id'),
                            tooltip: muted
                                ? context.tr('شغّل تنبيهات الردّ')
                                : context.tr('اكتم تنبيهات الردّ'),
                            onPressed: locked
                                ? null
                                : () => _branchWatchAction71(
                                    context,
                                    ref,
                                    state,
                                    item,
                                    mute: !muted,
                                  ),
                            icon: Icon(
                              muted
                                  ? Icons.notifications_off_rounded
                                  : Icons.notifications_none_rounded,
                            ),
                          ),
                          TextButton(
                            key: ValueKey('watch71-stop-$id'),
                            onPressed: locked
                                ? null
                                : () => _branchWatchAction71(
                                    context,
                                    ref,
                                    state,
                                    item,
                                  ),
                            child: Text(context.tr('إلغاء متابعة الردّ')),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
