import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/personalization/private_space.dart';
import 'package:ghareeb/privacy/session_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'demo_test.dart' show fails;
import 'demo_migration_test.dart' show legacyBoard, v1, v2;
import 'widget_helpers.dart';

class _Fails extends Fake implements SharedPreferences {
  final data = <String, Object>{v2: 'active', DemoShelf.notebook.key: 'old'};
  int reloads = 0;
  @override
  Object? get(String key) => data[key];
  @override
  Future<bool> setString(String key, String value) async {
    data[key] = value;
    return false;
  }

  @override
  Future<void> reload() async {
    reloads++;
    data[DemoShelf.notebook.key] = 'old';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  test(
    'An earlier consent cannot erase newer notes, and reset removes both preferences',
    () async {
      SharedPreferences.setMockInitialValues({v1: legacyBoard()});
      final prefs = await SharedPreferences.getInstance();
      final db = DemoRepository(prefs);
      final summary = await db.deviceData();
      await db.saveShelf(DemoShelf.look, null, 'berry.quiet');
      await db.saveShelf(
        DemoShelf.notebook,
        null,
        '[{"text":"hello","created":"2026-12-17"}]',
      );
      await expectLater(db.eraseDeviceData(summary), fails('gh_changed'));
      final updated = await db.deviceData();
      expect(updated.notes, 1);
      await db.eraseDeviceData(updated);
      expect(prefs.get(DemoShelf.notebook.key), isNull);
      expect(prefs.get(DemoShelf.look.key), isNull);
      await expectLater(
        db.saveShelf(DemoShelf.notebook, null, '[]'),
        fails('gh_forbidden'),
      );
    },
  );

  test('Stale and failed writes leave existing notes intact', () async {
    final failing = _Fails();
    final db = DemoRepository(failing);
    await expectLater(
      db.saveShelf(DemoShelf.notebook, null, 'new'),
      fails('gh_changed'),
    );
    await expectLater(
      db.saveShelf(DemoShelf.notebook, 'old', 'new'),
      fails('gh_store'),
    );
    expect(failing.get(DemoShelf.notebook.key), 'old');
    expect(failing.reloads, 3);
  });

  test(
    'No personalization for temporary trials or connected namespaces',
    () async {
      SharedPreferences.setMockInitialValues({v1: legacyBoard()});
      final repo = DemoRepository(await SharedPreferences.getInstance());
      for (final override in [
        temporarySessionProvider.overrideWithValue(true),
        memberStoragePrefixProvider.overrideWithValue('remote'),
      ]) {
        final scope = ProviderContainer(
          overrides: [repositoryProvider.overrideWithValue(repo), override],
        );
        addTearDown(scope.dispose);
        await scope.read(communityProvider.future);
        expect(scope.read(privateSpaceEnabled), false);
        expect(scope.read(lookProvider), originalLook);
      }
    },
  );

  for (final width in [320.0, 1280.0]) {
    testWidgets('Private cover and notebook never reach the board at $width', (
      t,
    ) async {
      final repo = await launch(t, width, scale: width == 320 ? 1.35 : 1);
      final prefs = repo.prefs;
      final original = prefs.get(v2);
      await press(t, find.text('شخصيتي'));
      await press(t, key('profile-look'));
      await press(t, find.widgetWithText(ChoiceChip, 'توت'));
      await press(t, find.widgetWithText(ChoiceChip, 'رايق'));
      expect(prefs.get(DemoShelf.look.key), isNull);
      await press(t, find.text('حفظ الغلاف'));
      expect(prefs.get(DemoShelf.look.key), 'berry.quiet');
      expect(find.text('رايق'), findsOneWidget);
      await press(t, key('profile-look'));
      await press(t, find.text('رجّع الشكل الأصلي'));
      await press(t, find.text('حفظ الغلاف'));
      expect(prefs.get(DemoShelf.look.key), isNull);
      expect(find.text('رايق'), findsNothing);
      await press(t, key('profile-notes'));
      expect(key('note-body'), findsNothing);
      expect(find.textContaining('من غير تشفير'), findsOneWidget);
      await press(t, find.text('افتح دفتري'));
      const note = 'بكرة هاجرب أسمع أكتر';
      await t.enterText(key('note-body'), note);
      await t.pumpAndSettle();
      expect(prefs.get(DemoShelf.notebook.key), isNull);
      await press(t, find.text('حفظ الملاحظة'));
      expect(prefs.getString(DemoShelf.notebook.key), contains(note));
      expect(prefs.get(v2), original);
      expect(jsonEncode(await repo.load()), isNot(contains(note)));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text(note), findsNothing);
      await press(t, key('profile-notes'));
      expect(find.text(note), findsNothing);
      await press(t, find.text('افتح دفتري'));
      expect(find.text(note), findsOneWidget);
      await press(t, find.byTooltip('مسح الملاحظة'));
      await press(t, find.text('إلغاء'));
      expect(find.text(note), findsOneWidget);
      await press(t, find.byTooltip('مسح الملاحظة'));
      await press(t, find.text('مسح الملاحظة'));
      expect(find.text(note), findsNothing);
      expect(prefs.get(DemoShelf.notebook.key), isNull);
      expect(t.takeException(), isNull);
    });
  }
}
