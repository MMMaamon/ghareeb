part of 'network.dart';

/// The tour is reachable again after a person starts using the community.
/// Opening or leaving it never seeds a board or resets another persona.
Future<void> _openWelcome69(BuildContext context, {int startAt = 0}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final me = scope.read(liveProvider).me;
  if (me == null || !_scopeCommunity72(scope)) return;
  await pushPage<void>(
    context,
    (_) =>
        _Welcome69(viewer: me.id, initialAvatar: me.avatar, startAt: startAt),
    private: true,
  );
}

class _Meet69 extends StatelessWidget {
  const _Meet69({this.links = true});

  /// The questions below the people, where they have no page of their own.
  final bool links;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.primaryContainer.withValues(alpha: .44),
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('discover69-people'),
            onTap: () => _openPeople69(context),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                12,
                10,
                14,
                links ? 6 : 10,
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 64,
                    height: 50,
                    child: CharacterScene.listen(),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr('اكتشف ناس من مواقفهم'),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: c.onSurface,
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_forward_rounded, color: c.primary),
                ],
              ),
            ),
          ),
          if (links)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Wrap(
                alignment: WrapAlignment.spaceAround,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(
                    key: const ValueKey('discover69-place'),
                    onPressed: () => _openPlace69(context),
                    child: Text(context.tr('لو كنت مكاني')),
                  ),
                  TextButton(
                    key: const ValueKey('discover69-welcome'),
                    onPressed: () => _openWelcome69(context),
                    child: Text(context.tr('بدايتك في غريب')),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Welcome69 extends ConsumerStatefulWidget {
  const _Welcome69({
    required this.viewer,
    required this.initialAvatar,
    required this.startAt,
  });

  final String viewer;
  final int initialAvatar, startAt;

  @override
  ConsumerState<_Welcome69> createState() => _Welcome69State();
}

class _Welcome69State extends ConsumerState<_Welcome69> {
  late int step = widget.startAt;
  late int drawing = widget.initialAvatar;

  bool get active =>
      mounted &&
      canOpenPage(context) &&
      _readCommunity72(ref) &&
      ref.read(liveProvider).me?.id == widget.viewer;

  Future<void> next() async {
    if (!active || ref.read(liveProvider).busy) return;
    if (step == 0 && ref.read(liveProvider).me!.avatar != drawing) {
      final saved = await _act(context, ref, 'avatar69', {'avatar': drawing});
      if (!saved || !active || ref.read(liveProvider).me?.avatar != drawing) {
        return;
      }
    }
    if (step < 2) setState(() => step++);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final me = state.me;
    if (me == null || me.id != widget.viewer || !_community72(ref)) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final c = Theme.of(context).colorScheme;
    final title = switch (step) {
      0 => context.tr('اختار رسمة غريب'),
      1 => context.tr('إيه المواضيع اللي تهمّك؟'),
      _ => context.tr('لو كنت مكاني'),
    };
    final note = switch (step) {
      0 => context.tr('لقبك ثابت حتى لو غيّرت الرسمة.'),
      1 => context.tr(
        'اضغط لمتابعة الموضوع أو إلغاء متابعته. اللي بتتابعه هيظهر الأول في «ليك».',
      ),
      _ => context.tr(
        'اختار أي موقف وقول هتتصرف إزاي وليه. هتشوف إجابات غيرك بعد ما تجاوب. تقدر تعدّي الخطوة دي.',
      ),
    };
    void exit() => closePage<void>(context);
    return Scaffold(
      key: const ValueKey('welcome69'),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: step == 0
            ? null
            : BackButton(
                key: const ValueKey('welcome69-back'),
                onPressed: state.busy ? null : () => setState(() => step--),
              ),
        title: Text(
          context.tr('بدايتك في غريب'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          CloseButton(key: const ValueKey('welcome69-close'), onPressed: exit),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 552),
            child: SingleChildScrollView(
              key: ValueKey('welcome69-scroll-$step'),
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 30),
              child: Material(
                color: c.surface,
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _WelcomeHeader69(step: step, title: title, avatar: drawing),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            note,
                            style: TextStyle(
                              color: c.onSurfaceVariant,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (step == 0) ...[
                            _drawings(state.busy),
                            const SizedBox(height: 14),
                            CharacterLine(index: drawing),
                          ] else if (step == 1)
                            _interests(state)
                          else
                            _questions(state),
                          const SizedBox(height: 20),
                          if (step < 2)
                            FilledButton(
                              key: const ValueKey('welcome69-next'),
                              onPressed: state.busy ? null : next,
                              child: Text(
                                step == 0 && me.avatar != drawing
                                    ? context.tr('احفظ وكمّل')
                                    : context.tr('كمّل'),
                                textAlign: TextAlign.center,
                              ),
                            )
                          else ...[
                            FilledButton(
                              key: const ValueKey('welcome69-people'),
                              onPressed: () => _openPeople69(context),
                              child: Text(
                                context.tr('اكتشف ناس من مواقفهم'),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            TextButton(
                              key: const ValueKey('welcome69-finish'),
                              onPressed: exit,
                              child: Text(context.tr('الرجوع لغريب')),
                            ),
                          ],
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

  // Keeps the sky and whatever a designed ghost already carries.
  void choose(int figure) =>
      setState(() => drawing = Look.of(drawing).copyWith(figure: figure).code);

  Widget _drawings(bool busy) {
    final c = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 8.0;
        final columns = box.maxWidth < 216 ? 3 : 4;
        final size = math.min(
          88.0,
          (box.maxWidth - gap * (columns - 1)) / columns,
        );
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: gap,
          runSpacing: gap,
          children: [
            for (int i = 0; i < neutralAliases.length; i++)
              Semantics(
                selected: drawing % Look.figures == i,
                button: true,
                label: context.tr('رسمة {0}', [i + 1]),
                excludeSemantics: true,
                onTap: busy ? null : () => choose(i),
                child: InkWell(
                  key: ValueKey('welcome69-avatar-$i'),
                  customBorder: const CircleBorder(),
                  onTap: busy ? null : () => choose(i),
                  child: Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: drawing % Look.figures == i
                                ? c.primary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: CharacterPose(
                          index: i,
                          size: size - 10,
                          fallback: '${i + 1}',
                        ),
                      ),
                      if (drawing % Look.figures == i)
                        PositionedDirectional(
                          end: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 10,
                            backgroundColor: c.primary,
                            child: Icon(
                              Icons.check_rounded,
                              color: c.onPrimary,
                              size: 16,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Share the same per-person topic subscription as the main feed. The
  /// controller supplies the active viewer and returns refreshed state.
  Widget _interests(LiveState state) {
    final selected = (state.daily67['topics'] as List? ?? const [])
        .whereType<String>()
        .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in topics.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _WelcomeChoice69(
              key: ValueKey('welcome69-topic-${item.key}'),
              title: item.value.label,
              chosen: selected.contains(item.key),
              ink: topicInk(context, item.value),
              onTap: state.busy
                  ? null
                  : () {
                      if (!active || ref.read(liveProvider).busy) return;
                      _act(context, ref, 'daily67', {
                        'task': 'topic',
                        'topic': item.key,
                        'enabled': !selected.contains(item.key),
                      });
                    },
            ),
          ),
      ],
    );
  }

  Widget _questions(LiveState state) {
    final done = _answeredIntro75(state);
    final c = Theme.of(context).colorScheme;
    String? partner(String id) {
      if (!done.contains(id)) return null;
      for (final row in _round69(state, id)) {
        final person = row['member'];
        if (person is String && _pair71(state, id, person) != null) {
          return person;
        }
      }
      return null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            context.tr('جاوبت على {0} من ٣', [_number75(done.length)]),
            key: const ValueKey('intro75-progress'),
            style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: done.length / _starter75.length,
          borderRadius: BorderRadius.circular(6),
        ),
        const SizedBox(height: 14),
        for (final id in _starter75) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _WelcomeChoice69(
              key: ValueKey('welcome69-round-$id'),
              title: context.tr(placeRounds69[id]!.title),
              chosen: done.contains(id),
              subtitle: done.contains(id)
                  ? context.tr('شوف الناس قالت إيه')
                  : context.tr(placeRounds69[id]!.prompt),
              ink: c.primary,
              onTap: () => _openPlace69(context, scenario: id),
            ),
          ),
          if (partner(id) case final person?)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  FilledButton.tonal(
                    key: ValueKey('intro75-compare-$id'),
                    onPressed: () =>
                        _compare71(context, scenario: id, person: person),
                    child: Text(context.tr('قارن الأسباب')),
                  ),
                  TextButton(
                    key: ValueKey('intro75-person-$id'),
                    onPressed: () => _profile(context, person, revealed: false),
                    child: Text(context.tr('شوف مواقفه')),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _WelcomeHeader69 extends StatelessWidget {
  const _WelcomeHeader69({
    required this.step,
    required this.title,
    required this.avatar,
  });
  final int step, avatar;
  final String title;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xffffd4b5);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Color(0xff49389d), Color(0xff302460)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              children: [
                for (int i = 0; i < 3; i++)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      height: 4,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: step >= i ? accent : Colors.white30,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                SizedBox(
                  width: 74,
                  height: 74,
                  child: step == 0
                      ? CharacterPose(
                          index: avatar,
                          size: 74,
                          fallback: '${avatar + 1}',
                        )
                      : step == 1
                      ? const CharacterScene.invite()
                      : const CharacterScene.listen(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('الخطوة {0} من ٣', [
                            Localizations.localeOf(context).languageCode == 'ar'
                                ? '١٢٣'[step]
                                : step + 1,
                          ]),
                          style: const TextStyle(
                            color: accent,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeChoice69 extends StatelessWidget {
  const _WelcomeChoice69({
    super.key,
    required this.title,
    required this.chosen,
    required this.ink,
    required this.onTap,
    this.subtitle,
  });
  final Color ink;
  final String title;
  final String? subtitle;
  final bool chosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      selected: chosen,
      button: true,
      child: Material(
        color: chosen ? ink.withValues(alpha: .09) : c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: chosen ? ink : c.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: TextStyle(height: 1.55, color: c.onSurface),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  chosen
                      ? Icons.check_circle_rounded
                      : subtitle == null
                      ? Icons.add_circle_outline_rounded
                      : Icons.arrow_forward_rounded,
                  color: ink,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
