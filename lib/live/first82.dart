part of 'network.dart';

// A community starts with a handful of people. These parts give the first
// ones something to do, and a simple way to bring a friend, without showing
// invented members, posts or votes.

/// Public threads below this count don't fill a screen yet.
const _few82 = 6;

List<String> _choices82(BuildContext context, String id) => [
  for (final label in placeRounds69[id]!.choices) context.tr(label),
];

/// The question and its public link. No nickname, choice or invitation code.
Future<void> _send82(BuildContext context, String id) async {
  if (!placeRounds69.containsKey(id)) return;
  final text = [
    context.tr('لو كنت مكاني'),
    context.tr(placeRounds69[id]!.prompt),
    scenarioLink75(id),
  ].join('\n');
  if (canSend82 && await send82(text)) return;
  if (context.mounted) await _copy75(context, text);
}

/// Questions from the team that this member has not answered, today's first.
/// The three introductory questions have their own card.
List<String> _openRounds82(LiveState state, int limit) {
  final arabic = displayMessages.code == 'ar';
  final today = dailyRound75(DateTime.now(), arabic: arabic);
  final ids = <String>[
    today,
    ...arabic && officialRounds75.isNotEmpty
        ? editorialOrder75(today)
        : starterRounds69.keys,
  ];
  return ids
      .toSet()
      .where((id) => id == today || !_answered81(state, id))
      .take(limit)
      .toList();
}

/// One question with its choices on the page. A tap opens the question with
/// that choice marked. Nothing is counted before the member confirms it.
class _RoundCard82 extends StatelessWidget {
  const _RoundCard82(this.state, this.id, {super.key, this.today = false});
  final LiveState state;
  final String id;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final done = _answered81(state, id);
    final prompt = context.tr(placeRounds69[id]!.prompt);
    return Paper(
      padding: const EdgeInsetsDirectional.fromSTEB(15, 4, 15, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  today
                      ? context.tr('تحدّي النهارده من فريق غريب')
                      : context.tr('موقف من فريق غريب'),
                  style: TextStyle(
                    color: c.primary,
                    fontWeight: FontWeight.w800,
                    height: 1.5,
                    fontSize: 15,
                  ),
                ),
              ),
              IconButton(
                key: ValueKey(today ? 'daily75-share' : 'round82-share-$id'),
                tooltip: context.tr('شارك الموقف'),
                icon: const Icon(Icons.ios_share_rounded, size: 20),
                onPressed: () => _shareScenario75(context, id),
              ),
            ],
          ),
          Text(
            prompt,
            textDirection: contentDirection(prompt, null),
            style: TextStyle(color: c.onSurface, height: 1.6, fontSize: 17),
          ),
          const SizedBox(height: 12),
          if (done)
            FilledButton.tonal(
              key: ValueKey(today ? 'daily75-open' : 'round82-open-$id'),
              onPressed: () => _openPlace69(context, scenario: id),
              child: Text(context.tr('شوف الناس قالت إيه')),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, label) in _choices82(context, id).indexed)
                  OutlinedButton(
                    key: ValueKey('round82-$id-$i'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      side: BorderSide(color: c.outlineVariant),
                    ),
                    onPressed: () =>
                        _openPlace69(context, scenario: id, choice: i),
                    child: Text(label, textAlign: TextAlign.center),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Follows a home feed that doesn't fill the screen.
class _FewPosts82 extends StatelessWidget {
  const _FewPosts82(this.state, {required this.cold, this.rounds = true});
  final LiveState state;
  final bool cold;

  /// Whether questions follow the invitation, or stay in Explore.
  final bool rounds;

  @override
  Widget build(BuildContext context) {
    final today = dailyRound75(
      DateTime.now(),
      arabic: displayMessages.code == 'ar',
    );
    // An empty community already leads with today's question.
    final open = _openRounds82(
      state,
      !rounds
          ? 0
          : cold
          ? 3
          : 1,
    ).where((id) => !cold || id != today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InviteRow82(id: today),
        for (final id in open) ...[
          const SizedBox(height: 10),
          _RoundCard82(
            state,
            id,
            key: ValueKey('round82-$id'),
            today: id == today,
          ),
        ],
        if (rounds || cold)
          Center(
            child: TextButton(
              key: const ValueKey('daily75-more'),
              onPressed: () => _openPlace69(context),
              child: Text(context.tr('مواقف تانية')),
            ),
          ),
      ],
    );
  }
}

/// Bring someone you already know. The shared text is a question, so the
/// friend has something to answer before creating an account.
class _InviteRow82 extends StatelessWidget {
  const _InviteRow82({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.primaryContainer.withValues(alpha: .38),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 58,
                  height: 48,
                  child: CharacterScene.invite(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('غريب لسه في أوله'),
                        style: TextStyle(
                          color: c.onSurface,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        context.tr(
                          'ابعت موقف لحد تحب تعرف رأيه، وكمّلوا الكلام هنا.',
                        ),
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              key: const ValueKey('invite82'),
              onPressed: () => _send82(context, id),
              icon: const Icon(Icons.send_rounded, size: 19),
              label: Text(context.tr('ابعت الموقف لصاحبك')),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a visitor sees after following a friend's question. They choose here
/// first. The choice stays in this tab until they join and confirm it.
class _GuestRound82 extends ConsumerStatefulWidget {
  const _GuestRound82({required this.id, required this.signed});
  final String id;
  final bool signed;
  @override
  ConsumerState<_GuestRound82> createState() => _GuestRoundState82();
}

class _GuestRoundState82 extends ConsumerState<_GuestRound82> {
  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(_pending75);
    final c = Theme.of(context).colorScheme;
    final prompt = context.tr(placeRounds69[widget.id]!.prompt);
    final options = _choices82(context, widget.id);
    final picked = pending.choice;
    final waiting = Text(
      picked == null
          ? context.tr('اختار الأول، وبعدها هتشوف الناس اختارت إيه وليه.')
          : context.tr(
              'اختيارك «{0}» مستنيك. كمّل الدخول عشان يتحسب وتشوف الناس اختارت إيه.',
              [options[picked]],
            ),
      key: const ValueKey('guest82-next'),
      style: TextStyle(
        color: picked == null ? c.onSurfaceVariant : c.onSurface,
        height: 1.6,
      ),
    );
    // Joining has its own steps. Only remind them what they came for.
    if (widget.signed && picked != null) return waiting;
    return Paper(
      key: const ValueKey('guest82'),
      color: c.primaryContainer.withValues(alpha: .45),
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('لو كنت مكاني'),
            style: TextStyle(
              color: c.primary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          Text(
            prompt,
            textDirection: contentDirection(prompt, null),
            style: const TextStyle(
              height: 1.6,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          for (final (i, label) in options.indexed)
            // The other choices fold away, so the next step is in view.
            if (picked == null || picked == i) ...[
              _Option82(
                key: ValueKey('guest82-$i'),
                label: label,
                selected: picked == i,
                onTap: () => setState(() => pending.choice = i),
              ),
              const SizedBox(height: 8),
            ],
          waiting,
          if (picked != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const ValueKey('guest82-change'),
                onPressed: () => setState(() => pending.choice = null),
                child: Text(context.tr('غيّر اختيارك')),
              ),
            ),
        ],
      ),
    );
  }
}

/// A single choice, large enough for a thumb and clear without its colour.
class _Option82 extends StatelessWidget {
  const _Option82({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? c.primaryContainer : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? c.primary : c.outlineVariant,
            width: selected ? 1.6 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      size: 21,
                      color: selected ? c.primary : c.outline,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      textDirection: contentDirection(label, null),
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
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
