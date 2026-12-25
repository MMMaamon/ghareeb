part of 'network.dart';

/// A member designs their own ghost from drawn parts. The parts are the limit:
/// no photo, no text and no free drawing, so a look never becomes a real
/// identity. The numbered alias stays where it is.
Future<void> _openDesign86(BuildContext context) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final me = scope.read(liveProvider).me;
  if (me == null || !_scopeCommunity72(scope)) return;
  await pushPage<void>(
    context,
    (_) => _Design86(me.id, Look.of(me.avatar)),
    private: true,
  );
}

enum _Part86 { figure, sky, scene, item }

class _Design86 extends ConsumerStatefulWidget {
  const _Design86(this.viewer, this.initial);
  final String viewer;
  final Look initial;
  @override
  ConsumerState<_Design86> createState() => _DesignState86();
}

class _DesignState86 extends ConsumerState<_Design86> {
  late Look look = widget.initial, saved = widget.initial;
  _Part86 part = _Part86.figure;
  String? error;
  final _random = math.Random();

  bool get active =>
      mounted &&
      canOpenPage(context) &&
      ref.read(liveProvider).me?.id == widget.viewer;

  void wear(Look next) => setState(() {
    look = next;
    error = null;
  });

  void surprise() {
    Look next;
    do {
      next = Look(
        figure: _random.nextInt(Look.figures),
        sky: 1 + _random.nextInt(Look.skies - 1),
        scene: _random.nextInt(Look.scenes),
        item: _random.nextInt(Look.items),
      );
    } while (next == look);
    wear(next);
  }

  Future<void> save() async {
    if (!active || ref.read(liveProvider).busy) return;
    final chosen = look;
    final done = await _act(
      context,
      ref,
      'avatar69',
      {'avatar': chosen.code},
      success: context.tr('شخصيتك اتحفظت.'),
      failed: (reason) {
        if (mounted) setState(() => error = reason);
      },
    );
    if (done && mounted) setState(() => saved = chosen);
  }

  String title(_Part86 value) => switch (value) {
    _Part86.figure => context.tr('الوقفة'),
    _Part86.sky => context.tr('لون السما'),
    _Part86.scene => context.tr('في السما'),
    _Part86.item => context.tr('معاك إيه؟'),
  };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final me = state.me;
    if (me == null || me.id != widget.viewer || !_community72(ref)) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final wait = DateTime.tryParse('${state.look86['next']}')?.toLocal();
    final enabled = !state.busy && !state.offline;
    return Scaffold(
      key: const ValueKey('design86'),
      appBar: AppBar(
        title: Text(context.tr('صمّم شخصيتك')),
        actions: [
          IconButton(
            key: const ValueKey('design86-random'),
            tooltip: context.tr('فاجئني'),
            onPressed: surprise,
            icon: const Icon(Icons.shuffle_rounded),
          ),
          IconButton(
            key: const ValueKey('design86-reset'),
            tooltip: context.tr('رجّع الشكل المحفوظ'),
            onPressed: look == saved ? null : () => wear(saved),
            icon: const Icon(Icons.undo_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final bar = _bar(wait, enabled);
            if (box.maxWidth >= 860 * math.min(scale, 1.4)) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 372,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                      children: [_preview(me, 212), bar],
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(28, 20, 28, 40),
                      children: [
                        for (final value in _Part86.values) ...[
                          Semantics(
                            header: true,
                            child: Text(
                              title(value),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _choices(value),
                          const SizedBox(height: 26),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            }
            final body = [
              _preview(me, box.maxHeight < 620 ? 112 : 152),
              _tabs(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                child: _choices(part),
              ),
            ];
            // The ghost stays in sight while choosing, unless large words
            // leave too little room for the choices themselves.
            if (box.maxHeight < 540 * scale) {
              return ListView(
                children: [
                  ...body,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: bar,
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                body[0],
                body[1],
                Expanded(child: SingleChildScrollView(child: body[2])),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  child: bar,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _preview(Member me, double size) {
    final theme = Theme.of(context), c = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        children: [
          Semantics(
            image: true,
            liveRegion: true,
            label: _listed91(context, [
              context.tr('شخصيتك دلوقتي'),
              context.tr('رسمة {0}', [look.figure + 1]),
              context.tr(Look.skyNames[look.shownSky]),
              if (look.scene > 0) context.tr(Look.sceneNames[look.scene]),
              if (look.item > 0) context.tr(Look.itemNames[look.item]),
            ]),
            child: ExcludeSemantics(
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                child: CharacterPose(
                  key: ValueKey(look.code),
                  index: look.code,
                  size: size,
                  fallback: '',
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            me.name,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            context.tr(
              'لقبك ورقمك ثابتين. كل الاختيارات محايدة، ومفيش فيها حاجة توضّح إنت راجل ولا ست.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: c.onSurfaceVariant, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    final c = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          for (final value in _Part86.values)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Builder(
                builder: (context) => ChoiceChip(
                  key: ValueKey('design86-${value.name}'),
                  showCheckmark: false,
                  selected: part == value,
                  label: Text(title(value)),
                  labelStyle: TextStyle(
                    color: part == value ? c.onPrimaryContainer : c.onSurface,
                    fontWeight: part == value
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                  onSelected: (_) {
                    setState(() => part = value);
                    // A chip cut by a narrow screen comes fully into view.
                    Scrollable.ensureVisible(
                      context,
                      alignment: .5,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _choices(_Part86 value) {
    final (count, chosen) = switch (value) {
      _Part86.figure => (Look.figures, look.figure),
      _Part86.sky => (Look.skies - 1, look.shownSky),
      _Part86.scene => (Look.scenes, look.scene),
      _Part86.item => (Look.items, look.item),
    };
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final least = value == _Part86.figure ? 80.0 : 80.0 * scale;
        final columns = (box.maxWidth / least).floor().clamp(2, 8);
        final width = (box.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 12,
          children: [
            for (var i = 0; i < count; i++)
              SizedBox(
                width: width,
                child: _tile(value, i, chosen == i, math.min(84, width - 12)),
              ),
          ],
        );
      },
    );
  }

  Widget _tile(_Part86 value, int i, bool chosen, double size) {
    final c = Theme.of(context).colorScheme;
    final (Look next, String name, Widget art) = switch (value) {
      _Part86.figure => (
        look.copyWith(figure: i),
        context.tr('رسمة {0}', [i + 1]),
        CharacterPose(
          index: look.copyWith(figure: i).code,
          size: size,
          fallback: '',
        ),
      ),
      _Part86.sky => (
        look.copyWith(sky: i + 1),
        context.tr(Look.skyNames[i]),
        _sky(size, i, 0),
      ),
      _Part86.scene => (
        look.copyWith(scene: i),
        context.tr(Look.sceneNames[i]),
        _sky(size, look.shownSky, i),
      ),
      _Part86.item => (
        look.copyWith(item: i),
        context.tr(Look.itemNames[i]),
        CharacterPose(
          index: look.copyWith(item: i).code,
          size: size,
          fallback: '',
        ),
      ),
    };
    return Semantics(
      button: true,
      selected: chosen,
      label: name,
      excludeSemantics: true,
      onTap: () => wear(next),
      child: InkWell(
        key: ValueKey('design86-${value.name}-$i'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => wear(next),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: chosen ? c.primary : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: art,
                  ),
                  if (chosen)
                    PositionedDirectional(
                      end: 0,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: c.primary,
                        child: Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: c.onPrimary,
                        ),
                      ),
                    ),
                ],
              ),
              if (value != _Part86.figure) ...[
                const SizedBox(height: 4),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: chosen ? c.onSurface : c.onSurfaceVariant,
                    fontWeight: chosen ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sky(double size, int color, int scene) {
    final (light, dark) = Look.colors[color];
    return SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-.24, -.45),
              radius: .82,
              colors: [light, dark],
            ),
          ),
          child: scene == 0 ? null : CustomPaint(painter: ScenePainter(scene)),
        ),
      ),
    );
  }

  Widget _bar(DateTime? wait, bool enabled) {
    final c = Theme.of(context).colorScheme;
    final trying = ref.watch(liveProvider).look86.containsKey('until');
    final locked = wait != null && wait.isAfter(DateTime.now());
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            key: const ValueKey('design86-save'),
            onPressed: enabled && !locked && look != saved ? save : null,
            child: Text(context.tr('احفظ شخصيتي')),
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              error ??
                  (locked
                      ? context.tr('تقدر تغيّر شكلك تاني يوم {0}.', [
                          _latin83(
                            MaterialLocalizations.of(
                              context,
                            ).formatMediumDate(wait),
                          ),
                        ])
                      : trying
                      ? context.tr(
                          'لسه قدامك وقت تعدّل. بعد ساعة من أول حفظ الشكل بيثبت أسبوع.',
                        )
                      : context.tr(
                          'بعد أول حفظ قدامك ساعة تعدّل، وبعدها الشكل بيثبت أسبوع عشان الناس تعرفك.',
                        )),
              key: const ValueKey('design86-note'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: error == null ? c.onSurfaceVariant : c.error,
                fontSize: 13.5,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
