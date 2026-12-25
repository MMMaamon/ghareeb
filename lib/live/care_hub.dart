part of 'network.dart';

enum _CareScope {
  all,
  received,
  sent,
  later;

  String title(BuildContext context) => switch (this) {
    all => context.tr('الكل'),
    received => context.tr('سألوا عليّ'),
    sent => context.tr('سألت عليهم'),
    later => context.tr('أسأل بعدين'),
  };
  String description(BuildContext context) => switch (this) {
    all => context.tr(
      'من «طرق تانية للردّ» تحت أي كلام، اسأل صاحبه عن تفصيلة فضلت فاكرها.',
    ),
    received => context.tr('لو حابب تطمّنهم، احكي اللي حصل. الردّ اختياري.'),
    sent => context.tr('هنا هتلاقي أسئلتك وردود أصحاب المواقف عليها.'),
    later => context.tr(
      'إنت بس اللي شايف القائمة دي. لما تنشر سؤالك، الموقف هيخرج منها.',
    ),
  };
}

Future<void> _careHub(
  BuildContext context,
  bool hidden, {
  _CareScope scope = _CareScope.all,
}) async {
  if (!canOpenPage(context)) return;
  final container = ProviderScope.containerOf(context, listen: false);
  if (!_scopeCommunity72(container)) return;
  await pushPage<void>(
    context,
    (_) => _CareHub(hidden: hidden, initialScope: scope),
    private: true,
  );
}

class _CareHub extends ConsumerStatefulWidget {
  const _CareHub({required this.hidden, required this.initialScope});
  final bool hidden;
  final _CareScope initialScope;
  @override
  ConsumerState<_CareHub> createState() => _CareHubState();
}

class _CareHubState extends ConsumerState<_CareHub> {
  late _CareScope scope = widget.initialScope;
  late bool hidden = widget.hidden;
  late final String? owner = ref.read(liveProvider).me?.id;
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final b = s.board;
    if (!_community72(ref) || b == null || owner == null || s.me?.id != owner) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final saved = scope == _CareScope.later;
    final turns = _careIndex(b).all
        .where(
          (row) => switch (scope) {
            _CareScope.received => row.source.authorId == owner,
            _CareScope.sent => row.question.authorId == owner,
            _CareScope.all => true,
            _CareScope.later => false,
          },
        )
        .toList();
    final plans = <Entry>[
      if (saved)
        for (final id in s.later)
          if (b.entries[id] case final entry?
              when _canCheckIn(b, entry, CheckIn.ask))
            entry,
    ];
    final count = saved ? plans.length : turns.length;
    final color = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(CheckIn.ask.label),
        leading: BackButton(
          key: const ValueKey('care-back'),
          onPressed: () => closePage(context),
        ),
        actions: [
          if (!saved && widget.hidden)
            IconButton(
              key: const ValueKey('care-mask'),
              tooltip: hidden
                  ? context.tr('إظهار الألقاب')
                  : context.tr('إخفاء الألقاب'),
              onPressed: () => setState(() => hidden = !hidden),
              icon: Icon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 710),
            child: ListView.builder(
              key: PageStorageKey(('care-hub', scope)),
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 30),
              itemCount: 1 + count,
              itemBuilder: (ctx, i) {
                if (i == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 7,
                        runSpacing: 5,
                        children: [
                          for (final tab in _CareScope.values)
                            ChoiceChip(
                              key: ValueKey('care-tab-${tab.name}'),
                              showCheckmark: false,
                              selected: scope == tab,
                              label: Text(tab.title(ctx)),
                              onSelected: (_) => setState(() => scope = tab),
                            ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 14),
                        child: Text(
                          scope.description(ctx),
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.55,
                            color: color.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (count == 0)
                        Paper(
                          child: Column(
                            children: [
                              const SizedBox(
                                width: 114,
                                height: 82,
                                child: CharacterScene.invite(),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                saved
                                    ? ctx.tr(
                                        'من «طرق تانية للردّ» اختار «أسأل بعدين» عشان ترجع للكلام هنا.',
                                      )
                                    : ctx.tr('لسه مفيش أسئلة هنا.'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  height: 1.65,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => closePage(ctx),
                                child: Text(ctx.tr('الرجوع للمواقف')),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                }
                if (saved) {
                  final e = plans[i - 1];
                  return _CareSavedCard(
                    key: ValueKey('care-saved-${e.id}'),
                    source: e,
                    hidden: hidden,
                  );
                }
                final row = turns[i - 1];
                return _CareCard(
                  key: ValueKey('care-row-${row.question.id}'),
                  turn: row,
                  hidden: hidden,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
