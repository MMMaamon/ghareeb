import 'package:flutter/material.dart';

/// Stacks two labelled choices at large type sizes instead of truncating a
/// language name, role or date range on a narrow screen.
class ChoicePair<T> extends StatelessWidget {
  const ChoicePair({
    super.key,
    required this.selected,
    required this.first,
    required this.second,
    required this.onChanged,
    this.compact = false,
  });

  final T selected;
  final (T, String) first;
  final (T, String) second;
  final ValueChanged<T> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final stacked =
        MediaQuery.textScalerOf(context).scale(14) > 20 &&
        MediaQuery.sizeOf(context).width < 560;
    return SegmentedButton<T>(
      direction: stacked ? Axis.vertical : Axis.horizontal,
      style: SegmentedButton.styleFrom(
        selectedForegroundColor: colors.onPrimaryContainer,
        selectedBackgroundColor: colors.primaryContainer,
        foregroundColor: colors.onSurfaceVariant,
        backgroundColor: colors.surface,
        textStyle: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 14 : 6,
          vertical: 6,
        ),
        minimumSize: Size(compact ? 84 : 0, 48),
        side: BorderSide(color: colors.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      showSelectedIcon: false,
      segments: [
        for (final choice in [first, second])
          ButtonSegment(
            value: choice.$1,
            label: Text(choice.$2, textAlign: TextAlign.center),
          ),
      ],
      selected: {selected},
      onSelectionChanged: (values) => onChanged(values.single),
    );
  }
}
