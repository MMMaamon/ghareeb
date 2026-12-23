part of 'network.dart';

class _OutcomeStory {
  const _OutcomeStory(this.root, this.source, this.update);
  final Entry root, update;
  final Entry? source;

  bool matches(String query) =>
      query.isEmpty ||
      [
        root,
        source,
        update,
      ].whereType<Entry>().any((e) => e.body.toLowerCase().contains(query));
}

// Use only the current visible snapshot, never a cached attribution. In
// particular a deleted suggestion cannot be replaced by a nearby reply.
List<_OutcomeStory> _outcomes(Community board) {
  final stories = <_OutcomeStory>[];
  for (final update in board.entries.values) {
    if (update.outcome == null) continue;
    final root = board.entries[update.parent];
    if (root == null ||
        root.parent != null ||
        root.authorId != update.authorId ||
        root.topic != update.topic ||
        update.created.isBefore(root.created)) {
      continue;
    }
    final ref = board.entries[update.replyTo];
    final linked =
        !update.replyTargetUnavailable &&
        ref != null &&
        ref.parent == root.id &&
        ref.kind == 'reply' &&
        ref.topic == root.topic &&
        ref.authorId != root.authorId &&
        !ref.replyTargetUnavailable &&
        update.created.isAfter(ref.created) &&
        !ref.created.isBefore(root.created);
    stories.add(_OutcomeStory(root, linked ? ref : null, update));
  }
  return stories..sort((a, b) {
    final order = b.update.created.compareTo(a.update.created);
    return order == 0 ? b.update.id.compareTo(a.update.id) : order;
  });
}

class _OutcomeLabel extends StatelessWidget {
  const _OutcomeLabel(this.value);
  final Outcome value;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(
          switch (value) {
            Outcome.tried => Icons.tips_and_updates_outlined,
            Outcome.repaired => Icons.volunteer_activism_outlined,
            Outcome.changed => Icons.alt_route_rounded,
          },
          size: 19,
          color: c.primary,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            value.label,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: c.primary,
              height: 1.6,
            ),
          ),
        ),
      ],
    );
  }
}

class _OutcomePanel extends StatelessWidget {
  const _OutcomePanel(this.entry, this.hidden, {this.compact = false});
  final Entry entry;
  final bool hidden, compact;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final shape = BorderRadius.circular(16);
    return Material(
      borderRadius: shape,
      color: Color.alphaBlend(c.primary.withValues(alpha: .085), c.surface),
      child: InkWell(
        key: ValueKey(
          compact ? 'live-latest-${entry.id}' : 'live-outcome-open-${entry.id}',
        ),
        borderRadius: shape,
        onTap: () => _thread(context, entry.id, hidden: hidden),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                compact
                    ? context.tr('آخر تحديث لصاحب الموقف')
                    : context.tr('تحديث من صاحب الموقف'),
                style: TextStyle(
                  color: c.onSurfaceVariant,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 3),
              _OutcomeLabel(entry.outcome!),
              const SizedBox(height: 4),
              _EntryWords(
                entry,
                child: Text(
                  entry.body,
                  textDirection: contentDirection(entry.body, null),
                  maxLines: compact ? 3 : 8,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, height: 1.65),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      context.tr('اقرأ التحديث في النقاش'),
                      style: TextStyle(
                        color: c.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.arrow_forward_rounded, size: 18, color: c.primary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutcomeCard extends ConsumerWidget {
  const _OutcomeCard({
    super.key,
    required this.story,
    required this.hidden,
    this.showAuthor = true,
  });
  final _OutcomeStory story;
  final bool hidden, showAuthor;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final root = story.root, update = story.update;
    final watching = state.watched.contains(root.id);
    final c = Theme.of(context).colorScheme;
    Widget contextLine(Entry entry, String label) => InkWell(
      key: ValueKey('live-outcome-context-${entry.id}'),
      onTap: () => _thread(context, entry.id, hidden: hidden),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 6, end: 10),
              child: Icon(
                entry.parent == null
                    ? Icons.radio_button_unchecked
                    : Icons.subdirectory_arrow_right_rounded,
                color: c.primary,
                size: 15,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: c.onSurfaceVariant,
                      height: 1.6,
                    ),
                  ),
                  _EntryWords(
                    entry,
                    child: Text(
                      entry.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textDirection: contentDirection(entry.body, null),
                      style: const TextStyle(fontSize: 16, height: 1.65),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: showAuthor
                      ? _MemberBar(
                          memberId: root.authorId,
                          time: update.created,
                          fromEntry: update,
                          hidden: hidden,
                        )
                      : Text(
                          _age(context, update.created),
                          style: TextStyle(color: c.onSurfaceVariant),
                        ),
                ),
                IconButton(
                  key: ValueKey('live-outcome-watch-${root.id}'),
                  tooltip: watching
                      ? context.tr('إلغاء متابعة النقاش')
                      : context.tr('تابع تطوّر الموقف'),
                  icon: Icon(
                    watching
                        ? Icons.notifications_active_rounded
                        : Icons.notification_add_outlined,
                    color: c.primary,
                  ),
                  onPressed: state.busy
                      ? null
                      : () {
                          final current = ref.read(liveProvider);
                          if (!canOpenPage(context) ||
                              current.busy ||
                              current.me?.id != state.me?.id ||
                              current.board?.entries[root.id]?.authorId !=
                                  root.authorId ||
                              current.board?.entries[update.id]?.parent !=
                                  root.id ||
                              current.watched.contains(root.id) != watching) {
                            return;
                          }
                          _act(
                            context,
                            ref,
                            'watch',
                            {'post': root.id, 'enabled': !watching},
                            success: watching
                                ? null
                                : context.tr(
                                    'هتلاقي الردود الجديدة في «النشاط».',
                                  ),
                          );
                        },
                ),
              ],
            ),
            contextLine(root, context.tr('الموقف في البداية')),
            if (story.source case final source?)
              Tooltip(
                message: context.tr('شوف الردّ الأصلي'),
                child: contextLine(
                  source,
                  context.tr('ردّ اختاره صاحب الموقف'),
                ),
              )
            else if (update.replyTo != null || update.replyTargetUnavailable)
              Text(
                context.tr('الردّ اللي اختاره مبقاش متاح.'),
                style: TextStyle(color: c.onSurfaceVariant),
              ),
            const SizedBox(height: 7),
            _OutcomePanel(update, hidden),
            const SizedBox(height: 4),
            _EntryActions(entryId: update.id, inThread: true, hidden: hidden),
            _QuickReplies(
              root: root,
              turn: update,
              hidden: hidden,
              onlyTurn: true,
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _pickMyStory(BuildContext context, WidgetRef ref) async {
  final viewer = ref.read(liveProvider).me?.id;
  if (viewer == null) return;
  final id = await showPageSheet<String>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 620),
    builder: (_) => Consumer(
      builder: (ctx, watch, _) {
        final state = watch.watch(liveProvider);
        final mine = state.me?.id == viewer
            ? state.board?.threads.where((e) => e.authorId == viewer).toList()
            : null;
        if (mine == null || mine.isEmpty) {
          return SafeArea(child: ListTile(title: Text(ctx.tr('مفيش نتائج'))));
        }
        return SafeArea(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: mine.length + 1,
            itemBuilder: (ctx, i) {
              if (i == 0) {
                return ListTile(
                  title: Text(
                    ctx.tr('اختار من مواقفك'),
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  subtitle: Text(ctx.tr('تقدر تضيف تحديث من أي موقف نشرته.')),
                );
              }
              final e = mine[i - 1];
              return ListTile(
                key: ValueKey('live-pick-${e.id}'),
                title: Text(
                  e.body,
                  textDirection: contentDirection(e.body, null),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${topics[e.topic]!.label} · ${_age(ctx, e.created)}',
                ),
                trailing: const Icon(Icons.arrow_forward_rounded),
                onTap: () => closePage(ctx, e.id),
              );
            },
          ),
        );
      },
    ),
  );
  if (id == null || !context.mounted) return;
  final fresh = ref.read(liveProvider);
  final root = fresh.board?.entries[id];
  if (fresh.me?.id != viewer ||
      root == null ||
      root.parent != null ||
      root.authorId != viewer) {
    return;
  }
  await _composeLive(context, parent: id, outcome: true);
}
