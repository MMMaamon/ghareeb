part of 'network.dart';

// A friend who follows a question's link answers it before joining, without
// invented members, posts or votes around it.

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
