import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/discovery/consent.dart';
import 'package:ghareeb/discovery/suggestion_card.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

class _ToggleStore implements CommunityRepository {
  _ToggleStore(this.delegate, {this.demo = true});
  final DemoRepository delegate;
  bool reject = false;

  @override
  final bool demo;

  @override
  Future<Json> load() => delegate.load();

  @override
  Future<void> mutate(String name, Json params) async {
    if (reject) throw const CommunityError('gh_store');
    await delegate.mutate(name, params);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  late SharedPreferences prefs;
  late DemoRepository db;
  late DateTime now;

  Future<void> seed() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime(2026, 12, 17, 15);
    db = DemoRepository(prefs, clock: () => now);
    await db.mutate('gh_join', {
      'p_birth': '1996-04-05',
      'p_avatar': 1,
      'p_alias': aliases[1],
    });
    for (final (i, option) in ['ask', 'message', 'later'].indexed) {
      now = DateTime(2026, 12, 17 + i, 15);
      await db.mutate('gh_answer_scenario', {
        'p_day': dayIdFor(now),
        'p_option': option,
        'p_note': 'شرح خاص',
      });
    }
  }

  Future<void> opt(bool enabled) =>
      db.mutate('gh_discovery', {'p_enabled': enabled});
  Future<Community> load() async => Community.fromJson(await db.load());

  test(
    'opt-in is separate from ordinary activity and withdrawal survives reopen',
    () async {
      await seed();
      expect(Community.fromJson({}).discoverable, isFalse);
      expect((await load()).discoverable, isFalse);
      expect((await load()).suggestions, isEmpty);
      expect((await load()).threads, hasLength(10));
      await opt(true);
      expect((await load()).suggestions.single.memberId, 'm2');
      await db.mutate('gh_block', {'p_member': 'm2', 'p_blocked': true});
      expect((await load()).suggestions, isEmpty);
      await db.mutate('gh_block', {'p_member': 'm2', 'p_blocked': false});
      expect((await load()).suggestions.single.memberId, 'm2');
      await opt(false);
      await prefs.reload();
      db = DemoRepository(prefs, clock: () => now);
      expect((await load()).discoverable, isFalse);
      expect((await load()).suggestions, isEmpty);
      expect((await load()).threads, hasLength(10));
      expect((await load()).scenario?.mine?.optionId, 'later');
    },
  );

  Future<void> panel(WidgetTester tester, _ToggleStore store) async {
    tester.view.physicalSize = const Size(320, 750);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(store),
          localStoreProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ghareebTheme(true),
          home: const Scaffold(
            body: SingleChildScrollView(child: DiscoveryPanel()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'failed change retains consent, withdrawal removes the visible card',
    (tester) async {
      await seed();
      final store = _ToggleStore(db)..reject = true;
      await panel(tester, store);
      expect(
        find.textContaining('وموقف اختلفتوا فيه لو موجود'),
        findsOneWidget,
      );
      expect(find.text('مواقف جمعتكم'), findsNothing);
      await press(tester, key('discovery-toggle'));
      expect(find.textContaining('تعذّر الحفظ'), findsOneWidget);
      expect(tester.widget<Switch>(key('discovery-toggle')).value, isFalse);
      expect(find.byType(SuggestionCard), findsNothing);
      store.reject = false;
      await press(tester, key('discovery-toggle'));
      expect(find.byType(SuggestionCard), findsOneWidget);
      expect(find.textContaining('شرح خاص'), findsNothing);
      expect(find.text('شخصية وهمية'), findsOneWidget);
      expect(find.text('مواقف جمعتكم'), findsOneWidget);
      expect(find.textContaining('واختلفتوا في «وقت الصحاب»'), findsOneWidget);
      expect(
        tester.getTopLeft(find.textContaining('أبعتله اعتذار دلوقتي')).dy,
        lessThan(tester.getTopLeft(find.text('شخصية وهمية')).dy),
      );
      await press(tester, key('suggestion-author-m2'));
      expect(key('author-page'), findsOneWidget);
      expect(find.textContaining('شرح خاص'), findsNothing);
      await press(tester, key('author-close'));
      await press(tester, key('discovery-toggle'));
      expect(find.byType(SuggestionCard), findsNothing);
      expect((await load()).discoverable, isFalse);
    },
  );

  testWidgets(
    'server board is clearly separated from the simulated experience',
    (tester) async {
      await seed();
      await opt(true);
      await panel(tester, _ToggleStore(db, demo: false));
      expect(find.byType(SuggestionCard), findsOneWidget);
      expect(key('start-walkthrough'), findsNothing);
      expect(find.text('شخصية وهمية'), findsNothing);
    },
  );

  testWidgets(
    'only opted-in viewers see actionable counts as older days expire',
    (t) async {
      await seed();
      now = DateTime(2027, 1, 16);
      await panel(t, _ToggleStore(db));
      expect(find.textContaining('فاضل موقف'), findsNothing);
      await press(t, key('discovery-toggle'));
      expect(find.textContaining('فاضل موقف مختلف'), findsOneWidget);
      final scope = ProviderScope.containerOf(
        t.element(key('discovery-toggle')),
        listen: false,
      );
      now = DateTime(2027, 1, 17);
      await scope.read(communityProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(find.textContaining('فاضل موقفين مختلفين'), findsOneWidget);
      now = DateTime(2027, 1, 18);
      await scope.read(communityProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(find.textContaining('اختار تصرّف في ٣ مواقف'), findsOneWidget);
      expect(find.textContaining('شرح خاص'), findsNothing);
    },
  );
}
