import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/privacy/trial_store.dart';
import 'package:ghareeb/styles/appearance.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:ghareeb/styles/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

class _ReadOnly extends Fake implements SharedPreferences {
  @override
  Object? get(String key) => 'berry';
  @override
  Future<bool> setString(String key, String value) async => false;
  @override
  Future<void> reload() async {}
}

ProviderContainer _scope(SharedPreferences store, {String prefix = 'ghareeb'}) {
  final scope = ProviderContainer(
    overrides: [
      localStoreProvider.overrideWithValue(store),
      memberStoragePrefixProvider.overrideWithValue(prefix),
    ],
  );
  addTearDown(scope.dispose);
  return scope;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  test('Palettes preserve contrast on cards, selected tabs and actions', () {
    for (final dark in [false, true]) {
      final accents = <Color>{};
      for (final palette in AppPalette.values) {
        final scheme = ghareebTheme(dark, palette: palette).colorScheme;
        accents.add(scheme.primary);
        for (final pair in [
          (scheme.onPrimary, scheme.primary),
          (scheme.primary, scheme.surface),
          (scheme.onSurface, palette.backdrop(dark)),
          (scheme.onSurfaceVariant, scheme.surface),
          (scheme.onPrimaryContainer, scheme.primaryContainer),
          (scheme.onSecondaryContainer, scheme.secondaryContainer),
        ]) {
          final a = pair.$1.computeLuminance() + .05;
          final b = pair.$2.computeLuminance() + .05;
          expect(
            a > b ? a / b : b / a,
            greaterThanOrEqualTo(4.5),
            reason: '${palette.name}, dark=$dark, $pair',
          );
        }
      }
      expect(accents.length, AppPalette.values.length);
    }
    expect(ghareebTheme(false).colorScheme.primary, const Color(0xff5946e3));
    expect(ghareebTheme(true).colorScheme.primary, const Color(0xffb4adff));
  });

  test(
    'A bad palette does not change brightness or other installations',
    () async {
      SharedPreferences.setMockInitialValues({
        'ghareeb.appearance': 'dark',
        'ghareeb.palette': true,
      });
      final store = await SharedPreferences.getInstance();
      final owner = _scope(store);
      expect(owner.read(paletteProvider), AppPalette.violet);
      await owner.read(paletteProvider.notifier).change(AppPalette.teal);
      await store.reload();
      final reopened = _scope(store);
      expect(reopened.read(paletteProvider), AppPalette.teal);
      expect(reopened.read(appearanceProvider), ThemeMode.dark);
      expect(
        _scope(store, prefix: 'another').read(paletteProvider),
        AppPalette.violet,
      );
      final session = TrialStore();
      final guest = _scope(session);
      expect(guest.read(paletteProvider), AppPalette.violet);
      await guest.read(paletteProvider.notifier).change(AppPalette.berry);
      expect(guest.read(paletteProvider), AppPalette.berry);
      session.retire();
      expect(session.getKeys(), isEmpty);
      expect(store.get('ghareeb.palette'), 'teal');
      await reopened.read(paletteProvider.notifier).change(AppPalette.violet);
      await store.reload();
      expect(_scope(store).read(paletteProvider), AppPalette.violet);
      expect(store.get('ghareeb.appearance'), 'dark');
    },
  );

  test('A storage failure leaves the previous palette visible', () async {
    final owner = _scope(_ReadOnly());
    await expectLater(
      owner.read(paletteProvider.notifier).change(AppPalette.teal),
      throwsA(isA<CommunityError>().having((e) => e.code, 'code', 'gh_store')),
    );
    expect(owner.read(paletteProvider), AppPalette.berry);
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets('Palette repaints actions and preserves navigation at $width', (
      t,
    ) async {
      await launch(t, width, scale: width < 400 ? 1.35 : 1);
      final mobile = width < 400;
      if (mobile) await press(t, find.text('شخصيتي'));
      final trigger = find.byTooltip('مظهر التطبيق');
      final scope = ProviderScope.containerOf(
        t.element(trigger),
        listen: false,
      );
      final board = scope.read(communityProvider).requireValue;
      await press(t, trigger);
      await press(t, key('palette-open'));
      expect(find.text('توت دافئ'), findsOneWidget);
      expect(find.text('بنفسجي غريب'), findsOneWidget);
      await press(t, key('palette-teal'));
      expect(scope.read(paletteProvider), AppPalette.teal);
      expect(
        Theme.of(t.element(trigger)).colorScheme.primary,
        AppPalette.teal.accent(false),
      );
      expect(scope.read(communityProvider).requireValue, same(board));
      if (mobile) expect(find.text('المظهر'), findsOneWidget);
      await press(t, trigger);
      await press(
        t,
        find.widgetWithText(CheckedPopupMenuItem<ThemeMode>, 'داكن'),
      );
      expect(
        Theme.of(t.element(trigger)).colorScheme.primary,
        AppPalette.teal.accent(true),
      );
      await press(t, trigger);
      await press(t, key('palette-open'));
      await press(t, key('palette-violet'));
      expect(
        Theme.of(t.element(trigger)).colorScheme.primary,
        AppPalette.violet.accent(true),
      );
      expect(t.takeException(), isNull);
    });
  }
}
