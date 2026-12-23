import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/actions.dart';
import '../navigation/page_actions.dart';
import 'detection.dart';
import 'language.dart';
import 'language_controller.dart';
import 'messages.dart';

/// The record distinguishes an explicit return to Automatic from dismissal.
Future<void> pickLanguage(BuildContext context, WidgetRef ref) async {
  final choice = await showPageSheet<({AppLanguage? value})>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (_) => const _LanguageSheet(),
  );
  if (context.mounted && choice != null) {
    await tryAction(
      context,
      () => ref.read(languageProvider.notifier).select(choice.value),
    );
  }
}

class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key, this.light = false});
  final bool light;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(effectiveLanguageProvider);
    final label = context.tr('لغة التطبيق');
    return TextButton.icon(
      key: const ValueKey('language-open'),
      onPressed: () => pickLanguage(context, ref),
      style: TextButton.styleFrom(
        foregroundColor: light ? Colors.white : null,
        backgroundColor: light ? const Color(0xff41287e) : null,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      icon: const Icon(Icons.language_rounded, size: 20),
      label: Text(
        light ? active.nativeName : '$label · ${active.nativeName}',
        semanticsLabel: '$label · ${active.nativeName}',
      ),
    );
  }
}

class _LanguageSheet extends ConsumerWidget {
  const _LanguageSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(languageProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget option(AppLanguage? language) {
      final selected = current == language;
      final auto = language == null;
      return ListTile(
        key: ValueKey('language-${language?.code ?? 'auto'}'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        selected: selected,
        selectedColor: colors.onPrimaryContainer,
        selectedTileColor: colors.primaryContainer,
        leading: auto
            ? const Icon(Icons.public_rounded)
            : SizedBox(
                width: 26,
                child: Text(
                  language.code.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
        title: Text(
          auto
              ? "${context.tr('تلقائي')} · ${automaticLanguage.nativeName}"
              : language.nativeName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: auto
            ? Text(
                context.tr(
                  'نختار اللغة حسب بلد الاتصال بالإنترنت، ولو مش متاح نستخدم لغة الجهاز.',
                ),
              )
            : null,
        trailing: selected ? const Icon(Icons.check_circle_rounded) : null,
        onTap: () => closePage(context, (value: language)),
      );
    }

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .91,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      context.tr('لغة التطبيق'),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  const CloseButton(),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    option(null),
                    const Divider(height: 16),
                    for (final language in AppLanguage.values) option(language),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
