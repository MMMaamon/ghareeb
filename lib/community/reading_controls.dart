import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../translation/reading_language.dart';
import '../translation/reading_picker.dart';
import 'actions.dart';

/// Shown only while the alternate reading language is active.
class ReadingLanguageBar extends ConsumerWidget {
  const ReadingLanguageBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = ref.watch(readingLanguageProvider);
    if (target == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.primaryContainer.withValues(alpha: .46),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: const ValueKey('reading-change'),
              onTap: () => pickReadingLanguage(context, ref),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.translate_rounded,
                      size: 20,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Wrap(
                        spacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            context.tr('لغة القراءة'),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          Text(
                            target.nativeName,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.expand_more_rounded, size: 20),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('reading-off'),
            tooltip: context.tr('إيقاف الترجمة التلقائية'),
            onPressed: () => tryAction(
              context,
              () => ref.read(readingLanguageProvider.notifier).change(null),
            ),
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

/// A manual preview never changes the feed until this action is invoked.
class ApplyReadingLanguage extends ConsumerWidget {
  const ApplyReadingLanguage(this.target, {super.key, this.inline = false});
  final bool inline;
  final AppLanguage target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(readingLanguageProvider) == target;
    return OutlinedButton.icon(
      key: inline ? null : const ValueKey('reading-apply'),
      icon: Icon(
        active ? Icons.close_rounded : Icons.auto_stories_outlined,
        size: 19,
      ),
      label: Text(
        active
            ? context.tr('إيقاف ترجمة المنشورات')
            : context.tr('ترجمة المنشورات إلى {0}', [target.nativeName]),
      ),
      onPressed: () => tryAction(context, () async {
        await ref
            .read(readingLanguageProvider.notifier)
            .change(active ? null : target);
        if (!inline && context.mounted) closePage(context);
      }),
    );
  }
}
