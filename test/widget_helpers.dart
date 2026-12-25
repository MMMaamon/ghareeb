import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A device whose reader chose to read without nicknames. These pages show
/// only what was said, and must never let a name slip.
const nameless91 = <String, Object>{'ghareeb.names91': 'hidden'};

/// Exercise the same Arabic glyph metrics and wrapping as the app.
Future<void> loadFonts() async {
  await (FontLoader('Arabic')
        ..addFont(rootBundle.load('assets/fonts/NotoSansArabic-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/NotoSansArabic-Bold.ttf')))
      .load();
  await (FontLoader('Roboto')
        ..addFont(rootBundle.load('assets/fonts/roboto-regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/roboto-bold.ttf')))
      .load();
}

Future<DemoRepository> launch(
  WidgetTester tester,
  double width, {
  bool join = true,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 860);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final db = DemoRepository(prefs);
  if (join) {
    await db.mutate('gh_join', {
      'p_birth': '1996-04-05',
      'p_avatar': 2,
      'p_alias': aliases[2],
    });
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(db),
        localStoreProvider.overrideWithValue(prefs),
      ],
      child: const GhareebApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Future<void> press(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

Finder key(String id) => find.byKey(ValueKey(id));
