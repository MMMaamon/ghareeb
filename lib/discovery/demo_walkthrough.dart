import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../conversations/practice/controller.dart';
import '../conversations/practice/room.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'suggestion_card.dart';
import 'training_repository.dart';

final _tour = NotifierProvider<_TrainingController, int>(
  _TrainingController.new,
);

class _TrainingController extends Notifier<int> {
  final repository = TrainingRepository();

  @override
  int build() => repository.step;

  void choose(int step, String option) {
    repository.choose(step, option);
    state = repository.step;
  }

  void startPractice() {
    if (state == trainingScenarios.length &&
        repository.suggestions.isNotEmpty) {
      state++;
    }
  }

  void restart() {
    repository.restart();
    state = repository.step;
  }
}

class WalkthroughButton extends StatelessWidget {
  const WalkthroughButton({
    super.key,
    this.onInk = false,
    this.compact = false,
  });
  final bool onInk, compact;

  @override
  Widget build(BuildContext context) {
    void open() => showPageDialog<void>(
      context: context,
      builder: (_) => ProviderScope(
        overrides: [
          _tour.overrideWith(_TrainingController.new),
          practiceProvider.overrideWith(PracticeController.new),
        ],
        child: const _Walkthrough(),
      ),
    );
    final label = context.tr('جرّب «شبهك» في ٣ مواقف');
    const icon = Icon(Icons.route_outlined, size: 21);
    final color = onInk
        ? const Color(0xffffd0a7)
        : Theme.of(context).colorScheme.primary;
    if (compact) {
      return SizedBox.square(
        dimension: 48,
        child: IconButton(
          key: const ValueKey('start-walkthrough'),
          tooltip: label,
          color: color,
          icon: icon,
          onPressed: open,
        ),
      );
    }
    return TextButton.icon(
      key: const ValueKey('start-walkthrough'),
      style: TextButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        textStyle: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
      icon: icon,
      label: Text(label, textAlign: TextAlign.center),
      onPressed: open,
    );
  }
}

class _Walkthrough extends ConsumerWidget {
  const _Walkthrough();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(_tour);
    final finished = step == trainingScenarios.length;
    final controller = ref.read(_tour.notifier);
    if (step > trainingScenarios.length) {
      final match = controller.repository.suggestions.first;
      final person = trainingPeople[match.memberId]!;
      return PracticeRoom(
        name: person.name,
        avatar: person.avatar,
        suggestion: match,
      );
    }
    final c = Theme.of(context).colorScheme;
    return Dialog(
      constraints: const BoxConstraints(maxWidth: 520),
      insetPadding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        key: ValueKey('training-$step'),
        padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  finished ? Icons.people_alt_outlined : Icons.route_outlined,
                  color: c.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('محاكاة «شبهك»'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: c.primary,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('exit-walkthrough'),
                  tooltip: context.tr('الخروج من الجولة'),
                  onPressed: () => closePage(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            Text(
              context.tr(
                'بعد الترشيح تقدر تجرّب محادثة بدور الطرفين. الشخصيات وهمية، واختياراتك بتتمسح بالخروج ومش بتفعّل ظهورك.',
              ),
              style: TextStyle(color: c.onSurfaceVariant, height: 1.65),
            ),
            const SizedBox(height: 18),
            ExcludeSemantics(
              child: Row(
                children: [
                  for (var i = 0; i < trainingScenarios.length; i++) ...[
                    if (i != 0) const SizedBox(width: 6),
                    Expanded(
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: i <= step
                              ? c.primary
                              : c.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (finished)
              _Result(controller)
            else
              _Prompt(step: step, controller: controller),
          ],
        ),
      ),
    );
  }
}

class _Prompt extends StatelessWidget {
  const _Prompt({required this.step, required this.controller});
  final int step;
  final _TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final prompt = trainingScenarios[step];
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          header: true,
          child: Text(
            context.tr('موقف {0} من ٣  ·  {1}', ['١٢٣'[step], prompt.title]),
            style: TextStyle(fontWeight: FontWeight.w700, color: c.primary),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          prompt.question,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            height: 1.65,
          ),
        ),
        const SizedBox(height: 14),
        for (final choice in prompt.options.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              key: ValueKey('training-$step-${choice.key}'),
              style: OutlinedButton.styleFrom(
                alignment: AlignmentDirectional.centerStart,
                backgroundColor: choice.key == 'other'
                    ? Colors.transparent
                    : c.surfaceContainerLow,
                foregroundColor: c.onSurface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
              onPressed: () => controller.choose(step, choice.key),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      choice.value,
                      style: const TextStyle(height: 1.6, fontSize: 16),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    choice.key == 'other'
                        ? Icons.more_horiz_rounded
                        : Icons.chat_bubble_outline_rounded,
                    color: c.primary,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result(this.controller);
  final _TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final match = controller.repository.suggestions.firstOrNull;
    final person = trainingPeople[match?.memberId];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            match == null
                ? context.tr('محتاجين ٣ اختيارات قابلة للمقارنة')
                : context.tr('مواقف جمعتكم'),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        const SizedBox(height: 12),
        if (match != null && person != null) ...[
          Text(
            context.tr('ممكن تختاروا نفس التصرّف لأسباب مختلفة.'),
            style: TextStyle(
              height: 1.6,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          SuggestionCard(
            name: person.name,
            avatar: person.avatar,
            suggestion: match,
            demo: true,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('practice-open'),
            onPressed: controller.startPractice,
            icon: const Icon(Icons.forum_outlined, size: 20),
            label: Text(
              context.tr('جرّب الدعوة والمحادثة'),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr(
              'في «شخصيتي» تقدر تشغّل الظهور أو تقفله. الترشيح محتاج اتفاق في موقفين على الأقل من ٣ مواقف مشتركة.',
            ),
            style: TextStyle(height: 1.65),
          ),
        ] else
          Text(
            context.tr(
              '«تصرّف تاني» مش بيدخل في المقارنة. مثلًا، لو اتفقتوا في «الكتاب» و«الهدية»، لازم كمان تختاروا تصرّف محدّد في «أول يوم» حتى لو اختلفتوا فيه.',
            ),
            style: TextStyle(height: 1.65),
          ),
        const SizedBox(height: 18),
        OutlinedButton(
          key: const ValueKey('finish-walkthrough'),
          onPressed: () => closePage(context),
          child: Text(context.tr('الرجوع لغريب')),
        ),
        TextButton(
          key: const ValueKey('restart-walkthrough'),
          onPressed: controller.restart,
          child: Text(context.tr('جرّب تاني')),
        ),
      ],
    );
  }
}
