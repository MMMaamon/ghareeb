part of 'network.dart';

/// Read only individually visible rounds. Keep IDs in navigation, never
/// snapshots of the answers or hidden persona names.
typedef _CommonCase71 = ({Json mine, Json theirs, Json? question});

_CommonCase71? _pair71(LiveState s, String scenario, String person) {
  final board = s.board;
  final viewer = s.me?.id;
  if (viewer == null ||
      viewer == person ||
      board == null ||
      !board.members.containsKey(person) ||
      board.blocked.any((m) => m.id == person)) {
    return null;
  }
  final question = placeRounds69.containsKey(scenario)
      ? null
      : _prompts70(s).where((q) => q['id'] == scenario).firstOrNull;
  if (question == null && !placeRounds69.containsKey(scenario)) return null;
  final rows = _round69(s, scenario);
  final mine = rows.where((r) => r['member'] == viewer).firstOrNull;
  final theirs = rows.where((r) => r['member'] == person).firstOrNull;
  if (mine == null || theirs == null) return null;
  return (mine: mine, theirs: theirs, question: question);
}

Iterable<String> _overlap71(LiveState s, String person) sync* {
  final viewer = s.me?.id;
  final rounds = s.place69['rounds'];
  final board = s.board;
  if (viewer == null ||
      viewer == person ||
      board == null ||
      rounds is! Json ||
      !board.members.containsKey(person) ||
      board.blocked.any((m) => m.id == person)) {
    return;
  }
  for (final key in [
    ...placeRounds69.keys,
    for (final q in _prompts70(s)) q['id'] as String,
  ]) {
    final answers = rounds[key];
    if (answers is! List) continue;
    final rows = answers.whereType<Json>();
    if (rows.any((r) => r['member'] == viewer) &&
        rows.any((r) => r['member'] == person)) {
      yield key;
    }
  }
}

Future<void> _compare71(
  BuildContext context, {
  required String scenario,
  required String person,
}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  if (!_scopeCommunity72(scope) || _pair71(state, scenario, person) == null) {
    return;
  }
  await pushPage<void>(
    context,
    (_) => _Perspectives71(state.me!.id, person, scenario),
    private: true,
  );
}

class _PairLink71 extends ConsumerWidget {
  const _PairLink71({required this.scenario, required this.person});
  final String scenario, person;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!_community72(ref) ||
        _pair71(ref.watch(liveProvider), scenario, person) == null) {
      return const SizedBox.shrink();
    }
    return TextButton(
      key: ValueKey('place-pair71-$person'),
      onPressed: () => _compare71(context, scenario: scenario, person: person),
      child: Text(context.tr('قارن الأسباب')),
    );
  }
}

class _Perspectives71 extends ConsumerStatefulWidget {
  const _Perspectives71(this.viewer, this.person, this.start);
  final String viewer, person, start;
  @override
  ConsumerState<_Perspectives71> createState() => _PerspectivesState71();
}

class _PerspectivesState71 extends ConsumerState<_Perspectives71> {
  late String scenario = widget.start;
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final pair = _community72(ref) && state.me?.id == widget.viewer
        ? _pair71(state, scenario, widget.person)
        : null;
    final c = Theme.of(context).colorScheme;
    final accent = c.brightness == Brightness.light
        ? const Color(0xff116756)
        : const Color(0xff94e4cf);
    final appBar = AppBar(
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(context.tr('نفس الموقف من ناحيتين')),
      ),
    );
    if (pair == null) {
      return Scaffold(
        appBar: appBar,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              context.tr('المقارنة دي مبقتش متاحة.'),
              key: const ValueKey('pair71-gone'),
            ),
          ),
        ),
      );
    }
    final choices = _options71(context, scenario, pair.question);
    final prompt =
        pair.question?['prompt'] as String? ??
        context.tr(placeRounds69[scenario]!.prompt);
    final detail = _detailText71(context, state, scenario);
    final after =
        detail != null &&
        pair.mine['second71'] is Json &&
        pair.theirs['second71'] is Json;
    final outcome = _conclusion70(state, scenario);
    final shared = _overlap71(state, widget.person).toList();
    final next = shared[(shared.indexOf(scenario) + 1) % shared.length];
    Widget words(String text, {bool strong = false, Color? color}) => Text(
      text,
      textDirection: contentDirection(text, null),
      style: TextStyle(
        color: color ?? c.onSurface,
        fontSize: strong ? 17 : 15.5,
        height: 1.6,
        fontWeight: strong ? FontWeight.bold : FontWeight.normal,
      ),
    );
    Widget entry(Json first, bool me, bool later) {
      final color = me ? c.primary : accent;
      final item = later ? first['second71'] as Json : first;
      final label = me ? context.tr('إنت') : context.tr('الطرف التاني');
      final sample = first['sample'] == true;
      return Container(
        key: ValueKey(
          'pair71-${me ? 'me' : 'peer'}-${later ? 'after' : 'first'}',
        ),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(
            alpha: c.brightness == Brightness.light ? .067 : .105,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [label, if (sample) context.tr('مثال')].join(' · '),
              style: TextStyle(fontWeight: FontWeight.w700, color: color),
            ),
            const SizedBox(height: 4),
            words(choices[item['vote'] as int], strong: true, color: color),
            if (!later) words(first['action'] as String),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsetsDirectional.only(start: 10),
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(
                    color: color.withValues(alpha: .5),
                    width: 2,
                  ),
                ),
              ),
              child: words(
                sample && later
                    ? context.tr(item['why'] as String)
                    : item['why'] as String,
              ),
            ),
            if (!later &&
                outcome != null &&
                outcome['inspiredBy'] == first['id']) ...[
              const SizedBox(height: 10),
              Text(
                context.tr('صاحب الموقف قال إن الردّ ده فرّق معاه'),
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
            ],
          ],
        ),
      );
    }

    Widget stage(bool later) => LayoutBuilder(
      builder: (context, box) {
        final mine = entry(pair.mine, true, later),
            theirs = entry(pair.theirs, false, later);
        if (box.maxWidth >= 580 &&
            MediaQuery.textScalerOf(context).scale(16) <= 20) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: mine),
              const SizedBox(width: 12),
              Expanded(child: theirs),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [mine, const SizedBox(height: 10), theirs],
        );
      },
    );
    return Scaffold(
      key: const ValueKey('perspectives71'),
      appBar: appBar,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: SingleChildScrollView(
              key: ValueKey('pair71-scroll-$scenario'),
              primary: false,
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 42),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 68,
                        height: 56,
                        child: CharacterScene.invite(),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.tr('لو كنت مكاني'),
                          style: TextStyle(
                            color: c.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  words(prompt, strong: true),
                  const SizedBox(height: 14),
                  stage(false),
                  if (detail != null) ...[
                    const SizedBox(height: 14),
                    _Detail71(detail),
                    if (after) ...[
                      const SizedBox(height: 14),
                      stage(true),
                    ] else if (pair.mine['second71'] == null &&
                        pair.mine['sample'] != true)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          context.tr(
                            'ارجع للموقف واكتب قرارك بعد المعلومة عشان تقدر تقارن لو الطرف التاني شارك.',
                          ),
                        ),
                      ),
                  ],
                  if (outcome != null) ...[
                    const SizedBox(height: 14),
                    Paper(
                      key: const ValueKey('pair71-outcome'),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.tr('رجعت أحكيلكم'),
                            style: TextStyle(
                              color: c.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          words(outcome['action'] as String, strong: true),
                          words(outcome['result'] as String),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const ValueKey('pair71-open'),
                    icon: const Icon(Icons.forum_outlined, size: 20),
                    onPressed: () => _openPlace69(
                      context,
                      scenario: scenario,
                      person: widget.person,
                    ),
                    label: Text(context.tr('افتح الموقف والردود')),
                  ),
                  if (shared.length > 1)
                    TextButton(
                      key: const ValueKey('pair71-next'),
                      onPressed: () => setState(() => scenario = next),
                      child: Text(context.tr('قارن في موقف تاني')),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
