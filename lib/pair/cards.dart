part of 'pair.dart';

/// Pick from the public catalog only. No daily answers, hints or member data.
class _Card {
  _Card(String id, this.icon, this.followUp)
    : prompt = scenarios.singleWhere((s) => s.id == id);

  final Scenario prompt;
  final IconData icon;
  final String followUp;
}

final _cardsLookup = LocalizedMenu<List<_Card>>(
  () => [
    _Card(
      'rain',
      Icons.umbrella_rounded,
      tr('إيه اللي يخلّي الخروجة حلوة حتى لو الخطة اتغيّرت؟'),
    ),
    _Card(
      'recipe',
      Icons.soup_kitchen_outlined,
      tr('إيه طبخة نفسكم تجرّبوها سوا؟'),
    ),
    _Card(
      'ride',
      Icons.directions_car_outlined,
      tr('إيه أكتر حاجة بتحبّوها في سكة الرجوع؟'),
    ),
  ],
);
List<_Card> get _cards => _cardsLookup.value;

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.label,
    required this.title,
    this.note,
  });

  final IconData icon;
  final String label, title;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Paper(
      color: c.primaryContainer,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: c.surface,
                foregroundColor: c.primary,
                child: Icon(icon, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: c.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          if (note != null) Text(note!),
        ],
      ),
    );
  }
}

class _Prompt extends StatelessWidget {
  const _Prompt({
    required this.index,
    required this.turn,
    required this.selected,
    required this.onSelect,
  });

  final int index;
  final String turn;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final card = _cards[index];
    final options = card.prompt.options.entries.where((e) => e.key != 'other');
    final numbers = displayMessages.code == 'ar' ? '١٢٣' : '123';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          spacing: 6,
          children: [
            for (int i = 0; i < _cards.length; i++)
              Expanded(
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: i <= index ? c.primary : c.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        ),
        _Banner(
          icon: card.icon,
          label: context.tr('{0} · موقف {1} من ٣', [turn, numbers[index]]),
          title: card.prompt.question,
        ),
        for (final (i, entry) in options.indexed)
          Semantics(
            checked: entry.key == selected,
            inMutuallyExclusiveGroup: true,
            child: OutlinedButton(
              key: ValueKey('pair-option-$i'),
              onPressed: () => onSelect(entry.key),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                backgroundColor: c.surface,
                foregroundColor: c.onSurface,
                side: BorderSide(
                  color: entry.key == selected ? c.primary : c.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    entry.key == selected
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    color: entry.key == selected
                        ? c.primary
                        : c.onSurfaceVariant,
                    size: 21,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(entry.value, textAlign: TextAlign.start),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Comparison extends StatelessWidget {
  const _Comparison({
    required this.card,
    required this.first,
    required this.second,
  });

  final _Card card;
  final String first, second;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final prompt = card.prompt;
    final same = first == second;
    return Paper(
      padding: const EdgeInsets.all(16),
      child: Column(
        spacing: 10,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(card.icon, color: c.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${prompt.title} · ${same ? context.tr('اتفقنا') : context.tr('اختلفنا')}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          if (same)
            Text(context.tr('اخترنا سوا «{0}»', [prompt.options[first]]))
          else ...[
            Text(
              context.tr('الدور الأول اختار «{0}»', [prompt.options[first]]),
            ),
            Text(
              context.tr('الدور التاني اختار «{0}»', [prompt.options[second]]),
            ),
          ],
          const Divider(),
          Text(
            card.followUp,
            style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
