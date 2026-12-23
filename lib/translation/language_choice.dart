import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';

class LanguageChoice extends StatelessWidget {
  const LanguageChoice({
    super.key,
    required this.source,
    required this.value,
    required this.onChanged,
    this.fixed = false,
    this.allowAuto = true,
  });

  final bool source, fixed, allowAuto;
  final AppLanguage? value;
  final ValueChanged<AppLanguage?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final title = source ? context.tr('لغة النص') : context.tr('لغة الترجمة');
    final choice = await showPageSheet<({AppLanguage? language})>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (ctx) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
                trailing: const CloseButton(),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final lang in [
                        if (source && allowAuto) null,
                        ...AppLanguage.values,
                      ])
                        ListTile(
                          key: ValueKey(
                            'translate-language-${lang?.code ?? "auto"}',
                          ),
                          selected: lang == value,
                          leading: lang == null
                              ? const Icon(Icons.auto_awesome_outlined)
                              : SizedBox(
                                  width: 32,
                                  child: Text(lang.code.toUpperCase()),
                                ),
                          title: Text(
                            lang?.nativeName ?? ctx.tr('تعرّف تلقائي'),
                          ),
                          trailing: lang == value
                              ? const Icon(Icons.check_circle_rounded)
                              : null,
                          onTap: () => closePage(ctx, (language: lang)),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (context.mounted && choice != null) onChanged(choice.language);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final label = source ? context.tr('من') : context.tr('إلى');
    final name = value?.nativeName ?? context.tr('تعرّف تلقائي');
    final radius = BorderRadius.circular(15);
    return Material(
      color: source ? c.surfaceContainerLow : c.primaryContainer,
      borderRadius: radius,
      child: InkWell(
        key: ValueKey(source ? 'translate-source' : 'translate-target'),
        borderRadius: radius,
        onTap: fixed ? null : () => _pick(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: source
                            ? c.onSurfaceVariant
                            : c.onPrimaryContainer,
                      ),
                    ),
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: source ? c.onSurface : c.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              if (!fixed)
                Icon(
                  Icons.expand_more_rounded,
                  size: 19,
                  color: source ? c.onSurfaceVariant : c.onPrimaryContainer,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
