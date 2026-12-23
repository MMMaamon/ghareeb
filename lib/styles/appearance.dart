import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/actions.dart';
import '../community/state.dart';
import '../data/preferences.dart';
import '../data/repository.dart';
import '../l10n/language_picker.dart';
import '../l10n/messages.dart';
import '../privacy/session_mode.dart';
import '../translation/reading_picker.dart';
import '../translation/translate_button.dart';
import 'palette.dart';
import 'palette_picker.dart';

final appearanceProvider = NotifierProvider<Appearance, ThemeMode>(
  Appearance.new,
);

final paletteProvider = NotifierProvider<PaletteChoice, AppPalette>(
  PaletteChoice.new,
);

class Appearance extends DeviceAppearance<ThemeMode> {
  Appearance() : super('appearance', ThemeMode.values, ThemeMode.system);
}

class PaletteChoice extends DeviceAppearance<AppPalette> {
  PaletteChoice() : super('palette', AppPalette.values, AppPalette.violet);
}

/// Applied to the installation, including the welcome screen. The guest
/// scope provides an entirely separate store which expires with the trial.
abstract class DeviceAppearance<T extends Enum> extends Notifier<T> {
  DeviceAppearance(this._suffix, this._choices, this._fallback);
  final String _suffix;
  final List<T> _choices;
  final T _fallback;
  late String _key;
  bool _saving = false;

  @override
  T build() {
    _key = '${ref.watch(memberStoragePrefixProvider)}.$_suffix';
    final saved = ref.watch(localStoreProvider).get(_key);
    return _choices.where((item) => item.name == saved).firstOrNull ??
        _fallback;
  }

  Future<void> change(T value) async {
    if (_saving) throw const CommunityError('gh_busy');
    final store = ref.read(localStoreProvider);
    final key = _key;
    _saving = true;
    try {
      await persistPreference(store, () => store.setString(key, value.name));
      if (ref.mounted &&
          key == _key &&
          identical(store, ref.read(localStoreProvider))) {
        state = value;
      }
    } finally {
      _saving = false;
    }
  }
}

class AppearanceMenu extends ConsumerWidget {
  const AppearanceMenu({super.key, this.iconOnly = false});
  final bool iconOnly;

  static const options = {
    ThemeMode.system: (Icons.brightness_auto_outlined, 'حسب الجهاز'),
    ThemeMode.light: (Icons.light_mode_outlined, 'فاتح'),
    ThemeMode.dark: (Icons.dark_mode_outlined, 'داكن'),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appearanceProvider);
    final c = Theme.of(context).colorScheme;
    return PopupMenuButton<ThemeMode>(
      tooltip: context.tr('مظهر التطبيق'),
      initialValue: mode,
      onSelected: (next) => tryAction(
        context,
        () => ref.read(appearanceProvider.notifier).change(next),
      ),
      itemBuilder: (_) => [
        for (final MapEntry(key: value, value: item) in options.entries)
          CheckedPopupMenuItem(
            value: value,
            checked: value == mode,
            child: Row(
              children: [
                Icon(item.$1, size: 20),
                const SizedBox(width: 10),
                Flexible(child: Text(context.tr(item.$2))),
              ],
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<ThemeMode>(
          key: const ValueKey('language-menu'),
          onTap: () => pickLanguage(context, ref),
          child: Row(
            children: [
              Icon(Icons.language_rounded, color: c.primary, size: 22),
              const SizedBox(width: 10),
              Flexible(child: Text(context.tr('لغة التطبيق'))),
            ],
          ),
        ),
        PopupMenuItem<ThemeMode>(
          key: const ValueKey('reading-language-menu'),
          onTap: () => pickReadingLanguage(context, ref),
          child: Row(
            children: [
              Icon(Icons.menu_book_rounded, color: c.primary, size: 22),
              const SizedBox(width: 10),
              Flexible(child: Text(context.tr('لغة قراءة المنشورات'))),
            ],
          ),
        ),
        PopupMenuItem<ThemeMode>(
          key: const ValueKey('translate-menu'),
          onTap: () => showTranslator(context),
          child: Row(
            children: [
              Icon(Icons.translate_rounded, color: c.primary, size: 22),
              const SizedBox(width: 10),
              Flexible(child: Text(context.tr('ترجمة نص'))),
            ],
          ),
        ),
        PopupMenuItem<ThemeMode>(
          key: const ValueKey('palette-open'),
          onTap: () async {
            final current = ref.read(paletteProvider);
            final selected = await pickPalette(
              context,
              current: current,
              temporary: ref.read(temporarySessionProvider),
            );
            if (!context.mounted || selected == null || selected == current) {
              return;
            }
            await tryAction(
              context,
              () => ref.read(paletteProvider.notifier).change(selected),
            );
          },
          child: Row(
            children: [
              Icon(Icons.palette_outlined, color: c.primary, size: 22),
              const SizedBox(width: 10),
              Flexible(child: Text(context.tr('ألوان التطبيق'))),
            ],
          ),
        ),
      ],
      icon: iconOnly ? Icon(options[mode]!.$1, size: 23) : null,
      child: iconOnly
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(options[mode]!.$1, color: c.primary, size: 21),
                  const SizedBox(width: 6),
                  Text(
                    context.tr('المظهر'),
                    style: TextStyle(
                      color: c.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Icon(Icons.expand_more_rounded, color: c.primary, size: 19),
                ],
              ),
            ),
    );
  }
}
