part of 'quick_round.dart';

IconData _symbol(String id) => switch (id) {
  'outing' => Icons.local_cafe_outlined,
  'apology' => Icons.chat_bubble_outline_rounded,
  'time' => Icons.schedule_rounded,
  'credit' => Icons.workspace_premium_outlined,
  'privacy' => Icons.photo_camera_outlined,
  'disagreement' => Icons.forum_outlined,
  'weekend' => Icons.weekend_outlined,
  'listening' => Icons.headphones_rounded,
  'rain' => Icons.umbrella_rounded,
  'recipe' => Icons.ramen_dining_rounded,
  'ride' => Icons.directions_car_outlined,
  'puzzle' => Icons.extension_outlined,
  'surprise' => Icons.flight_takeoff_rounded,
  'garden' => Icons.spa_outlined,
  _ => Icons.style_rounded,
};

class _QuickCards extends StatelessWidget {
  const _QuickCards({required this.select, required this.shuffle});
  final ValueChanged<int> select;
  final VoidCallback shuffle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final large = MediaQuery.textScalerOf(context).scale(16) > 19;
    return LayoutBuilder(
      builder: (ctx, bounds) {
        final width = bounds.maxWidth;
        final count = width >= 696 && !large
            ? 4
            : width >= 520
            ? 3
            : width < 300 && large
            ? 1
            : 2;
        const space = 10.0;
        final size = (width - (count - 1) * space) / count;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: ColoredBox(
                color: const Color(0xff210751),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: width.clamp(0.0, 255.0),
                          height: double.infinity,
                          child: const EveningArt(
                            'branding/plane.jpg',
                            plane: true,
                            alignment: Alignment.centerLeft,
                          ),
                        ),
                      ),
                    ),
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0x33210751),
                              Color(0xf1210751),
                              Color(0xff210751),
                            ],
                            stops: [0, .41, 1],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(width * .2, 18, 18, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              context.tr('تفتكر عارفني؟'),
                              style: TextStyle(
                                fontSize: 23,
                                color: Color(0xffffc497),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            context.tr(
                              'اختار موقف وجاوب في سرّك، وسيب صاحبك يخمّن.',
                            ),
                            style: TextStyle(
                              height: 1.55,
                              fontSize: 16,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('اختار موقف'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Flexible(
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('quick-random'),
                    onPressed: shuffle,
                    icon: const Icon(Icons.shuffle_rounded, size: 20),
                    label: Text(
                      context.tr('موقف عشوائي'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: space,
              runSpacing: space,
              children: [
                for (final (i, item) in scenarios.indexed)
                  SizedBox(
                    width: size,
                    child: Material(
                      color: c.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: c.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: ValueKey('quick-card-${item.id}'),
                        onTap: () => select(i),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 76),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: c.primaryContainer,
                                  foregroundColor: c.onPrimaryContainer,
                                  child: Icon(_symbol(item.id), size: 21),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontSize: 15,
                                      height: 1.45,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Text(
              context.tr('الجولة دي مؤقتة ومش بتتسجّل في «مواقفي».'),
              textAlign: TextAlign.center,
              style: TextStyle(color: c.onSurfaceVariant),
            ),
          ],
        );
      },
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer({
    required this.prompt,
    required this.option,
    required this.agreed,
    required this.choose,
    required this.consent,
    required this.confirm,
  });
  final Scenario prompt;
  final String? option;
  final bool agreed;
  final ValueChanged<String> choose;
  final ValueChanged<bool> consent;
  final VoidCallback confirm;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Paper(
          color: c.primaryContainer,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Row(
                children: [
                  Icon(_symbol(prompt.id), color: c.onPrimaryContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      prompt.title,
                      style: TextStyle(
                        color: c.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                prompt.question,
                style: TextStyle(
                  height: 1.55,
                  fontSize: 18,
                  color: c.onPrimaryContainer,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        for (final answer in prompt.options.entries)
          if (answer.key != 'other')
            Material(
              color: c.surface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: answer.key == option ? c.primary : c.outlineVariant,
                  width: answer.key == option ? 2 : 1,
                ),
              ),
              child: Semantics(
                selected: answer.key == option,
                child: ListTile(
                  key: ValueKey('quick-option-${answer.key}'),
                  leading: Icon(
                    answer.key == option
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off,
                    color: c.primary,
                  ),
                  title: Text(answer.value),
                  onTap: () => choose(answer.key),
                ),
              ),
            ),
        Text(
          context.tr(
            'اختيارك للجولة دي بس. بعد التثبيت هتختار طريقة اللعب، ومش هيتبعت أي رد دلوقتي.',
          ),
          style: TextStyle(height: 1.6),
        ),
        CheckboxListTile(
          key: const ValueKey('quick-consent'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: agreed,
          onChanged: (v) => consent(v == true),
          title: Text(
            context.tr(
              'عمري ١٨ سنة أو أكتر، وهجرّب الجولة مع شخص بالغ بثق فيه.',
            ),
            style: TextStyle(height: 1.6, fontSize: 15),
          ),
        ),
        FilledButton(
          key: const ValueKey('quick-confirm'),
          onPressed: agreed && option != null ? confirm : null,
          child: Text(context.tr('ثبّت اختياري')),
        ),
      ],
    );
  }
}
