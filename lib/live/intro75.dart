part of 'network.dart';

const _starter75 = ['friend', 'work', 'trust'];

// Count only the reader's own currently visible answers. A withdrawal on a
// second device must remove the check mark and the comparison immediately.
Set<String> _answeredIntro75(LiveState state) => {
  for (final id in _starter75)
    if (_answered81(state, id)) id,
};

String _number75(int value) => displayMessages.code == 'ar'
    ? String.fromCharCode(0x660 + value)
    : value.toString();

/// Somebody who follows nobody, has written nothing and has not yet answered
/// the first three situations.
bool _newHere75(LiveState s) =>
    s.following.isEmpty &&
    !s.board!.entries.values.any((e) => e.authorId == s.me!.id) &&
    _answeredIntro75(s).length < _starter75.length;

/// Set aside until the next visit. Nothing is written about it anywhere.
final _introSkipped75 = NotifierProvider<_IntroSkip75, bool>(_IntroSkip75.new);

class _IntroSkip75 extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(liveProvider.select((s) => s.me?.id));
    return false;
  }

  void skip() => state = true;
}

/// This prompt never opens a route on its own. Following a shared link,
/// backing out or declining an introduction cannot submit a public answer.
class _Invitation75 extends StatelessWidget {
  const _Invitation75({required this.state, required this.skip});
  final LiveState state;
  final VoidCallback skip;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final done = _answeredIntro75(state).length;
    return Material(
      key: const ValueKey('intro75'),
      color: c.primaryContainer.withValues(alpha: .38),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 61,
                  height: 52,
                  child: CharacterScene.invite(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('أول ٣ دقايق في غريب'),
                        style: TextStyle(
                          color: c.onSurface,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        done == 0
                            ? context.tr(
                                'اختار في ٣ مواقف وشوف الناس اختارت إيه.',
                              )
                            : context.tr('جاوبت على {0} من ٣', [
                                _number75(done),
                              ]),
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                TextButton.icon(
                  key: const ValueKey('intro75-start'),
                  onPressed: () => _openPlace69(
                    context,
                    scenario: _starter75
                        .where((id) => !_answered81(state, id))
                        .firstOrNull,
                  ),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: Text(
                    done > 0
                        ? context.tr('كمّل')
                        : context.tr('جاوب على أول موقف'),
                  ),
                ),
                TextButton(
                  key: const ValueKey('intro75-skip'),
                  onPressed: skip,
                  child: Text(context.tr('تخطّي')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
