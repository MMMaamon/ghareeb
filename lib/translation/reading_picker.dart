import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/actions.dart';
import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'online.dart';
import 'online_consent.dart';
import 'reading_language.dart';

/// Dismissal and turning translation off are separate outcomes. The sheet
/// cannot apply a choice made by a previous member, even on the same device.
Future<void> pickReadingLanguage(BuildContext context, WidgetRef ref) async {
  final origin = ref.read(readingLanguageProvider.notifier).session;
  if (origin == null) return;
  final selected = ref.read(readingLanguageProvider);
  final choice = await showPageSheet<({AppLanguage? value})>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (_) => _ReadingPicker(selected: selected),
  );
  if (!context.mounted || choice == null) return;
  final controller = ref.read(readingLanguageProvider.notifier);
  if (controller.session != origin) return;
  await tryAction(context, () => controller.change(choice.value));
}

class _ReadingPicker extends StatelessWidget {
  const _ReadingPicker({required this.selected});
  final AppLanguage? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget option(AppLanguage? language) {
      final chosen = selected == language;
      return ListTile(
        key: ValueKey('reading-language-${language?.code ?? 'off'}'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        selected: chosen,
        selectedColor: colors.onPrimaryContainer,
        selectedTileColor: colors.primaryContainer,
        leading: language == null
            ? const Icon(Icons.text_snippet_outlined)
            : SizedBox(
                width: 30,
                child: Text(
                  language.code.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
        title: Text(
          language?.nativeName ?? context.tr('بدون ترجمة تلقائية'),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        trailing: chosen ? const Icon(Icons.check_circle_rounded) : null,
        onTap: () => closePage(context, (value: language)),
      );
    }

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .92,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.tr('لغة قراءة المنشورات'),
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    const CloseButton(),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
                  child: Text(
                    context.tr(
                      'تظهر المنشورات والردود باللغة اللي تختارها كلما توفرت ترجمة على جهازك. لغة التطبيق والرسائل الخاصة مش هتتغيّر.',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.55,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                const _OnlineSettings(),
                option(null),
                const Divider(height: 16),
                for (final language in AppLanguage.values) option(language),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnlineSettings extends ConsumerWidget {
  const _OnlineSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(onlineFactoryProvider) == null) {
      return const SizedBox.shrink();
    }
    final consent = ref.watch(onlineConsentProvider);
    final controller = ref.read(onlineConsentProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          key: const ValueKey('online-automatic'),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          title: Text(context.tr('السماح بالترجمة التلقائية عبر الإنترنت')),
          subtitle: Text(
            context.tr(
              'متصفحك هيرسل المنشورات والتعليقات اللي بتظهر لك مباشرة إلى MyMemory لو تعذّرت الترجمة على الجهاز. الخدمة بتشوف عنوان IP وممكن تحتفظ بالنصوص. الإذن للجلسة دي فقط.',
            ),
          ),
          value: consent.automatic,
          onChanged: controller.automatic,
        ),
        if (consent.manual)
          TextButton.icon(
            key: const ValueKey('online-revoke'),
            onPressed: controller.revoke,
            icon: const Icon(Icons.cloud_off_outlined, size: 18),
            label: Text(context.tr('إيقاف الترجمة عبر الإنترنت')),
          ),
        const Divider(),
      ],
    );
  }
}
