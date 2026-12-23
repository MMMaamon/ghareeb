import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import 'language_choice.dart';

class TranslationPairSelector extends StatelessWidget {
  const TranslationPairSelector({
    super.key,
    required this.source,
    required this.target,
    required this.fixed,
    required this.onSource,
    required this.onTarget,
    this.allowAuto = true,
    this.onSwap,
  });
  final AppLanguage? source;
  final AppLanguage target;
  final bool fixed, allowAuto;
  final ValueChanged<AppLanguage?> onSource;
  final ValueChanged<AppLanguage> onTarget;
  final VoidCallback? onSwap;

  @override
  Widget build(BuildContext context) {
    final from = LanguageChoice(
      source: true,
      value: source,
      fixed: fixed,
      allowAuto: allowAuto,
      onChanged: onSource,
    );
    final to = LanguageChoice(
      source: false,
      value: target,
      onChanged: (value) {
        if (value != null) onTarget(value);
      },
    );
    return LayoutBuilder(
      builder: (context, box) {
        final stacked =
            box.maxWidth < MediaQuery.textScalerOf(context).scale(285);
        final swap = onSwap == null
            ? null
            : IconButton(
                key: const ValueKey('translation-swap'),
                tooltip: context.tr('تبديل اللغتين'),
                onPressed: onSwap,
                icon: Icon(
                  stacked ? Icons.swap_vert_rounded : Icons.swap_horiz_rounded,
                ),
              );
        if (stacked) {
          return Column(
            children: [from, swap ?? const SizedBox(height: 8), to],
          );
        }
        return Row(
          children: [
            Expanded(child: from),
            swap ??
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(Icons.arrow_forward_rounded, size: 19),
                ),
            Expanded(child: to),
          ],
        );
      },
    );
  }
}
