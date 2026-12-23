import 'package:flutter/material.dart';

import '../l10n/messages.dart';
import '../navigation/page_actions.dart';

class ApplyTranslation extends StatelessWidget {
  const ApplyTranslation({
    super.key,
    required this.value,
    required this.maxLength,
    required this.message,
  });
  final String value;
  final int maxLength;
  final bool message;

  @override
  Widget build(BuildContext context) {
    final allowed = value.runes.length <= maxLength;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(
          allowed
              ? context.tr(
                  message
                      ? 'راجع الترجمة قبل الإرسال. تقدر ترجع النص السابق من المحرّر.'
                      : 'راجع الترجمة قبل النشر. تقدر ترجع النص السابق من المحرّر.',
                )
              : context.tr('الترجمة أطول من الحد المسموح.'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const ValueKey('translation-apply'),
          onPressed: allowed ? () => closePage<String>(context, value) : null,
          icon: const Icon(Icons.check_rounded),
          label: Text(
            message
                ? context.tr('إدراج في الرسالة')
                : context.tr('استخدم الترجمة'),
          ),
        ),
      ],
    );
  }
}
