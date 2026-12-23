import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/messages.dart';
import '../navigation/page_actions.dart';

/// Only a local DemoBoundary can offer a disposable workspace. An opened
/// trial link starts another blank trial on exit, never the stored profile.
typedef SessionControls = ({
  bool temporary,
  bool trialOnly,
  VoidCallback change,
});
final sessionControlsProvider = Provider<SessionControls?>((_) => null);
final temporarySessionProvider = Provider<bool>(
  (ref) => ref.watch(sessionControlsProvider)?.temporary ?? false,
);

class SessionButton extends ConsumerWidget {
  const SessionButton({
    super.key,
    this.compact = false,
    this.disabled = false,
    this.hasFieldNotes = false,
  });
  final bool compact, disabled, hasFieldNotes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControlsProvider);
    if (session == null || (compact && !session.temporary)) {
      return const SizedBox.shrink();
    }
    final end = session.temporary;
    final label = end
        ? context.tr('إنهاء الجلسة')
        : context.tr('تجربة من غير حفظ');
    Future<void> confirm() async {
      final answer = await showPageDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(
            end ? tr('تنهي الجلسة المؤقتة؟') : tr('تجربة من غير حفظ'),
          ),
          content: Text(
            end
                ? tr('هنمسح كل اختياراتك وكتاباتك في الجلسة دي. {0}', [
                    session.trialOnly
                        ? tr('هتبدأ جلسة فاضية للضيف التالي.')
                        : tr('هترجع لتجربتك العادية على الجهاز.'),
                  ])
                : hasFieldNotes
                ? tr(
                    'بدء جلسة مؤقتة هيمسح نتائج سجل الميسّر المفتوح. لو محتاجها، ارجع للسجل وانسخ الكود الأول. بيانات شخصيتك المحفوظة هتفضل على الجهاز.',
                  )
                : tr(
                    'اختار شخصية جديدة وجرّب غريب من غير ما تغيّر بياناتك المحفوظة. الجلسة بتتمسح لما تنهيها أو تعيد تحميل الصفحة. لو بتشارك الجهاز استخدم ملف متصفح منفصل عشان بياناتك العادية ما تظهرش بعد التحديث.',
                  ),
            style: const TextStyle(height: 1.7),
          ),
          actions: [
            TextButton(
              onPressed: () => closePage(ctx),
              child: Text(tr('إلغاء')),
            ),
            FilledButton(
              key: const ValueKey('confirm-session-change'),
              onPressed: () => closePage(ctx, true),
              child: Text(
                end ? tr('إنهاء ومسح الجلسة') : tr('ابدأ جلسة مؤقتة'),
              ),
            ),
          ],
        ),
      );
      if (answer == true && context.mounted) session.change();
    }

    if (compact) {
      return TextButton.icon(
        key: const ValueKey('temporary-badge'),
        onPressed: confirm,
        icon: const Icon(Icons.timer_outlined, size: 18),
        label: Text(context.tr('مؤقتة · إنهاء')),
      );
    }
    return TextButton.icon(
      key: const ValueKey('change-session'),
      onPressed: disabled ? null : confirm,
      icon: Icon(
        end ? Icons.exit_to_app_rounded : Icons.timer_outlined,
        size: 19,
      ),
      label: Text(label, textAlign: TextAlign.center),
    );
  }
}
