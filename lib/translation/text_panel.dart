import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../styles/brand.dart';
import '../styles/script_fonts.dart';

/// Direction of a post is independent of the language of the app. Every
/// contributed text passes here before it is shown, so also request a font
/// for its script.
TextDirection contentDirection(String text, AppLanguage? language) {
  ensureScriptFonts(text);
  if (language != null) {
    return language == AppLanguage.arabic
        ? TextDirection.rtl
        : TextDirection.ltr;
  }
  final first = RegExp(r'\p{L}', unicode: true).firstMatch(text)?.group(0);
  return first != null && RegExp(r'[\u0600-\u08FF]').hasMatch(first)
      ? TextDirection.rtl
      : TextDirection.ltr;
}

class TextPanel extends StatelessWidget {
  const TextPanel({
    super.key,
    required this.text,
    required this.language,
    required this.title,
    this.output = false,
  });
  final String text, title;
  final AppLanguage? language;
  final bool output;

  Future<void> _copy(BuildContext context) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) {
        notice(
          context,
          output ? context.tr('تم نسخ الترجمة') : context.tr('تم نسخ النص'),
        );
      }
    } catch (_) {
      if (context.mounted) {
        notice(context, context.tr('تعذّر النسخ. حدّد النص وانسخه يدويًا.'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: output ? c.primary.withValues(alpha: .065) : c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: output ? c.primary.withValues(alpha: .26) : c.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(15, 2, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: output ? c.primary : c.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  key: ValueKey(output ? 'copy-translation' : 'copy-original'),
                  tooltip: output
                      ? context.tr('نسخ الترجمة')
                      : context.tr('نسخ النص'),
                  onPressed: () => _copy(context),
                  icon: const Icon(Icons.copy_rounded, size: 19),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 7),
              child: SelectableText(
                text,
                key: ValueKey(
                  output ? 'translation-text' : 'translation-original',
                ),
                textDirection: contentDirection(text, language),
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontSize: output ? 18 : 16,
                  height: 1.6,
                  fontWeight: output ? FontWeight.w500 : FontWeight.normal,
                  color: c.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
