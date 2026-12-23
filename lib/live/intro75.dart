part of 'network.dart';

const _starter75 = ['friend', 'work', 'trust'];

// Count only the reader's own currently visible answers. A withdrawal on a
// second device must remove the check mark and the comparison immediately.
Set<String> _answeredIntro75(LiveState state) => {
  for (final id in _starter75)
    if (_round69(state, id).any((a) => a['member'] == state.me?.id)) id,
};

String _number75(int value) => displayMessages.code == 'ar'
    ? String.fromCharCode(0x660 + value)
    : value.toString();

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
    final hasTopic = (state.daily67['topics'] as List?)?.isNotEmpty == true;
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
                                'جاوب على ٣ مواقف وقارن أسبابك مع غيرك.',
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
                  onPressed: () => _openWelcome69(
                    context,
                    startAt: done > 0 || hasTopic ? 2 : 1,
                  ),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: Text(
                    done > 0 || hasTopic
                        ? context.tr('كمّل')
                        : context.tr('اختار اهتماماتك'),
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

/// The editorial round is never attributed to a member. Compact mode avoids
/// stacking a second large story on a populated timeline.
class _DailyRound75 extends StatelessWidget {
  const _DailyRound75(this.state, {required this.expanded});
  final LiveState state;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final id = dailyRound75(
      DateTime.now(),
      arabic: displayMessages.code == 'ar',
    );
    final round = placeRounds69[id]!;
    final done = _round69(state, id).any((a) => a['member'] == state.me?.id);
    final c = Theme.of(context).colorScheme;
    final label = context.tr('تحدّي النهارده');
    void open() => _openPlace69(context, scenario: id);
    final share = IconButton(
      key: const ValueKey('daily75-share'),
      tooltip: context.tr('شارك الموقف'),
      icon: const Icon(Icons.ios_share_rounded, size: 20),
      onPressed: () => _shareScenario75(context, id),
    );
    if (!expanded) {
      return Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('daily75-open'),
                onPressed: open,
                icon: Icon(
                  done
                      ? Icons.check_circle_outline
                      : Icons.calendar_today_outlined,
                  size: 17,
                ),
                label: Text(label),
              ),
            ),
          ),
          share,
        ],
      );
    }
    return Paper(
      key: const ValueKey('daily75-first'),
      padding: const EdgeInsetsDirectional.fromSTEB(15, 4, 15, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('تحدّي النهارده من فريق غريب'),
                  style: TextStyle(
                    color: c.primary,
                    fontWeight: FontWeight.w800,
                    height: 1.5,
                    fontSize: 16,
                  ),
                ),
              ),
              share,
            ],
          ),
          Text(
            officialRounds75.containsKey(id)
                ? round.prompt
                : context.tr(round.prompt),
            style: TextStyle(color: c.onSurface, height: 1.6, fontSize: 17),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const ValueKey('daily75-open'),
            onPressed: open,
            child: Text(
              done
                  ? context.tr('شوف الناس قالت إيه')
                  : context.tr('لو كنت مكاني'),
            ),
          ),
        ],
      ),
    );
  }
}
