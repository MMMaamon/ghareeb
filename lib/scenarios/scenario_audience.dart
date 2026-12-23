import 'package:flutter/material.dart';

import '../l10n/messages.dart';

/// The explanation is a temporary draft until the writer opts in.
/// The preview repeats the exact audience beside the outgoing answer.
class ScenarioAudience extends StatelessWidget {
  const ScenarioAudience({
    super.key,
    required this.demo,
    required this.hasReason,
    required this.includeReason,
    this.onChanged,
  });

  final bool demo, hasReason, includeReason;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final audience = demo
        ? context.tr('إجابتك على جهازك بس. الردود أمثلة خيالية.')
        : context.tr(
            'اللي جاوبوا على موقف النهارده ممكن يشوفوا اختيارك ولقبك، حتى لو قافل «شبهك».',
          );
    final private = !includeReason;
    final style = TextStyle(
      color: colors.onSurfaceVariant,
      fontSize: 14,
      height: 1.55,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            audience,
            key: const ValueKey('scenario-audience'),
            style: style,
          ),
          if (hasReason || onChanged != null) ...[
            if (onChanged != null)
              CheckboxListTile(
                key: const ValueKey('scenario-share-note'),
                value: includeReason,
                onChanged: hasReason
                    ? (value) => onChanged!(value == true)
                    : null,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  demo
                      ? context.tr('أضيف السبب لإجابتي في التجربة')
                      : context.tr('أشارك السبب مع اختياري'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (private || !demo)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      private ? Icons.lock_outline : Icons.people_outline,
                      size: 20,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          private
                              ? context.tr(
                                  'السبب خاص ومؤقت. بعد التأكيد هيتمسح من غير ما يتبعت.',
                                )
                              : context.tr(
                                  'السبب هيظهر مع اختيارك. بلاش أسماء أو بيانات تواصل.',
                                ),
                          style: style,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
