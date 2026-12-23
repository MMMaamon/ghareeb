import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../discovery/demo_walkthrough.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';
import '../styles/evening.dart';
import 'journal.dart';
import 'scenario_editor.dart';
import 'scenario_results.dart';

class ScenarioCard extends ConsumerWidget {
  const ScenarioCard({
    super.key,
    this.showResults = false,
    required this.onToggle,
  });
  final bool showResults;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(
      communityProvider.select((value) => value.value?.scenario),
    );
    if (day == null) return const SizedBox.shrink();
    final draft = ref.watch(scenarioDraftProvider);
    final demo = ref.watch(repositoryProvider).demo;
    final sameDay = draft?.day.dayId == day.dayId;
    final skipped = ref.watch(scenarioSkipProvider) == day.dayId;
    final colors = Theme.of(context).colorScheme;

    if (day.mine != null) {
      final hasJournal = ref.watch(
        communityProvider.select((value) => value.value?.journal != null),
      );
      final journal = TextButton.icon(
        key: const ValueKey('scenario-journal'),
        onPressed: () => showJournal(context),
        icon: const Icon(Icons.auto_stories_outlined, size: 19),
        label: Text(context.tr('مواقفي')),
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      );
      if (!showResults) {
        return Paper(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: const ValueKey('scenario-show'),
                onPressed: onToggle,
                icon: const Icon(Icons.forum_outlined, size: 19),
                label: Text(context.tr('ردود الموقف')),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              ),
              if (demo && hasJournal) journal,
            ],
          ),
        );
      }
      return Paper(
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 450 ? 14 : 22,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                _Heading(title: day.scenario.title),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (demo && hasJournal) Flexible(child: journal),
                    IconButton(
                      key: const ValueKey('scenario-collapse'),
                      tooltip: context.tr('طيّ الموقف والرجوع للمنشورات'),
                      onPressed: onToggle,
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              day.scenario.question,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
                height: 1.65,
              ),
            ),
            const SizedBox(height: 14),
            ScenarioResults(day: day, key: ValueKey(day.dayId)),
            if (demo)
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: WalkthroughButton(),
              ),
          ],
        ),
      );
    }
    void skip() => ref
        .read(scenarioSkipProvider.notifier)
        .setSkipped(skipped ? null : day.dayId);
    if (skipped) {
      return Paper(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          children: [
            Icon(Icons.wb_twilight_rounded, color: colors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.tr('لو مكانك'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            Flexible(
              child: TextButton(
                key: const ValueKey('scenario-back'),
                onPressed: skip,
                child: Text(context.tr('ارجع للموقف')),
              ),
            ),
          ],
        ),
      );
    }

    Future<void> open() async {
      if (!canOpenPage(context)) return;
      if (draft != null && !sameDay) {
        ref.read(scenarioDraftProvider.notifier).clear();
      }
      final feed = Scrollable.maybeOf(context);
      final submitted = await showScenarioEditor(context, day);
      if (submitted == true &&
          feed != null &&
          feed.mounted &&
          feed.position.hasContentDimensions) {
        feed.position.jumpTo(feed.position.minScrollExtent);
      }
    }

    final action = sameDay
        ? context.tr('كمّل إجابتك')
        : context.tr('اختار تصرّفك');

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 530;
        final magnified =
            !wide &&
            MediaQuery.textScalerOf(context).scale(17) * 10 >
                constraints.maxWidth;
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final artWidth = wide ? 224.0 : 145.0;
        final title = day.scenario.title;
        // The question remains real, scalable text at all breakpoints. Only
        // the decorative illustration is cropped on very narrow screens.
        return Material(
          key: const ValueKey('daily-prompt'),
          color: _ink,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(21),
          child: Stack(
            children: [
              PositionedDirectional(
                top: 0,
                end: 0,
                width: artWidth,
                height: wide ? 190 : 89,
                child: ExcludeSemantics(
                  child: Transform.flip(
                    flipX: !rtl,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const EveningArt(
                          'branding/plane.jpg',
                          plane: true,
                          alignment: Alignment.centerLeft,
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: const [Color(0x00210751), _ink],
                              stops: [wide ? .42 : .39, 1],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                          ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0x00210751), _ink],
                              stops: [.35, .92],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  wide ? 24 : 17,
                  14,
                  wide ? 154 : 17,
                  14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsetsDirectional.only(end: wide ? 0 : 74),
                      child: Wrap(
                        spacing: 9,
                        runSpacing: 1,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            context.tr('لو مكانك'),
                            style: const TextStyle(
                              color: _peach,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              height: 1.4,
                            ),
                          ),
                          if (!magnified)
                            Text(
                              context.tr('موقف اليوم · {0}', [title]),
                              style: const TextStyle(
                                color: Color(0xffe0d8ff),
                                fontSize: 13,
                                height: 1.6,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 9),
                    Semantics(
                      header: true,
                      child: Text(
                        day.scenario.question,
                        key: const ValueKey('daily-question'),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: wide ? 20 : 17,
                          height: magnified ? 1.45 : 1.65,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.icon(
                          key: const ValueKey('scenario-open'),
                          onPressed: open,
                          style: FilledButton.styleFrom(
                            backgroundColor: _peach,
                            foregroundColor: _ink,
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 9,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          label: Text(
                            action,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 19,
                          ),
                          iconAlignment: IconAlignment.end,
                        ),
                        TextButton(
                          key: const ValueKey('scenario-skip'),
                          onPressed: skip,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            minimumSize: const Size(48, 48),
                          ),
                          child: Text(context.tr('لاحقًا')),
                        ),
                      ],
                    ),
                    if (draft != null && !sameDay)
                      TextButton(
                        key: const ValueKey('scenario-previous'),
                        style: TextButton.styleFrom(foregroundColor: _peach),
                        onPressed: () => showScenarioEditor(context, draft.day),
                        child: Text(context.tr('شوف مسوّدة الموقف السابق')),
                      ),
                  ],
                ),
              ),
              PositionedDirectional(
                top: 0,
                end: 0,
                width: wide ? 124 : 76,
                height: wide ? 126 : 57,
                child: ExcludeSemantics(
                  child: InkWell(
                    canRequestFocus: false,
                    key: const ValueKey('scenario-plane'),
                    onTap: open,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

const _peach = Color(0xffffc497);
const _ink = Color(0xff210751);

class _Heading extends StatelessWidget {
  const _Heading({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      header: true,
      child: Wrap(
        spacing: 10,
        runSpacing: 3,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wb_twilight_rounded, color: c.primary, size: 22),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  context.tr('لو مكانك'),
                  style: TextStyle(
                    color: c.primary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          Text(
            context.tr('موقف اليوم · {0}', [title]),
            style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
