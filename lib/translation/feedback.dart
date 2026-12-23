import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'engine.dart';
import 'external.dart';

class TranslationFeedback extends StatelessWidget {
  const TranslationFeedback({
    super.key,
    required this.result,
    required this.text,
    required this.target,
    required this.localOnly,
    required this.retry,
  });
  final Translation result;
  final String text;
  final AppLanguage target;
  final bool localOnly;
  final VoidCallback retry;

  Future<void> _confirmExternal(BuildContext context) async {
    if (localOnly || !externalAvailable) return;
    await showPageDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('فتح الترجمة خارج غريب؟')),
        content: Text(
          ctx.tr(
            'هيفتح موقع Google ويستلم النص المعروض للترجمة. ممكن يظهر النص في سجلّ المتصفّح.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => closePage(ctx),
            child: Text(ctx.tr('إلغاء')),
          ),
          FilledButton(
            key: const ValueKey('confirm-external-translation'),
            onPressed: () {
              if (!context.mounted) return;
              openExternalTranslation(
                externalTranslationUrl(text, result.source, target),
              );
              closePage(ctx);
            },
            child: Text(ctx.tr('فتح ترجمة Google')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final status = result.status;
    final message = switch (status) {
      TranslationStatus.same => context.tr(
        'النص مكتوب باللغة المختارة. اختار لغة تانية للترجمة.',
      ),
      TranslationStatus.unknown => context.tr(
        'اختار لغة النص عشان نترجمه بدقة.',
      ),
      TranslationStatus.failed => context.tr(
        'تعذّرت الترجمة. جرّب مرة تانية أو غيّر لغة النص.',
      ),
      _ =>
        localOnly
            ? context.tr(
                'الترجمة غير متاحة على الجهاز. جرّب جملة أبسط أو اختار لغة النص.',
              )
            : context.tr('الترجمة على الجهاز غير متاحة للغتين دول هنا.'),
    };
    final external =
        !localOnly && externalAvailable && status != TranslationStatus.same;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, color: c.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message, key: const ValueKey('translation-notice')),
            ),
          ],
        ),
        if (status == TranslationStatus.failed)
          TextButton.icon(
            onPressed: retry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(context.tr('إعادة المحاولة')),
          ),
        if (external) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const ValueKey('translate-external'),
            onPressed: () => _confirmExternal(context),
            icon: const Icon(Icons.open_in_new_rounded, size: 19),
            label: Text(context.tr('فتح ترجمة Google')),
          ),
        ],
      ],
    );
  }
}
