part of 'encounter_reader.dart';

class _PortraitLink extends StatelessWidget {
  const _PortraitLink({required this.self, required this.open});
  final bool self;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: colors.primary,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('portrait-open'),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Row(
              children: [
                if (MediaQuery.textScalerOf(context).scale(16) < 26) ...[
                  const SizedBox(
                    width: 75,
                    height: 49,
                    child: CharacterScene.invite(),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    self
                        ? context.tr('شوف مواقفك مع الناس')
                        : context.tr('شوف مواقف لنفس الشخص'),
                    style: TextStyle(
                      color: colors.onPrimary,
                      fontSize: 16,
                      height: 1.6,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: colors.onPrimary,
                  size: 21,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Only the cursor survives a provider change. The samples are projected
/// from the visible snapshot, including any withdrawals in secondary threads.
class _Portrait extends ConsumerStatefulWidget {
  const _Portrait({required this.access, required this.source});
  final _EntryPoint access;
  final _Cursor source;

  @override
  ConsumerState<_Portrait> createState() => _PortraitState();
}

class _PortraitState extends ConsumerState<_Portrait> {
  bool revoked = false;
  bool onlyContinuations = false;
  bool get self => widget.source.person == widget.access.owner;

  bool allowed(CommunityRepository repository, Community? board) {
    if (!widget.access.allows(repository, board, widget.source.person) ||
        !widget.source.matches(board?.entries[widget.source.reply])) {
      revoked = true;
    }
    return !revoked;
  }

  void choose(_Cursor selection) {
    if (!mounted || !canOpenPage(context)) return;
    final live = ref.read(communityProvider).asData?.value;
    if (!allowed(ref.read(repositoryProvider), live) || live == null) return;
    final rows = portraitFor(live, widget.source.person);
    if (!rows.any((row) => selection.matches(row.response))) return;
    if (onlyContinuations &&
        !portraitContinuations(live, rows).containsKey(selection.reply)) {
      return;
    }
    closePage(context, selection);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      communityProvider,
      (_, next) => allowed(ref.read(repositoryProvider), next.asData?.value),
    );
    ref.listen(
      repositoryProvider,
      (_, next) => allowed(next, ref.read(communityProvider).asData?.value),
    );
    final repository = ref.watch(repositoryProvider);
    final board = ref.watch(communityProvider).asData?.value;
    final rows = allowed(repository, board) && board != null
        ? portraitFor(board, widget.source.person)
        : const <Encounter>[];
    final after = rows.isNotEmpty && board != null
        ? portraitContinuations(board, rows)
        : const <String, Entry>{};
    return Scaffold(
      key: const ValueKey('portrait-page'),
      appBar: AppBar(
        title: Text(
          self ? context.tr('مواقفي مع الناس') : context.tr('من مواقفه'),
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          key: const ValueKey('portrait-back'),
          tooltip: context.tr('رجوع'),
          onPressed: () => closePage<_Cursor>(context),
          icon: const BackButtonIcon(),
        ),
      ),
      body: SafeArea(
        child: rows.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    context.tr('المشاركات دي مبقتش متاحة.'),
                    key: const ValueKey('portrait-unavailable'),
                  ),
                ),
              )
            : _page(rows, after),
      ),
    );
  }

  Widget _page(List<Encounter> rows, Map<String, Entry> after) {
    final c = Theme.of(context).colorScheme;
    final visible = onlyContinuations
        ? rows.where((row) => after.containsKey(row.response.id)).toList()
        : rows;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final width = MediaQuery.sizeOf(context).width;
    final columns = scale > 1.4 || width < 800 ? 1 : (width < 1160 ? 2 : 3);
    final count = visible.isEmpty ? 1 : visible.length.clamp(1, columns);
    final maxWidth = count == 1 ? 660.0 : count * 430.0;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ListView.builder(
          key: ValueKey(('portrait-list', onlyContinuations, count)),
          padding: EdgeInsets.fromLTRB(
            width < 420 ? 12 : 20,
            12,
            width < 420 ? 12 : 20,
            32,
          ),
          itemCount: 1 + (visible.length / count).ceil(),
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            self
                                ? context.tr(
                                    'هنا تقدر تراجع طريقتك مع الناس في نقاشات مختلفة. المعاينة دي ليك بس.',
                                  )
                                : after.isEmpty
                                ? context.tr(
                                    'كل الردود هنا لنفس الشخص، واللقب مخفي لحد ما تختار تشوفه.',
                                  )
                                : context.tr(
                                    'من كل نقاش اخترنا حوار واحد. شوف إزاي اتغيّر الكلام بعد ردّ الطرف التاني.',
                                  ),
                            style: TextStyle(
                              color: c.onSurfaceVariant,
                              fontSize: 16,
                              height: 1.65,
                            ),
                          ),
                        ),
                        if (width >= 370 && scale < 1.3) ...[
                          const SizedBox(width: 12),
                          SizedBox(
                            width: width >= 760 ? 128 : 84,
                            child: const CharacterScene.listen(),
                          ),
                        ],
                      ],
                    ),
                    if (after.isNotEmpty || onlyContinuations) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          key: const ValueKey('portrait-filter'),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            backgroundColor: onlyContinuations
                                ? c.primaryContainer
                                : c.surface,
                            foregroundColor: onlyContinuations
                                ? c.onPrimaryContainer
                                : c.primary,
                            side: BorderSide(
                              color: onlyContinuations
                                  ? c.primary
                                  : c.outlineVariant,
                            ),
                          ),
                          onPressed: () => setState(
                            () => onlyContinuations = !onlyContinuations,
                          ),
                          icon: Icon(
                            onlyContinuations
                                ? Icons.check_box_rounded
                                : Icons.check_box_outline_blank_rounded,
                            size: 21,
                          ),
                          label: Semantics(
                            checked: onlyContinuations,
                            child: Text(
                              context.tr('حوارات فيها ردّ بعد التعقيب'),
                              style: const TextStyle(height: 1.55),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (visible.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(context.tr('المشاركات دي مبقتش متاحة.')),
                      ),
                  ],
                ),
              );
            }
            final start = (i - 1) * count;
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int j = 0; j < count; ++j) ...[
                    if (j > 0) const SizedBox(width: 14),
                    Expanded(
                      child: start + j >= visible.length
                          ? const SizedBox.shrink()
                          : _sample(visible[start + j], after),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _sample(Encounter row, Map<String, Entry> after) {
    final cursor = _Cursor(row.response);
    return _PortraitSample(
      key: ValueKey('portrait-${row.root.id}'),
      row: row,
      self: self,
      next: after[row.response.id],
      read: () => choose(cursor),
    );
  }
}

class _PortraitSample extends StatelessWidget {
  const _PortraitSample({
    required super.key,
    required this.row,
    required this.next,
    required this.self,
    required this.read,
  });
  final Encounter row;
  final Entry? next;
  final bool self;
  final VoidCallback read;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[row.root.topic]!;
    final intent = row.replyTo == null ? row.root.intent?.label : null;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 14, 13, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                context.tr('مقتطف من نقاش عن {0}', [topic.label]),
                style: TextStyle(
                  color: c.primary,
                  fontSize: 15,
                  height: 1.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (intent != null)
              Text(
                intent,
                style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
              ),
            _line(context, row.prompt, context.tr('الطرف التاني')),
            _line(
              context,
              row.response,
              self ? context.tr('ردّك') : context.tr('ردّ نفس الشخص'),
              focus: true,
            ),
            if (row.followUp case final follow?)
              _line(context, follow, context.tr('تعقيب من الطرف التاني')),
            if (next case final reply?)
              _line(
                context,
                reply,
                self
                    ? context.tr('ردّك بعدها')
                    : context.tr('ردّ نفس الشخص بعدها'),
                focus: true,
              ),
            const SizedBox(height: 4),
            TextButton(
              key: ValueKey('portrait-read-${row.root.id}'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: read,
              child: Text(context.tr('اقرأ الموقف كامل')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(
    BuildContext context,
    Entry entry,
    String label, {
    bool focus = false,
  }) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        top: 9,
        start: focus ? 20 : 0,
        end: focus ? 0 : 20,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: focus ? c.primaryContainer : c.surfaceContainerLow,
          borderRadius: BorderRadiusDirectional.only(
            topStart: Radius.circular(focus ? 15 : 3),
            topEnd: Radius.circular(focus ? 3 : 15),
            bottomStart: const Radius.circular(15),
            bottomEnd: const Radius.circular(15),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  height: 1.5,
                  color: focus ? c.onPrimaryContainer : c.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              ReadingBody(
                entry: entry,
                compact: true,
                builder: (body, _) => Text(
                  body,
                  key: ValueKey('portrait-line-${entry.id}'),
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: focus ? c.onPrimaryContainer : c.onSurface,
                    fontSize: 16,
                    height: 1.6,
                    fontWeight: focus ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
