import 'package:flutter/material.dart';

import '../l10n/catalog.dart';
import '../navigation/page_actions.dart';
import 'palette.dart';

Future<AppPalette?> pickPalette(
  BuildContext context, {
  required AppPalette current,
  required bool temporary,
}) => showPageSheet<AppPalette>(
  context: context,
  constraints: const BoxConstraints(maxWidth: 460),
  builder: (context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      tr('ألوان التطبيق'),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ),
                const CloseButton(),
              ],
            ),
            Text(
              temporary
                  ? tr('اختار لون الأزرار والتبويبات للجلسة دي بس.')
                  : tr(
                      'اختار لون الأزرار والتبويبات. اختيارك هيتحفظ على الجهاز ده.',
                    ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            for (final palette in AppPalette.values)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _PaletteTile(palette, selected: current == palette),
              ),
          ],
        ),
      ),
    );
  },
);

class _PaletteTile extends StatelessWidget {
  const _PaletteTile(this.palette, {required this.selected});
  final AppPalette palette;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = palette.scheme(dark);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? colors.primaryContainer : palette.backdrop(dark),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('palette-${palette.name}'),
          onTap: () => closePage(context, palette),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SizedBox.square(
                    dimension: 40,
                    child: Icon(
                      Icons.palette_outlined,
                      color: colors.onPrimary,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    palette.label,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: selected
                          ? colors.onPrimaryContainer
                          : colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
