part of 'network.dart';

List<({String id, String prompt})> _homeRounds70(LiveState state) {
  final done = (state.place69['answered'] as List? ?? const []).toSet();
  return [
    for (final row in _prompts70(state))
      (id: row['id'] as String, prompt: row['prompt'] as String),
    for (final answered in [false, true])
      for (final entry in starterRounds69.entries)
        if (done.contains(entry.key) == answered)
          (id: entry.key, prompt: entry.value.prompt),
  ];
}

Json? _conclusion70(LiveState s, String id) =>
    (s.place69['returns'] as Json?)?[id] as Json?;

/// The question itself is open, participation is not. Keep the same rule as
/// the original discussion even if a profile sheet stays open across changes.
List<Json> _onProfile70(LiveState s, String person) => [
  for (final q in _prompts70(s))
    if (q['member'] == person ||
        _round69(s, q['id'] as String).any((a) => a['member'] == person))
      q,
];

class _ProfilePlace70 extends ConsumerWidget {
  const _ProfilePlace70({required this.person});
  final String person;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final viewer = s.me?.id;
    if (viewer == null || !_community72(ref)) {
      return const SizedBox.shrink();
    }
    final shared = _overlap71(s, person).firstOrNull;
    final questions = _onProfile70(s, person).isNotEmpty;
    if (shared == null && !questions) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      children: [
        if (shared != null)
          TextButton.icon(
            key: const ValueKey('profile-pair71'),
            icon: const Icon(Icons.compare_arrows_rounded, size: 20),
            label: Text(context.tr('مواقف جمعتنا')),
            onPressed: () =>
                _compare71(context, scenario: shared, person: person),
          ),
        if (questions)
          TextButton.icon(
            key: const ValueKey('profile-place70'),
            icon: const Icon(Icons.forum_outlined, size: 19),
            label: Text(context.tr('أسئلة من المجتمع')),
            onPressed: () async {
              final picked = await showPageSheet<String>(
                context: context,
                showDragHandle: true,
                builder: (_) => _Questions70(viewer, person),
              );
              if (picked == null || !context.mounted) return;
              final latest = ref.read(liveProvider);
              if (latest.me?.id != viewer ||
                  !_onProfile70(latest, person).any((q) => q['id'] == picked)) {
                return;
              }
              await _openPlace69(context, scenario: picked, person: person);
            },
          ),
      ],
    );
  }
}

class _Questions70 extends ConsumerWidget {
  const _Questions70(this.viewer, this.person);
  final String viewer, person;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final rows = state.me?.id == viewer && _community72(ref)
        ? _onProfile70(state, person)
        : <Json>[];
    final c = Theme.of(context).colorScheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .72,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 48,
                  height: 38,
                  child: CharacterScene.invite(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr('لو كنت مكاني'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => closePage(context),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (rows.isEmpty)
              Text(context.tr('الحساب اتغيّر. افتح مواقفك من شخصيتك الحالية.')),
            for (final q in rows) ...[
              const SizedBox(height: 10),
              Paper(
                padding: EdgeInsets.zero,
                child: ListTile(
                  key: ValueKey("profile-question70-${q['id']}"),
                  onTap: () => closePage(context, q['id'] as String),
                  title: Text(
                    q['member'] == person
                        ? (viewer == person
                              ? context.tr('سؤالي')
                              : context.tr('سأل الناس'))
                        : (viewer == person
                              ? context.tr('ردّي')
                              : context.tr('من ردوده')),
                    style: TextStyle(
                      color: c.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        q['prompt'] as String,
                        style: TextStyle(
                          color: c.onSurface,
                          fontSize: 16,
                          height: 1.6,
                        ),
                        textDirection: contentDirection(
                          q['prompt'] as String,
                          null,
                        ),
                      ),
                      if (_conclusion70(state, q['id'] as String) != null)
                        Text(
                          context.tr('شوف اللي حصل بعد الردّ'),
                          style: TextStyle(
                            color: c.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  trailing: const Icon(Icons.arrow_forward_rounded),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlaceReturn70 extends ConsumerWidget {
  const _PlaceReturn70({required this.scenario});
  final String scenario;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!_community72(ref)) return const SizedBox.shrink();
    final s = ref.watch(liveProvider);
    final q = _prompts70(s).where((row) => row['id'] == scenario).firstOrNull;
    if (q == null || s.me == null) return const SizedBox.shrink();
    final owner = q['member'] == s.me?.id;
    final update = _conclusion70(s, scenario);
    final rows = _round69(s, scenario);
    final busy = s.offline || s.busy;
    if (update == null) {
      if (!owner || rows.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: FilledButton.tonalIcon(
          key: const ValueKey('write-return70'),
          icon: const Icon(Icons.history_edu_rounded),
          label: Text(
            context.tr('احكي اللي حصل بعد كده'),
            textAlign: TextAlign.center,
          ),
          onPressed: busy
              ? null
              : () => showPageDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => _ReturnEditor70(s.me!.id, scenario),
                ),
        ),
      );
    }
    final linked = rows
        .where((row) => row['id'] == update['inspiredBy'])
        .firstOrNull;
    final c = Theme.of(context).colorScheme;
    final ink = c.brightness == Brightness.dark
        ? const Color(0xff8ce3cc)
        : const Color(0xff116451);
    Widget caption(String label) => Padding(
      padding: const EdgeInsets.only(top: 9, bottom: 2),
      child: Text(
        label,
        style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 13),
      ),
    );
    Widget text(String body) => Text(
      body,
      textDirection: contentDirection(body, null),
      style: TextStyle(fontSize: 16, height: 1.65, color: c.onSurface),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Paper(
        key: const ValueKey('shared-return70'),
        padding: const EdgeInsetsDirectional.fromSTEB(15, 11, 15, 15),
        color: Color.alphaBlend(ink.withValues(alpha: .06), c.surface),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 44,
                  height: 35,
                  child: CharacterScene.listen(),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    owner
                        ? context.tr('رجعت أحكيلكم')
                        : context.tr('تحديث من صاحب الموقف'),
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
                if (owner)
                  IconButton(
                    key: const ValueKey('withdraw-return70'),
                    icon: const Icon(Icons.delete_outline, size: 20),
                    tooltip: context.tr('سحب التحديث'),
                    onPressed: busy
                        ? null
                        : () async {
                            final ok = await _confirmAction(
                              context,
                              context.tr('سحب التحديث'),
                              context.tr(
                                'هتفضل الإجابات موجودة والتحديث هيختفي من الموقف.',
                              ),
                              context.tr('سحب'),
                            );
                            if (!ok ||
                                !context.mounted ||
                                ref.read(liveProvider).me?.id != q['member'] ||
                                !_readCommunity72(ref)) {
                              return;
                            }
                            await _act(context, ref, 'return70', {
                              'scenario': scenario,
                              'withdraw': update['id'],
                            });
                          },
                  ),
              ],
            ),
            if (linked != null) ...[
              caption(
                linked['member'] == s.me?.id
                    ? context.tr('ردّك ساعد صاحب الموقف')
                    : context.tr('ردّ اختاره صاحب الموقف'),
              ),
              Text(
                linked['action'] as String,
                textDirection: contentDirection(
                  linked['action'] as String,
                  null,
                ),
                style: TextStyle(color: c.onSurfaceVariant, height: 1.55),
              ),
            ],
            caption(context.tr('اللي عملته')),
            text(update['action'] as String),
            caption(context.tr('إيه اللي حصل؟')),
            text(update['result'] as String),
          ],
        ),
      ),
    );
  }
}

class _ReturnEditor70 extends ConsumerStatefulWidget {
  const _ReturnEditor70(this.viewer, this.scenario);
  final String viewer, scenario;
  @override
  ConsumerState<_ReturnEditor70> createState() => _ReturnEditorState70();
}

class _ReturnEditorState70 extends ConsumerState<_ReturnEditor70> {
  String action = '', result = '';
  String? selected, error;
  bool sending = false;
  Future<void> _submit() async {
    if (sending ||
        !canOpenPage(context) ||
        ref.read(liveProvider).me?.id != widget.viewer ||
        !_readCommunity72(ref)) {
      return;
    }
    try {
      final words = placeWords69(action, result);
      setState(() => sending = true);
      final ok = await _act(context, ref, 'return70', {
        'scenario': widget.scenario,
        'action': words.$1,
        'result': words.$2,
        if (selected != null) 'inspiredBy': selected,
      });
      if (!mounted) return;
      if (ok) {
        closePage(context);
      } else {
        setState(() {
          sending = false;
          error = context.tr('راجع كلامك وجرّب تاني.');
        });
      }
    } on CommunityError catch (e) {
      setState(
        () => error = e.code == 'gh_invalid'
            ? context.tr('اكتب جملتين مختلفتين، كل جملة من ٦ لـ٢٤٠ حرف.')
            : errorText(e),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final owner =
        s.me?.id == widget.viewer &&
        _community72(ref) &&
        _prompts70(s).any(
          (q) => q['member'] == widget.viewer && q['id'] == widget.scenario,
        );
    final answers = owner ? _round69(s, widget.scenario) : <Json>[];
    if (answers.isEmpty ||
        _conclusion70(s, widget.scenario) != null && !sending) {
      return AlertDialog(
        content: Text(context.tr('الردّ اللي اختاره مبقاش متاح.')),
        actions: [
          TextButton(
            onPressed: () => closePage(context),
            child: Text(context.tr('إلغاء')),
          ),
        ],
      );
    }
    final removed =
        selected != null && !answers.any((row) => row['id'] == selected);
    final c = Theme.of(context).colorScheme;
    Widget field(String key, String label, bool first) => TextField(
      key: ValueKey(key),
      enabled: !sending,
      minLines: 2,
      maxLines: 4,
      maxLength: 240,
      decoration: InputDecoration(labelText: label, alignLabelWithHint: true),
      onChanged: (value) => setState(() {
        if (first) {
          action = value;
        } else {
          result = value;
        }
        error = null;
      }),
    );
    return PopScope(
      canPop: !sending,
      child: AlertDialog(
        key: const ValueKey('return-editor70'),
        scrollable: true,
        insetPadding: const EdgeInsets.all(12),
        title: Text(context.tr('رجعت أحكيلكم')),
        content: SizedBox(
          width: 465,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr('التحديث هيظهر للي جاوبوا على الموقف ده بس.'),
                style: TextStyle(color: c.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              field('return-action70', context.tr('عملت إيه فعلًا؟'), true),
              field('return-result70', context.tr('إيه اللي حصل؟'), false),
              Text(
                context.tr('ردّ أثّر في قرارك؟ اختياري'),
                style: TextStyle(fontWeight: FontWeight.bold, color: c.primary),
              ),
              if (removed)
                TextButton(
                  onPressed: () => setState(() => selected = null),
                  child: Text(context.tr('إلغاء الاختيار')),
                ),
              for (final answer in answers)
                CheckboxListTile(
                  key: ValueKey("inspired70-${answer['id']}"),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  selected: selected == answer['id'],
                  value: selected == answer['id'],
                  onChanged: sending
                      ? null
                      : (v) => setState(
                          () => selected = v == true
                              ? answer['id'] as String
                              : null,
                        ),
                  title: Text(
                    answer['action'] as String,
                    style: const TextStyle(fontSize: 15, height: 1.55),
                    textDirection: contentDirection(
                      answer['action'] as String,
                      null,
                    ),
                  ),
                ),
              if (error != null || removed)
                Text(
                  removed
                      ? context.tr('الردّ اللي اختاره مبقاش متاح.')
                      : error!,
                  style: TextStyle(color: c.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: sending ? null : () => closePage(context),
            child: Text(context.tr('إلغاء')),
          ),
          FilledButton(
            key: const ValueKey('submit-return70'),
            onPressed:
                removed ||
                    sending ||
                    s.offline ||
                    s.busy ||
                    action.trim().runes.length < 6 ||
                    result.trim().runes.length < 6
                ? null
                : _submit,
            child: Text(context.tr('شارك التحديث')),
          ),
        ],
      ),
    );
  }
}
