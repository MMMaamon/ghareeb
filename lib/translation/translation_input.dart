import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import 'text_panel.dart';

class TranslationInput extends StatelessWidget {
  const TranslationInput({
    super.key,
    required this.controller,
    required this.source,
    required this.target,
    required this.showSubmit,
    required this.onEdit,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final AppLanguage? source;
  final AppLanguage target;
  final bool showSubmit;
  final VoidCallback onEdit, onSubmit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const ValueKey('translation-input'),
        controller: controller,
        minLines: 3,
        maxLines: 6,
        maxLength: 1200,
        enableSuggestions: false,
        autocorrect: false,
        textDirection: controller.text.isEmpty
            ? null
            : contentDirection(controller.text, source),
        onChanged: (_) => onEdit(),
        decoration: InputDecoration(
          hintText: context.tr('الصق أو اكتب نصًا للترجمة'),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: context.tr('مسح النص'),
                  icon: const Icon(Icons.clear_rounded),
                  onPressed: () {
                    controller.clear();
                    onEdit();
                  },
                ),
        ),
      ),
      if (showSubmit)
        FilledButton.icon(
          key: const ValueKey('translation-run'),
          onPressed: controller.text.trim().isEmpty
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  onSubmit();
                },
          icon: const Icon(Icons.translate_rounded, size: 21),
          label: Text(context.tr('ترجمة إلى {0}', [target.nativeName])),
        ),
    ],
  );
}
