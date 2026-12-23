import 'package:flutter/material.dart';

import '../../l10n/messages.dart';

/// Keep the numeric fraction in reading order without embedding invisible
/// direction controls that cause CanvasKit to download fallback fonts.
class CharacterCounter extends StatelessWidget {
  const CharacterCounter(this.count, this.limit, {super.key});

  final int count;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      textDirection: Directionality.of(context),
      label: context.tr('{0} من {1} حرف', [count, limit]),
      excludeSemantics: true,
      child: Text(
        '$count / $limit',
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontSize: 13,
          color: count > limit ? colors.error : colors.onSurfaceVariant,
        ),
      ),
    );
  }
}
