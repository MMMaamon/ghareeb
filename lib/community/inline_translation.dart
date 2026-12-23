import 'package:flutter/material.dart';

import '../data/models.dart';
import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../translation/language_choice.dart';
import 'discussion_translation.dart';
import 'reading_controls.dart';

enum InlineMode {
  original,
  waiting,
  translated,
  machine,
  same,
  unavailable,
  offer,
}

/// Place the action outside the tappable post, so even the first tap can
/// switch languages without opening a route or changing the scroll position.
class InlineTranslation extends StatelessWidget {
  const InlineTranslation({
    super.key,
    required this.entry,
    required this.id,
    this.chooseSource,
    required this.onDark,
    required this.mode,
    required this.source,
    required this.target,
    required this.options,
    required this.toggle,
    required this.toggleOptions,
    required this.select,
    required this.dismiss,
  });

  final Entry? entry;
  final String id;
  final ValueChanged<AppLanguage?>? chooseSource;
  final AppLanguage? source, target;
  final InlineMode mode;
  final bool onDark, options;
  bool get waiting => mode == InlineMode.waiting;
  bool get failed =>
      mode == InlineMode.same ||
      mode == InlineMode.unavailable ||
      mode == InlineMode.offer;
  final VoidCallback toggle, toggleOptions, dismiss;
  final ValueChanged<AppLanguage> select;

  String _action(BuildContext context) => switch (mode) {
    InlineMode.waiting || InlineMode.offer => context.tr('إلغاء'),
    InlineMode.unavailable => context.tr('إعادة المحاولة'),
    InlineMode.translated || InlineMode.machine => context.tr('عرض الأصل'),
    InlineMode.original || InlineMode.same => context.tr('عرض الترجمة'),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = onDark ? Colors.white : theme.colorScheme.onSurfaceVariant;
    final style = TextButton.styleFrom(
      foregroundColor: ink,
      textStyle: theme.textTheme.labelMedium?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      minimumSize: const Size(44, 44),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.zero,
      alignment: AlignmentDirectional.centerStart,
    );
    final chosen = target;
    final thread = entry;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            if (waiting) ...[
              SizedBox.square(
                dimension: 14,
                child: CircularProgressIndicator(color: ink, strokeWidth: 2),
              ),
              Text(
                context.tr('جارٍ الترجمة…'),
                style: theme.textTheme.bodySmall?.copyWith(color: ink),
              ),
            ],
            TextButton(
              key: ValueKey('reading-toggle-$id'),
              style: style,
              onPressed: mode == InlineMode.offer ? dismiss : toggle,
              child: Text(_action(context)),
            ),
            if (chosen != null && !waiting)
              Semantics(
                expanded: options,
                hint: context.tr('تغيير لغة الترجمة'),
                child: TextButton(
                  key: ValueKey('reading-target-$id'),
                  style: style,
                  onPressed: toggleOptions,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          mode == InlineMode.machine
                              ? context.tr('ترجمة آلية إلى {0}', [
                                  chosen.nativeName,
                                ])
                              : chosen.nativeName,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                      Icon(
                        options
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 17,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (failed && mode != InlineMode.offer)
          Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    context.tr(
                      mode == InlineMode.same
                          ? 'اختار لغة مختلفة عشان تشوف الترجمة.'
                          : chooseSource != null
                          ? 'الترجمة غير متاحة على الجهاز. جرّب جملة أبسط أو اختار لغة النص.'
                          : 'الترجمة التلقائية غير متاحة لهذا النص.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: ink,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: context.tr('إغلاق الترجمة'),
                onPressed: dismiss,
                color: ink,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
        if (chosen != null &&
            chooseSource != null &&
            (options || (failed && source == null)))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: LanguageChoice(
              source: true,
              value: source,
              onChanged: chooseSource!,
            ),
          ),
        if (chosen != null && options)
          Material(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('لغة الترجمة'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final language in AppLanguage.values)
                        if (language != source)
                          ChoiceChip(
                            key: ValueKey(
                              'reading-choice-$id-${language.code}',
                            ),
                            selected: language == chosen && !failed,
                            label: Text(language.nativeName),
                            onSelected: (_) => language == chosen && !failed
                                ? toggleOptions()
                                : select(language),
                          ),
                    ],
                  ),
                  if (thread != null) ...[
                    const Divider(height: 16),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (!failed)
                          ApplyReadingLanguage(
                            chosen,
                            key: ValueKey('reading-all-$id'),
                            inline: true,
                          ),
                        DiscussionReaderButton(
                          key: ValueKey('reading-reader-$id'),
                          entry: thread,
                          target: chosen,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
