part of 'network.dart';

String? _detailText71(BuildContext context, LiveState state, String scenario) {
  final raw = (state.place69['details71'] as Json?)?[scenario];
  if (raw is! String ||
      !_answered81(state, scenario) &&
          _round69(state, scenario).isEmpty &&
          !_prompts70(
            state,
          ).any((r) => r['id'] == scenario && r['member'] == state.me?.id)) {
    return null;
  }
  return placeDetails71.containsKey(scenario) ? context.tr(raw) : raw;
}

List<String> _options71(BuildContext context, String scenario, Json? custom) {
  final fixed = placeRounds69[scenario];
  if (fixed != null) return [for (final s in fixed.choices) context.tr(s)];
  return [
    ...(custom!['choices'] as List).cast<String>(),
    context.tr('تصرف تاني'),
  ];
}

class _Detail71 extends StatelessWidget {
  const _Detail71(this.text, {this.decide});
  final String text;
  final VoidCallback? decide;

  @override
  Widget build(BuildContext context) {
    final night = Theme.of(context).brightness == Brightness.dark;
    final ink = night ? const Color(0xffffddb3) : const Color(0xff70411d);
    return Container(
      key: const ValueKey('place-detail71'),
      decoration: BoxDecoration(
        color: night ? const Color(0xff3c302c) : const Color(0xfffff3df),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ink.withValues(alpha: .14)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('طب لو عرفت إن…'),
                  style: TextStyle(
                    color: ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(
                width: 68,
                height: 44,
                child: CharacterScene.listen(),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            text,
            textDirection: contentDirection(text, null),
            style: TextStyle(
              color: night ? const Color(0xffffeddd) : const Color(0xff3f2b25),
              fontSize: 17,
              height: 1.55,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (decide != null) ...[
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('place-open71'),
              onPressed: decide,
              child: Text(context.tr('هتتصرّف إزاي دلوقتي؟')),
            ),
          ],
        ],
      ),
    );
  }
}

/// Decisions are paired by answer, never by display order or the participant's
/// alias. No new participant list or independent copy of the answer is cached.
class _Change71 extends StatelessWidget {
  const _Change71({required this.first, required this.options, this.withdraw});
  final Json first;
  final List<String> options;
  final VoidCallback? withdraw;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final second = first['second71'] as Json;
    final reason = first['sample'] == true
        ? context.tr(second['why'] as String)
        : second['why'] as String;
    Widget side(bool after) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: after ? colors.primaryContainer : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            after ? context.tr('بعد ما عرفت') : context.tr('في الأول'),
            style: TextStyle(
              color: after
                  ? colors.onPrimaryContainer
                  : colors.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            options[(after ? second : first)['vote'] as int],
            style: TextStyle(
              color: after ? colors.onPrimaryContainer : colors.onSurface,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
    return Column(
      key: ValueKey("place-change71-${first['id']}"),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth / MediaQuery.textScalerOf(context).scale(15) <
                17) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [side(false), const SizedBox(height: 6), side(true)],
              );
            }
            return Row(
              children: [
                Expanded(child: side(false)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: colors.primary,
                  ),
                ),
                Expanded(child: side(true)),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Text(
          reason,
          textDirection: contentDirection(reason, null),
          style: const TextStyle(
            fontSize: 16,
            height: 1.55,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (withdraw != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              key: const ValueKey('place-withdraw71'),
              onPressed: withdraw,
              child: Text(context.tr('سحب القرار التاني')),
            ),
          ),
      ],
    );
  }
}

/// A separate private page keeps other people's first answers off-screen
/// while writing. A block, deletion or account switch invalidates it live.
class _Decision71 extends ConsumerStatefulWidget {
  const _Decision71({
    required this.viewer,
    required this.scenario,
    required this.answer,
  });
  final String viewer, scenario, answer;
  @override
  ConsumerState<_Decision71> createState() => _DecisionState71();
}

class _DecisionState71 extends ConsumerState<_Decision71> {
  final _reason = TextEditingController();
  bool _sending = false;
  int? _vote;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (!canOpenPage(context) || _sending) return;
    if (_reason.text.trim().isEmpty ||
        await _confirmAction(
          context,
          context.tr('عندك تعديلات مش محفوظة'),
          context.tr('لو تجاهلت التعديلات هتفقد الكلام اللي كتبته.'),
          context.tr('تجاهل التعديلات'),
        )) {
      if (mounted) closePage(context);
    }
  }

  Json? _own(LiveState state) {
    if (state.me?.id != widget.viewer) return null;
    return _round69(state, widget.scenario)
        .where(
          (r) =>
              r['member'] == widget.viewer &&
              r['id'] == widget.answer &&
              r['second71'] == null &&
              r['sample'] != true,
        )
        .firstOrNull;
  }

  Future<void> _submit() async {
    if (!canOpenPage(context) ||
        _sending ||
        _vote == null ||
        !_readCommunity72(ref)) {
      return;
    }
    final first = _own(ref.read(liveProvider));
    if (first == null) return;
    String why;
    try {
      why = placeReason71(_reason.text, first);
    } on CommunityError catch (e) {
      setState(
        () => _error = e.code == 'gh_invalid'
            ? context.tr('اكتب السبب في ٦ لـ٢٤٠ حرف.')
            : errorText(e),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    final success = await _act(context, ref, 'place69', {
      'task': 'second',
      'scenario': widget.scenario,
      'answer': widget.answer,
      'vote': _vote,
      'why': why,
    });
    if (!mounted) return;
    if (success) {
      finishPage<bool>(context, true);
    } else {
      setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final own = _own(state);
    final detail = _detailText71(context, state, widget.scenario);
    final title = AppBar(
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(context.tr('قرارك التاني')),
      ),
    );
    if (own == null || detail == null || !_community72(ref)) {
      return Scaffold(
        appBar: title,
        body: Center(
          child: _sending
              ? const CircularProgressIndicator()
              : Text(context.tr('المشاركة دي مبقتش متاحة.')),
        ),
      );
    }
    final custom = _prompts70(
      state,
    ).where((q) => q['id'] == widget.scenario).firstOrNull;
    final options = _options71(context, widget.scenario, custom);
    final colors = Theme.of(context).colorScheme;
    return PopScope<bool>(
      canPop: !_sending && _reason.text.trim().isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _close();
      },
      child: Scaffold(
        key: const ValueKey('place-decision71'),
        appBar: title,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 6,
                        bottom: 12,
                      ),
                      child: Text(
                        "${context.tr('في الأول')} · ${options[own['vote'] as int]}",
                        style: TextStyle(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _Detail71(detail),
                    const SizedBox(height: 12),
                    Paper(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.tr('هتتصرّف إزاي دلوقتي؟'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (final (i, label) in options.indexed)
                                ChoiceChip(
                                  key: ValueKey('place-choice71-$i'),
                                  selected: _vote == i,
                                  label: Text(
                                    label,
                                    textDirection: contentDirection(
                                      label,
                                      null,
                                    ),
                                  ),
                                  onSelected: _sending
                                      ? null
                                      : (yes) => setState(() {
                                          _vote = yes ? i : null;
                                        }),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            context.tr('كملت ليه أو غيّرت رأيك ليه؟'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            key: const ValueKey('place-why71'),
                            controller: _reason,
                            readOnly: _sending,
                            minLines: 2,
                            maxLines: 5,
                            maxLength: 240,
                            onChanged: (_) => setState(() => _error = null),
                            decoration: InputDecoration(
                              errorText: _error,
                              errorMaxLines: 6,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.tr(
                              'قرارك وسببه هيظهروا لصاحب الموقف وللّي جاوبوا على السؤال التاني.',
                            ),
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 14,
                              height: 1.55,
                            ),
                          ),
                          const SizedBox(height: 14),
                          FilledButton(
                            key: const ValueKey('place-post71'),
                            onPressed: _vote == null || _sending || state.busy
                                ? null
                                : _submit,
                            child: Text(context.tr('شارك وقارن القرارات')),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
