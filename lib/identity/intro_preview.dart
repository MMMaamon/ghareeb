part of 'intro.dart';

/// Curated pairs for this dialog only. Neither situation is taken from
/// the day's discussion or from a member's history.
enum _Voice {
  group,
  private;

  String excerpt(BuildContext context) => switch (this) {
    group => context.tr('«نسمع باقي الفكرة؟»'),
    private => context.tr('«نكمل على جنب؟»'),
  };

  String first(BuildContext context) => switch (this) {
    group => context.tr('هقول للمجموعة «لحظة، لسه ما سمعناش الفكرة للآخر».'),
    private => context.tr('هسأل على انفراد «إيه رأيك نكمّل الكلام بينّا؟»'),
  };

  String second(BuildContext context) => switch (this) {
    group => context.tr(
      'هقول للكل «إيه رأيكم نمشي كل اتنين تحت شمسية لحد المحطة؟»',
    ),
    private => context.tr(
      'هقرّب بالشمسية وأسأل بهدوء «أنا في طريقي للمحطة، نمشي سوا؟»',
    ),
  };
}

class _Preview extends StatefulWidget {
  const _Preview({this.initialVoice});
  final _Voice? initialVoice;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  late _Voice? _chosen = widget.initialVoice;

  bool _comparing = false;
  bool _inTheirPlace = false;
  _Feedback? _feedback;

  void _goBack() => setState(() {
    if (_feedback != null) {
      _feedback = null;
    } else if (_inTheirPlace) {
      _inTheirPlace = false;
    } else if (_comparing) {
      _comparing = false;
    } else {
      _chosen = null;
    }
  });

  void _startOver() => setState(() {
    _chosen = null;
    _comparing = false;
  });
  void _toggleComparison() => setState(() => _comparing = !_comparing);

  @override
  Widget build(BuildContext context) {
    final voice = _chosen;
    final colors = Theme.of(context).colorScheme;
    final heading = _inTheirPlace
        ? (_feedback == null
              ? context.tr('لو إنت اللي اتقاطعت؟')
              : context.tr('هيسمعك إزاي؟'))
        : voice == null
        ? context.tr('مثال من غريب')
        : context.tr('الردّ اللي شدّك');
    final side = MediaQuery.sizeOf(context).width < 360 ? 16.0 : 22.0;
    return PopScope<void>(
      canPop: voice == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _chosen == null) return;
        _goBack();
      },
      child: AlertDialog(
        // Each step opens at its first line, even after scrolling large text.
        key: ValueKey((voice, _inTheirPlace, _feedback)),
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        constraints: const BoxConstraints(maxWidth: 464),
        titlePadding: EdgeInsets.fromLTRB(side, 20, side, 6),
        contentPadding: EdgeInsets.fromLTRB(side, 4, side, 14),
        actionsPadding: EdgeInsets.fromLTRB(side - 4, 0, side - 4, 12),
        title: Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            heading,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              fontWeight: FontWeight.bold,
              color: colors.primary,
            ),
          ),
        ),
        content: voice == null
            ? _SampleChoices(onPick: (value) => setState(() => _chosen = value))
            : _inTheirPlace
            ? _Perspective(
                voice: voice,
                feedback: _feedback,
                onPick: (value) => setState(() => _feedback = value),
              )
            : _FollowUp(
                voice,
                onSwap: () => setState(() => _inTheirPlace = true),
                comparing: _comparing,
                onCompare: _toggleComparison,
              ),
        actions: [
          if (_inTheirPlace)
            TextButton(
              key: const ValueKey('perspective-back'),
              onPressed: _goBack,
              child: Text(
                _feedback != null
                    ? context.tr('غيّر كلامك')
                    : _comparing
                    ? context.tr('ارجع للمقارنة')
                    : context.tr('رجوع للموقف'),
                textAlign: TextAlign.center,
              ),
            )
          else if (voice != null)
            TextButton(
              key: const ValueKey('sample-back'),
              onPressed: _startOver,
              child: Text(context.tr('غيّر اختيارك')),
            ),
          FilledButton(
            key: const ValueKey('close-identity-preview'),
            onPressed: () => closePage(context),
            child: Text(context.tr('إغلاق')),
          ),
        ],
      ),
    );
  }
}

const _promptStyle = TextStyle(
  fontSize: 18,
  height: 1.55,
  fontWeight: FontWeight.bold,
);

class _SampleChoices extends StatelessWidget {
  const _SampleChoices({required this.onPick});
  final ValueChanged<_Voice> onPick;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.tr(_Example.question), style: _promptStyle),
        const SizedBox(height: 6),
        Text(
          context.tr('اختار الردّ اللي شدّك وشوف نفس الشخص في موقف تاني.'),
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: 15,
            height: 1.5,
          ),
        ),
        for (final voice in _Voice.values)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: TextButton(
              key: ValueKey('sample-choice-${voice.name}'),
              onPressed: () => onPick(voice),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 52),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 13,
                ),
                backgroundColor: colors.surfaceContainerLow,
                foregroundColor: colors.onSurface,
                side: BorderSide(color: colors.outlineVariant),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      voice.first(context),
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.55,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: colors.primary,
                    size: 21,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _FollowUp extends StatelessWidget {
  const _FollowUp(
    this.voice, {
    required this.comparing,
    required this.onCompare,
    required this.onSwap,
  });
  final _Voice voice;
  final bool comparing;
  final VoidCallback onCompare, onSwap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final other = voice == _Voice.group ? _Voice.private : _Voice.group;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          voice.first(context),
          key: const ValueKey('sample-chosen'),
          style: TextStyle(
            fontSize: 15,
            height: 1.55,
            color: colors.onSurfaceVariant,
          ),
        ),
        const Divider(height: 30),
        Semantics(
          header: true,
          child: Text(
            context.tr('نفس الشخص في موقف تاني'),
            style: TextStyle(
              color: colors.primary,
              fontWeight: FontWeight.bold,
              fontSize: 15,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr('الدنيا مطرت وإحنا خارجين، وفيه حد معاهوش شمسية.'),
          style: _promptStyle,
        ),
        const SizedBox(height: 12),
        _SampleResponse(voice),
        Semantics(
          expanded: comparing,
          child: TextButton(
            key: const ValueKey('sample-compare'),
            onPressed: onCompare,
            child: Text(
              comparing
                  ? context.tr('اخفي المقارنة')
                  : context.tr('قارن التصرّفين'),
            ),
          ),
        ),
        if (comparing) ...[
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              context.tr('ردّ الشخص التاني'),
              style: TextStyle(
                color: colors.primary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            other.first(context),
            key: const ValueKey('sample-other-first'),
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 15,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 12),
          _SampleResponse(other, alternative: true),
          const SizedBox(height: 10),
        ],
        FilledButton.tonal(
          key: const ValueKey('sample-perspective'),
          onPressed: onSwap,
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          child: Text(
            context.tr('لو إنت اللي اتقاطعت؟'),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

class _SampleResponse extends StatelessWidget {
  const _SampleResponse(this.voice, {this.alternative = false});
  final _Voice voice;
  final bool alternative;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          voice.second(context),
          key: ValueKey(
            alternative ? 'sample-other-followup' : 'sample-followup',
          ),
          style: TextStyle(
            color: colors.onPrimaryContainer,
            fontSize: 17,
            height: 1.6,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
