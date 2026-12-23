import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/language_controller.dart';
import 'package:ghareeb/privacy/session_mode.dart';
import 'package:ghareeb/translation/reading_language.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

class _Board implements CommunityRepository {
  String member = 'a';
  @override
  bool get demo => false;
  @override
  Future<Json> load() async => {
    'me': {
      'id': member,
      'name': 'قارئ',
      'avatar': 1,
      'created_at': '2026-01-01',
      'points': 0,
    },
  };
  @override
  Future<void> mutate(String name, Json params) async => fail('Remote write');
}

class _DelayedStore extends Fake implements SharedPreferences {
  final done = Completer<bool>();
  @override
  Object? get(String key) => null;
  @override
  Future<bool> setString(String key, String value) => done.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  Future<ProviderContainer> open(
    CommunityRepository board,
    SharedPreferences store, {
    bool guest = false,
  }) async {
    final scope = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(board),
        localStoreProvider.overrideWithValue(store),
        temporarySessionProvider.overrideWithValue(guest),
      ],
    );
    addTearDown(scope.dispose);
    await scope.read(communityProvider.future);
    return scope;
  }

  test(
    'Read preferences stay scoped to the member and out of guest sessions',
    () async {
      const keyA = 'ghareeb.readingLanguage.a';
      SharedPreferences.setMockInitialValues({keyA: 'ko'});
      final store = await SharedPreferences.getInstance();
      final board = _Board();
      final scope = await open(board, store);
      final guest = await open(board, store, guest: true);
      expect(scope.read(readingLanguageProvider), AppLanguage.korean);
      expect(guest.read(readingLanguageProvider), isNull);
      await guest
          .read(readingLanguageProvider.notifier)
          .change(AppLanguage.spanish);
      expect(guest.read(readingLanguageProvider), AppLanguage.spanish);
      board.member = 'b';
      await scope.read(communityProvider.notifier).refresh();
      expect(scope.read(readingLanguageProvider), isNull);
      await scope
          .read(readingLanguageProvider.notifier)
          .change(AppLanguage.french);
      expect(store.getString(keyA), 'ko');
      expect(store.getString('ghareeb.readingLanguage.b'), 'fr');
      expect(store.getKeys(), hasLength(2));
    },
  );

  test(
    'A completed write cannot activate a previous reader’s choice',
    () async {
      final board = _Board();
      final store = _DelayedStore();
      final scope = await open(board, store);
      final save = scope
          .read(readingLanguageProvider.notifier)
          .change(AppLanguage.turkish);
      board.member = 'b';
      await scope.read(communityProvider.notifier).refresh();
      expect(scope.read(readingLanguageProvider), isNull);
      store.done.complete(true);
      await save;
      expect(scope.read(readingLanguageProvider), isNull);
    },
  );

  test(
    'Device erasure removes only the local member’s reading preference',
    () async {
      SharedPreferences.setMockInitialValues({
        'ghareeb.readingLanguage.other': 'de',
      });
      final store = await SharedPreferences.getInstance();
      final board = DemoRepository(store);
      await board.mutate('gh_join', {
        'p_birth': '1996-04-05',
        'p_avatar': 2,
        'p_alias': aliases[2],
      });
      final scope = await open(board, store);
      expect(scope.read(readingLanguageProvider), isNull);
      await scope
          .read(readingLanguageProvider.notifier)
          .change(AppLanguage.french);
      expect(store.getString('ghareeb.readingLanguage.me'), 'fr');
      await board.eraseDeviceData(await board.deviceData());
      expect(store.get('ghareeb.readingLanguage.me'), isNull);
      expect(store.getString('ghareeb.readingLanguage.other'), 'de');
    },
  );

  testWidgets(
    'Choose, cancel and switch off from appearance without changing the app locale',
    (t) async {
      final board = await launch(t, 320, scale: 1.35);
      Future<void> show() async {
        await press(t, find.byTooltip('مظهر التطبيق'));
        await press(t, key('reading-language-menu'));
      }

      const choice = 'ghareeb.readingLanguage.me';
      await show();
      await press(t, key('reading-language-fr'));
      expect(board.prefs.getString(choice), 'fr');
      expect(board.prefs.get(LanguageController.key), isNull);
      await show();
      expect(t.widget<ListTile>(key('reading-language-fr')).selected, isTrue);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(board.prefs.getString(choice), 'fr');
      await show();
      await press(t, key('reading-language-off'));
      expect(board.prefs.get(choice), isNull);
      expect(t.takeException(), isNull);
    },
  );
}
