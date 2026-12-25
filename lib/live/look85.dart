part of 'network.dart';

const _modes85 = {
  ThemeMode.system: (Icons.brightness_auto_outlined, 'حسب الجهاز'),
  ThemeMode.light: (Icons.light_mode_outlined, 'فاتح'),
  ThemeMode.dark: (Icons.dark_mode_outlined, 'داكن'),
};

/// Light or dark, and the accent, for this device only. The choice is never
/// part of a persona and never sent anywhere.
Future<void> _openLook85(BuildContext context) async {
  if (!canOpenPage(context)) return;
  await showPageSheet<void>(
    context: context,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (_) => const _Look85(),
  );
}

/// The way in from the account page. It says what is chosen now.
class _LookTile85 extends ConsumerWidget {
  const _LookTile85();
  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    key: const ValueKey('look85-open'),
    leading: const Icon(Icons.palette_outlined),
    title: Text(context.tr('المظهر')),
    subtitle: Text(
      '${context.tr(_modes85[ref.watch(appearanceProvider)]!.$2)} · '
      '${ref.watch(paletteProvider).label}',
    ),
    onTap: () => _openLook85(context),
  );
}

class _Look85 extends ConsumerWidget {
  const _Look85();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appearanceProvider);
    final chosen = ref.watch(paletteProvider);
    final theme = Theme.of(context), c = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final scale = MediaQuery.textScalerOf(context).scale(1);

    Widget choice({
      required Key id,
      required bool selected,
      required Widget mark,
      required String name,
      required VoidCallback tap,
      required bool wide,
    }) {
      final label = Text(
        name,
        textAlign: wide ? TextAlign.start : TextAlign.center,
        style: TextStyle(
          color: selected ? c.onPrimaryContainer : c.onSurface,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          height: 1.4,
        ),
      );
      return Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? c.primaryContainer : c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected ? c.primary : c.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: id,
            onTap: tap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
              child: wide
                  ? Row(
                      children: [
                        mark,
                        const SizedBox(width: 12),
                        Expanded(child: label),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [mark, const SizedBox(height: 7), label],
                    ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        child: LayoutBuilder(
          builder: (context, box) {
            // Three side by side, or one under another when words are large.
            final wide = box.maxWidth < 300 * scale;
            Widget three(List<Widget> items) => wide
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: item,
                        ),
                    ],
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, item) in items.indexed) ...[
                          if (i > 0) const SizedBox(width: 9),
                          Expanded(child: item),
                        ],
                      ],
                    ),
                  );
            Widget heading(String text) => Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Semantics(
                header: true,
                child: Text(text, style: theme.textTheme.titleMedium),
              ),
            );
            return Column(
              key: const ValueKey('look85'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading(context.tr('المظهر')),
                three([
                  for (final MapEntry(key: value, value: (icon, name))
                      in _modes85.entries)
                    choice(
                      id: ValueKey('look85-${value.name}'),
                      wide: wide,
                      selected: mode == value,
                      name: context.tr(name),
                      mark: Icon(
                        icon,
                        color: mode == value ? c.primary : c.onSurfaceVariant,
                      ),
                      tap: () => tryAction(
                        context,
                        () =>
                            ref.read(appearanceProvider.notifier).change(value),
                      ),
                    ),
                ]),
                const SizedBox(height: 20),
                heading(context.tr('ألوان التطبيق')),
                three([
                  for (final palette in AppPalette.values)
                    choice(
                      id: ValueKey('look85-${palette.name}'),
                      wide: wide,
                      selected: chosen == palette,
                      name: palette.label,
                      mark: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: palette.accent(dark),
                          shape: BoxShape.circle,
                        ),
                        child: chosen == palette
                            ? Icon(
                                Icons.check_rounded,
                                size: 20,
                                color: palette.scheme(dark).onPrimary,
                              )
                            : null,
                      ),
                      tap: () => tryAction(
                        context,
                        () =>
                            ref.read(paletteProvider.notifier).change(palette),
                      ),
                    ),
                ]),
                const SizedBox(height: 14),
                Text(
                  context.tr(
                    'اختار لون الأزرار والتبويبات. اختيارك هيتحفظ على الجهاز ده.',
                  ),
                  style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
                ),
                if (ref.watch(liveProvider.select((s) => s.me != null))) ...[
                  const SizedBox(height: 8),
                  const _NamesSwitch91(),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
