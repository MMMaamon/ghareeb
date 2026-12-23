part of 'network.dart';

/// Reuse the writer's snapshot across the route transition. Opening the
/// editor must not silently switch a step or the conversation under it.
Future<void> _pickPractice(
  BuildContext context,
  WidgetRef ref,
  bool hidden,
  VoidCallback openMoves,
) async {
  final viewer = ref.read(liveProvider).me?.id;
  if (viewer == null || !canOpenPage(context)) return;
  final pick = await showPageSheet<({_PracticeOrigin? choice})>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => _PracticePicker(viewer, hidden),
  );
  if (!context.mounted || pick == null) return;
  final s = ref.read(liveProvider);
  final b = s.board;
  if (s.me?.id != viewer || b == null || s.busy) return;
  if (pick.choice == null) {
    openMoves();
    return;
  }
  final e = b.entries[pick.choice!.sourceId];
  if (e == null || _practiceOrigin(s, e.id) != pick.choice) {
    notice(context, context.tr('الخطوة مبقتش متاحة.'));
    return;
  }
  await _writePractice(context, e, hidden: hidden);
}

enum _PickScope { all, own, saved }

class _PracticePicker extends ConsumerStatefulWidget {
  const _PracticePicker(this.viewer, this.hidden);
  final String viewer;
  final bool hidden;
  @override
  ConsumerState<_PracticePicker> createState() => _PracticePickerState();
}

class _PracticePickerState extends ConsumerState<_PracticePicker> {
  final _search = TextEditingController();
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String query = '';
  _PickScope scope = _PickScope.all;
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final b = s.board;
    if (b == null || s.me?.id != widget.viewer) {
      return SafeArea(
        child: TextButton(
          onPressed: () => closePage(context),
          child: Text(context.tr('رجوع')),
        ),
      );
    }
    final c = Theme.of(context).colorScheme;
    final suggestions = _moveIndex(b).suggestions.values;
    final rows =
        suggestions.where((e) {
          if (scope == _PickScope.own && e.authorId != widget.viewer) {
            return false;
          }
          if (scope == _PickScope.saved && !s.saved.contains(e.id)) {
            return false;
          }
          return query.isEmpty ||
              e.body.toLowerCase().contains(query) ||
              e.move!.label.toLowerCase().contains(query) ||
              (b.entries[e.replyTo ?? e.parent]?.body.toLowerCase().contains(
                    query,
                  ) ??
                  false);
        }).toList()..sort((a, b) {
          final time = b.created.compareTo(a.created);
          return time == 0 ? a.id.compareTo(b.id) : time;
        });
    final screen = MediaQuery.sizeOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: math.min(730.0, screen.height * .87),
          ),
          child: ListView.builder(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            itemCount: rows.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr('اختار خطوة جرّبتها'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        CloseButton(onPressed: () => closePage(context)),
                      ],
                    ),
                    if (suggestions.isEmpty) ...[
                      const SizedBox(
                        height: 84,
                        child: CharacterScene.repair(),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        context.tr(
                          'لسّه مفيش خطوات. ابدأ من «لو مكاني؟» وشارك بأول خطوة.',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16, height: 1.65),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.tonal(
                        key: const ValueKey('live-practice-to-moves'),
                        onPressed: () => closePage<({_PracticeOrigin? choice})>(
                          context,
                          (choice: null),
                        ),
                        child: Text(context.tr('ابدأ من «لو مكاني؟»')),
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _search,
                        key: const ValueKey('live-practice-search'),
                        onChanged: (v) =>
                            setState(() => query = v.trim().toLowerCase()),
                        decoration: InputDecoration(
                          hintText: context.tr('دوّر في الخطوات وأسبابها'),
                          prefixIcon: const Icon(Icons.search_rounded),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        children: [
                          for (final (value, title) in [
                            (_PickScope.all, context.tr('كل الخطوات')),
                            (_PickScope.own, context.tr('خطواتي')),
                            (_PickScope.saved, context.tr('محفوظاتي')),
                          ])
                            ChoiceChip(
                              key: ValueKey('live-practice-pick-${value.name}'),
                              label: Text(title),
                              selected: scope == value,
                              showCheckmark: false,
                              onSelected: (_) => setState(() => scope = value),
                            ),
                        ],
                      ),
                      if (rows.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            context.tr('مفيش نتائج'),
                            style: const TextStyle(fontSize: 16),
                            textAlign: TextAlign.center,
                          ),
                        ),
                    ],
                  ],
                );
              }
              final e = rows[i - 1], target = b.entries[e.replyTo ?? e.parent]!;
              final origin = _practiceOrigin(s, e.id);
              final caption = e.authorId == widget.viewer
                  ? context.tr('خطوتك')
                  : widget.hidden
                  ? null
                  : b.members[e.authorId]?.name;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(height: 16),
                  InkWell(
                    key: ValueKey('live-practice-choose-${e.id}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: s.busy || origin == null
                        ? null
                        : () => closePage<({_PracticeOrigin? choice})>(
                            context,
                            (choice: origin),
                          ),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            target.body,
                            textDirection: contentDirection(target.body, null),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.onSurfaceVariant,
                              fontSize: 14,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 8,
                            children: [
                              Text(
                                e.move!.label,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: c.primary,
                                ),
                              ),
                              Text(
                                [
                                  if (caption != null) caption,
                                  _age(context, e.created),
                                ].join(' · '),
                                style: TextStyle(
                                  color: c.onSurfaceVariant,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            e.body,
                            textDirection: contentDirection(e.body, null),
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, height: 1.65),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
