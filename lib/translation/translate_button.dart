import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../privacy/guest_session.dart';
import 'engine.dart';
import 'sheet.dart';

const translationWidth = BoxConstraints(maxWidth: 560);

AppLanguage defaultTarget(BuildContext context, {AppLanguage? source}) {
  final language =
      AppLanguage.parse(Localizations.localeOf(context).languageCode) ??
      AppLanguage.arabic;
  if (source != language) return language;
  return language == AppLanguage.arabic
      ? AppLanguage.english
      : AppLanguage.arabic;
}

/// Never leave a translation on screen after the reader loses access.
class TranslationUnavailable extends StatelessWidget {
  const TranslationUnavailable({super.key});

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) finishPage<Object?>(context);
    });
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(context.tr('النص لم يعد متاحًا.')),
      ),
    );
  }
}

/// Drafts never go to an external provider. Only the explicit apply action
/// returns a translation to the editor. Dismissal leaves the editor alone.
Future<String?> translateDraft(
  BuildContext context,
  String text, {
  bool Function(WidgetRef)? isCurrent,
  int maxLength = 1200,
  bool message = false,
  AppLanguage? initialTarget,
  AppLanguage? initialSource,
}) async {
  if (text.trim().isEmpty) return null;
  final hint = scriptHint(text);
  final initial = initialTarget ?? defaultTarget(context, source: hint);
  final scope = ProviderScope.containerOf(context, listen: false);
  return showPageSheet<String>(
    context: context,
    constraints: translationWidth,
    builder: (_) => UncontrolledProviderScope(
      container: scope,
      child: Consumer(
        builder: (_, ref, _) {
          if (isCurrent != null && !isCurrent(ref)) {
            return const TranslationUnavailable();
          }
          return TranslationSheet(
            content: text,
            example: false,
            localOnly: true,
            draft: true,
            initialTarget: initial,
            initialSource: initialSource,
            conversation: message,
            maxLength: maxLength,
          );
        },
      ),
    ),
  );
}

Future<void> showTranslator(
  BuildContext context, {
  String? text,
  String? original,
  bool private = false,
}) async {
  final target = defaultTarget(
    context,
    source: original != null ? AppLanguage.arabic : null,
  );
  final localOnly = private || GuestSession.active(context);
  await showPageSheet<void>(
    context: context,
    constraints: translationWidth,
    builder: (_) => TranslationSheet(
      content: original ?? text,
      example: original != null,
      localOnly: localOnly,
      initialTarget: target,
    ),
  );
}

class TranslateButton extends StatelessWidget {
  const TranslateButton({
    super.key,
    required this.text,
    this.original,
    this.color,
    this.compact = true,
    this.private = false,
    this.tooltip,
  });

  final String text;
  final String? original, tooltip;
  final bool private, compact;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final label = tooltip ?? context.tr('ترجمة');
    void open() => showTranslator(
      context,
      text: text,
      original: original,
      private: private,
    );
    if (!compact) {
      return TextButton.icon(
        onPressed: open,
        icon: Icon(Icons.translate_rounded, size: 20, color: color),
        label: Text(label),
      );
    }
    return TranslationIcon(onPressed: open, label: label, color: color);
  }
}

class TranslationIcon extends StatelessWidget {
  const TranslationIcon({
    super.key,
    required this.onPressed,
    required this.label,
    this.color,
  });
  final VoidCallback onPressed;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
    padding: EdgeInsets.zero,
    tooltip: label,
    icon: Icon(
      Icons.translate_rounded,
      size: 20,
      color: color ?? Theme.of(context).colorScheme.primary,
    ),
    onPressed: onPressed,
  );
}
