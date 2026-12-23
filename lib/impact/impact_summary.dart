import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';
import '../identity/expression.dart';

/// Render the already-filtered private projection. Illustrative text never
/// enters the member's history or the calculation of their summary.
class ImpactSummary extends ConsumerWidget {
  const ImpactSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(communityProvider).value;
    final demo = ref.watch(repositoryProvider).demo;
    if (board == null ||
        board.me == null ||
        (board.scenario == null && !demo)) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    final muted = TextStyle(
      color: colors.onSurfaceVariant,
      height: 1.65,
      fontSize: 15,
    );
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.volunteer_activism_outlined,
                      color: colors.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        context.tr('أثرك في الناس'),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    context.tr('خاص بيك'),
                    style: TextStyle(fontSize: 13, color: colors.primary),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (board.impactSummary.isEmpty) ...[
            Text(
              context.tr('لسه بنستنى تجارب أكتر'),
              style: TextStyle(fontWeight: FontWeight.bold, height: 1.6),
            ),
            const SizedBox(height: 4),
            Text(
              demo
                  ? context.tr(
                      'الشخصيات التجريبية مش بتبعت تقديرات. تقدر تشوف مثال لشكل الملخص.',
                    )
                  : context.tr(
                      'الملخص بيظهر لما نفس الأثر يتكرر من أشخاص مختلفين خلال آخر ٣٠ يوم.',
                    ),
              style: muted,
            ),
            if (demo) ...[
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  onPressed: () => showPageDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      scrollable: true,
                      insetPadding: const EdgeInsets.all(16),
                      title: Text(context.tr('مثال تجريبي')),
                      content: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Text(
                                context.tr(
                                  '«تحب أسمعك بس، ولا نفكّر سوا في حل؟»',
                                ),
                                style: TextStyle(
                                  color: colors.onPrimaryContainer,
                                  fontSize: 17,
                                  height: 1.65,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            context.tr(
                              'لو ردّك خلّى أشخاص مختلفين يختاروا «حسّيت إنك فاهمني» خلال ٣٠ يوم، ممكن تلاقي في ملخصك الخاص',
                            ),
                            style: muted,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            context.tr('«ناس حسّوا إنك فهمتهم».'),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              height: 1.65,
                            ),
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => closePage(ctx),
                          child: Text(context.tr('إغلاق')),
                        ),
                      ],
                    ),
                  ),
                  label: Text(context.tr('مثال تجريبي')),
                ),
              ),
            ],
          ] else ...[
            Text(
              context.tr('معاني اتكررت من أشخاص مختلفين خلال آخر ٣٠ يوم.'),
              style: muted,
            ),
            for (final kind in board.impactSummary)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    ExpressionFace(kind.expression, size: 33),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        kind.summary,
                        style: const TextStyle(height: 1.6),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
