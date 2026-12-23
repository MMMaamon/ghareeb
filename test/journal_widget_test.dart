import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/scenarios/journal.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

class _Session implements CommunityRepository {
  _Session(this.db);
  final DemoRepository db;
  bool expired = false;

  @override
  bool get demo => true;

  @override
  Future<Json> load() async => expired ? <String, dynamic>{} : await db.load();

  @override
  Future<void> mutate(String name, Json params) => db.mutate(name, params);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  late _Session session;
  late DateTime now;
  Future<void> seed() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    now = DateTime(2026, 12, 17, 15);
    session = _Session(DemoRepository(prefs, clock: () => now));
    await session.mutate('gh_join', {
      'p_birth': '1996-04-05',
      'p_avatar': 1,
      'p_alias': aliases[1],
    });
  }

  Future<void> answer(String option, String note) => session.mutate(
    'gh_answer_scenario',
    {'p_day': dayIdFor(now), 'p_option': option, 'p_note': note},
  );

  Future<void> open(WidgetTester t, {double width = 320}) async {
    t.view.physicalSize = Size(width, 680);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = width < 400 ? 1.35 : 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(session)],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ghareebTheme(width < 400),
          home: const Scaffold(
            body: SingleChildScrollView(child: JournalPanel()),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(
      t.getSize(key('journal-open')).shortestSide,
      greaterThanOrEqualTo(48),
    );
    expect(find.text('إجابتي الأولى'), findsNothing);
    await press(t, key('journal-open'));
    expect(
      Directionality.of(t.element(key('journal-list'))),
      TextDirection.rtl,
    );
  }

  testWidgets('answer today from an empty journal without discovery', (
    t,
  ) async {
    await seed();
    await open(t);
    expect(find.textContaining('لسه مفيش إجابات'), findsOneWidget);
    await press(t, key('journal-today'));
    await press(t, key('scenario-option-ask'));
    await press(t, key('scenario-preview'));
    await press(t, key('scenario-confirm'));
    expect(key('journal-today'), findsNothing);
    expect(key('journal-day-2026-12-17'), findsOneWidget);
    expect(find.text('أسأله إيه يناسبه'), findsNothing);
    expect((await session.load())['discoverable'], isFalse);
    expect(t.takeException(), isNull);
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets('compare repeated choices only on request at $width', (
      t,
    ) async {
      await seed();
      await answer('ask', 'إجابتي الأولى');
      now = DateTime(2026, 12, 31, 15);
      await answer('change', 'إجابتي التانية');
      await open(t, width: width);
      final first = key('journal-day-2026-12-17');
      final second = key('journal-day-2026-12-31');
      expect(t.getTopLeft(second).dy, lessThan(t.getTopLeft(first).dy));
      expect(find.text('أقترح مكان تاني'), findsNothing);
      expect(find.text('أسأله إيه يناسبه'), findsNothing);
      expect(find.text('إجابتي الأولى'), findsNothing);
      expect(find.text('إجابتي التانية'), findsNothing);
      await press(t, second);
      expect(find.text('أقترح مكان تاني'), findsOneWidget);
      expect(find.text('أسأله إيه يناسبه'), findsOneWidget);
      expect(find.text('إجابتي التانية'), findsOneWidget);
      expect(find.text('إجابتي الأولى'), findsNothing);
      await press(t, second);
      await press(t, first);
      expect(find.text('إجابتي الأولى'), findsOneWidget);
      expect(find.text('إجابتي التانية'), findsNothing);
      expect(find.text('أقترح مكان تاني'), findsNothing);
      await press(t, key('journal-close'));
      await press(t, key('journal-open'));
      expect(find.text('إجابتي الأولى'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('the open journal hides details when the member leaves', (
    t,
  ) async {
    await seed();
    await answer('ask', 'إجابتي الأولى');
    await open(t);
    await press(t, key('journal-day-2026-12-17'));
    expect(find.text('إجابتي الأولى'), findsOneWidget);
    final scope = ProviderScope.containerOf(
      t.element(find.byType(JournalPanel)),
      listen: false,
    );
    session.expired = true;
    await scope.read(communityProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(find.text('إجابتي الأولى'), findsNothing);
    expect(key('journal-open'), findsNothing);
    expect(key('journal-day-2026-12-17'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('session changes also hide a pending answer inside the journal', (
    t,
  ) async {
    await seed();
    await open(t);
    await press(t, key('journal-today'));
    await press(t, key('scenario-option-ask'));
    await t.enterText(key('scenario-note'), 'مسوّدة تخصني');
    await press(t, key('scenario-share-note'));
    await press(t, key('scenario-preview'));
    expect(find.text('مسوّدة تخصني'), findsOneWidget);
    final scope = ProviderScope.containerOf(
      t.element(key('scenario-confirm')),
      listen: false,
    );
    session.expired = true;
    await scope.read(communityProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(find.text('مسوّدة تخصني'), findsNothing);
    expect(key('scenario-confirm'), findsNothing);
    session.expired = false;
    await scope.read(communityProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(find.text('مسوّدة تخصني'), findsNothing);
    expect(key('scenario-confirm'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
