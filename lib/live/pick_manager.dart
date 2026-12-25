part of 'network.dart';

Future<void> _managePicks(BuildContext context) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  if (!_scopeCommunity72(scope)) return;
  final owner = scope.read(liveProvider).me?.id;
  if (owner == null) return;
  await pushPage<void>(context, (_) => _PickManager(owner), private: true);
}

class _PickManager extends ConsumerWidget {
  const _PickManager(this.owner);
  final String owner;

  Future<void> _choose(BuildContext context, WidgetRef ref) async {
    if (!canOpenPage(context)) return;
    final choice = await showPageSheet<_PickDraft>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => _PickChooser(owner),
    );
    if (!context.mounted || choice == null) return;
    final s = ref.read(liveProvider);
    final id = choice.source.id;
    final entry = s.board?.entries[id];
    if (entry == null || owner != s.me?.id || _pickDraft(s, id) != choice) {
      notice(context, context.tr('المشاركة مبقتش متاحة.'));
      return;
    }
    await _editPick(context, entry);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final board = s.board;
    if (!_community72(ref) || board == null || s.me?.id != owner) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final c = Theme.of(context).colorScheme;
    final picks = _picksFor(s, owner);
    final ids = picks.map((p) => p.post).toList();
    final available = s.pickSources.any((id) => !ids.contains(id));
    final busy = s.busy || s.offline;
    bool valid() {
      if (!canOpenPage(context) || !_readCommunity72(ref)) return false;
      final now = ref.read(liveProvider);
      if (now.busy || now.offline || now.me?.id != owner) return false;
      final current = _picksFor(now, owner);
      if (current.length != picks.length) return false;
      for (var i = 0; i < current.length; i++) {
        final a = current[i], p = picks[i];
        if (a.post != p.post || a.note != p.note || a.lens != p.lens) {
          return false;
        }
      }
      return true;
    }

    Future<void> move(int i, int to) async {
      if (!valid()) return;
      final order = ids.toList();
      order.insert(to, order.removeAt(i));
      await _act(context, ref, 'orderPicks', {'posts': order});
    }

    Widget item(int i) {
      final p = picks[i];
      final id = p.post;
      final entry = board.entries[id];
      if (entry == null) return const SizedBox.shrink();
      return Padding(
        key: ValueKey('story-item-$id'),
        padding: const EdgeInsets.only(top: 12),
        child: Paper(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                key: ValueKey('story-view-$id'),
                onTap: () => _readStory(
                  context,
                  owner,
                  hidden: _nameless91(context),
                  start: id,
                ),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 48,
                            height: 38,
                            child: _lensScene(p.lens),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              p.lens.label,
                              style: TextStyle(
                                color: c.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: c.primary),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        entry.body,
                        textDirection: contentDirection(entry.body, null),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, height: 1.6),
                      ),
                      if (p.note.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text(
                          p.note,
                          textDirection: contentDirection(p.note, null),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.tertiary,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const Divider(height: 16),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(
                    key: ValueKey('story-edit-$id'),
                    onPressed: busy
                        ? null
                        : () {
                            if (valid()) _editPick(context, entry);
                          },
                    child: Text(context.tr('تعديل')),
                  ),
                  IconButton(
                    key: ValueKey('story-up-$id'),
                    tooltip: context.tr('لفوق'),
                    onPressed: busy || i == 0 ? null : () => move(i, i - 1),
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                  IconButton(
                    key: ValueKey('story-down-$id'),
                    tooltip: context.tr('لتحت'),
                    onPressed: busy || i + 1 >= picks.length
                        ? null
                        : () => move(i, i + 1),
                    icon: const Icon(Icons.arrow_downward_rounded),
                  ),
                  IconButton(
                    key: ValueKey('story-remove-$id'),
                    tooltip: context.tr('إزالة من الحكاية فقط'),
                    onPressed: busy
                        ? null
                        : () async {
                            if (valid()) {
                              await _act(context, ref, 'unpick', {'post': id});
                            }
                          },
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('حكايتي')),
        leading: BackButton(
          key: const ValueKey('story-manage-back'),
          onPressed: () => closePage<void>(context),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 660),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.tr(
                      'اختار لحد ٣ مواقف أو ردود كتبتها. اللي يقرأها يقدر يردّ عليك في النقاش الأصلي.',
                    ),
                    style: TextStyle(
                      color: c.onSurfaceVariant,
                      fontSize: 16,
                      height: 1.65,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (picks.length < 3)
                        FilledButton.icon(
                          key: const ValueKey('story-add'),
                          onPressed: busy || !available
                              ? null
                              : () => _choose(context, ref),
                          icon: const Icon(Icons.add_rounded),
                          label: Text(context.tr('اختار من كلامك')),
                        ),
                      if (picks.isNotEmpty)
                        FilledButton.tonal(
                          key: const ValueKey('story-see'),
                          onPressed: () => _readStory(
                            context,
                            owner,
                            hidden: _nameless91(context),
                          ),
                          child: Text(context.tr('شوف حكايتي')),
                        ),
                    ],
                  ),
                  if (picks.isEmpty) ...[
                    const SizedBox(height: 28),
                    const SizedBox(height: 118, child: CharacterScene.invite()),
                    if (!available) ...[
                      const SizedBox(height: 12),
                      Text(
                        context.tr('اكتب موقف أو ردّ الأول عشان تضيفه هنا.'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16, height: 1.6),
                      ),
                    ],
                  ],
                  for (int i = 0; i < picks.length; i++) item(i),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Only originals this author can still show. A reported, blocked or
/// withdrawn source disappears from the open sheet on the next refresh.
class _PickChooser extends ConsumerWidget {
  const _PickChooser(this.owner);
  final String owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final board = s.board;
    final same = _community72(ref) && s.me?.id == owner;
    final picks = _picksFor(s, owner);
    final selected = picks.map((p) => p.post).toSet();
    final rows = <Entry>[
      if (same && board != null && picks.length < 3)
        for (final id in s.pickSources)
          if (board.entries[id] case final entry?
              when entry.authorId == owner && !selected.contains(id))
            entry,
    ]..sort((a, b) => b.created.compareTo(a.created));
    final c = Theme.of(context).colorScheme;

    Widget tile(int i) {
      final entry = rows[i];
      final draft = _pickDraft(s, entry.id);
      return ListTile(
        key: ValueKey('story-choose-${entry.id}'),
        enabled: draft != null && !s.busy && !s.offline,
        onTap: draft == null
            ? null
            : () => closePage<_PickDraft>(context, draft),
        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        title: Text(
          entry.parent == null ? context.tr('منشور') : context.tr('ردّ'),
          style: TextStyle(fontWeight: FontWeight.w700, color: c.primary),
        ),
        subtitle: Text(
          entry.body,
          textDirection: contentDirection(entry.body, null),
          style: TextStyle(fontSize: 16, height: 1.6, color: c.onSurface),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: math.min(730.0, MediaQuery.sizeOf(context).height * .86),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('اختار من كلامك'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  CloseButton(onPressed: () => closePage(context)),
                ],
              ),
              if (rows.isEmpty)
                Text(context.tr('المشاركة مبقتش متاحة.'))
              else
                Flexible(
                  child: rows.length <= 20
                      ? SingleChildScrollView(
                          child: Column(
                            children: [
                              for (var i = 0; i < rows.length; i++) ...[
                                if (i != 0) const Divider(height: 1),
                                tile(i),
                              ],
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: rows.length,
                          itemBuilder: (_, i) => tile(i),
                          separatorBuilder: (_, _) => const Divider(height: 1),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
