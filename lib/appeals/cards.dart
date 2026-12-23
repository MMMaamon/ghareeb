import 'package:flutter/material.dart';

import '../l10n/messages.dart';
import '../styles/brand.dart';
import 'repository.dart';

extension AppealLabel on AppealCase {
  String get label {
    final subject = switch (target) {
      CaseTarget.post => tr('مشاركة'),
      CaseTarget.answer => tr('إجابة «لو مكانك»'),
      CaseTarget.message => tr('رسالة'),
    };
    return action == Sanction.hide
        ? tr('إخفاء {0}', [subject])
        : tr('تعليق الحساب بسبب {0}', [subject]);
  }
}

extension DecisionLabel on AppealDecision {
  String get label =>
      this == AppealDecision.uphold ? tr('تأييد القرار') : tr('إلغاء القرار');
}

class AppealCard extends StatelessWidget {
  const AppealCard({
    super.key,
    required this.item,
    required this.review,
    required this.onAction,
  });
  final AppealCase item;
  final bool review;
  final ValueChanged<AppealDecision?> onAction;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).colorScheme;
    final material = MaterialLocalizations.of(context);
    String time(DateTime when) {
      final local = when.toLocal();
      return '${material.formatMediumDate(local)} · ${material.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
    }

    final evidence = item.evidence;
    final status = switch (item.status) {
      AppealStatus.available => context.tr('تقدر تعترض على القرار'),
      AppealStatus.pending => context.tr('الاعتراض في انتظار المراجعة'),
      AppealStatus.upheld => context.tr('تم تأييد القرار بعد المراجعة'),
      AppealStatus.overturned => context.tr('تم إلغاء القرار بعد المراجعة'),
    };
    final emphasized = TextStyle(
      color: palette.primary,
      fontWeight: FontWeight.bold,
    );
    return Paper(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              item.label,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
          Text(
            time(item.created),
            style: TextStyle(color: palette.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          if (review && evidence != null) ...[
            Text(context.tr('المحتوى محل القرار'), style: emphasized),
            Text(evidence.body ?? context.tr('المحتوى لم يعد متاحًا.')),
            const SizedBox(height: 10),
            Paper(
              padding: const EdgeInsets.all(12),
              color: palette.surfaceContainerLow,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.tr('سبب الاعتراض'), style: emphasized),
                  Text(evidence.reason),
                ],
              ),
            ),
          ] else
            Text(status, style: emphasized),
          if (item.submitted case final submitted?)
            Text(context.tr('تقديم الطلب · {0}', [time(submitted)])),
          if (item.resolved case final resolved?)
            Text(context.tr('المراجعة · {0}', [time(resolved)])),
          if (review && evidence != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final decision in AppealDecision.values)
                  OutlinedButton(
                    key: ValueKey('appeal-${decision.name}-${item.id}'),
                    onPressed: () => onAction(decision),
                    child: Text(decision.label),
                  ),
              ],
            ),
          ] else if (!review && item.status == AppealStatus.available) ...[
            const SizedBox(height: 12),
            FilledButton(
              key: ValueKey('appeal-start-${item.id}'),
              onPressed: () => onAction(null),
              child: Text(context.tr('تقديم اعتراض')),
            ),
          ],
        ],
      ),
    );
  }
}
