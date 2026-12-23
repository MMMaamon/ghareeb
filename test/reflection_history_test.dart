import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/reflections/records.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/scenarios/scenario.dart';
import 'package:ghareeb/scenarios/visibility.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

class _Connected extends Fake implements CommunityRepository {
  _Connected(this.board);
  final Json board;

  @override
  bool get demo => false;

  @override
  Future<Json> load() async => board;
}

void main() {
  setUpAll(loadFonts);

  ScenarioAnswer mine(String day, String id) =>
      ScenarioAnswer(dayId: day, authorId: 'me', optionId: id);

  test(
    'private timeline sorts own answers, excludes future days and sample authors',
    () {
      final rows = reflectOnAnswers(
        [
          mine('2026-12-17', 'ask'),
          ...sampleAnswers('2026-12-17'),
          mine('2026-12-31', 'pair'),
          mine('2026-12-18', 'message'),
          mine('2026-12-32', 'other'),
          mine('2027-01-18', 'other'),
        ],
        viewer: 'me',
        today: '2027-01-16',
      );
      expect(rows.map((e) => e.dayId), [
        '2026-12-31',
        '2026-12-18',
        '2026-12-17',
      ]);
      expect(rows.first.previous?.choice, rows.last.choice);
      expect(rows.first.previous?.day, DateTime.utc(2026, 12, 17));
      expect(rows[1].previous, isNull);
      expect(rows.map((r) => r.outsideWindow), [false, false, true]);
      expect(() => rows.clear(), throwsUnsupportedError);
    },
  );

  test('weekly choices keep their original prompt after the new rotation', () {
    const date = '2026-12-24';
    final prior = storedScenarioAnswer({
      'day_id': date,
      'author_id': 'me',
      'option_id': 'other',
      'note': 'كنت هتصرف بطريقة مختلفة',
    });
    final rows = reflectOnAnswers(
      [mine('2026-12-17', 'ask'), prior],
      viewer: 'me',
      today: date,
    );
    expect(rows.first.scenario.id, 'outing');
    expect(rows.first.scenario.id, isNot(scenarioForDay(date).id));
    expect(rows.first.other, isTrue);
    expect(rows.first.previous?.choice, rows.last.choice);
  });

  Future<DemoRepository> seed(
    WidgetTester tester, {
    required double width,
    required double scale,
    DateTime? current,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 780);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var now = DateTime(2026, 12, 17);
    final repo = DemoRepository(prefs, clock: () => now);
    await repo.mutate('gh_join', {
      'p_birth': '1997-01-01',
      'p_avatar': 1,
      'p_alias': aliases[1],
    });
    for (final (day, choice, note) in [
      (17, 'ask', 'أول سبب كتبته'),
      (18, 'other', ''),
      (31, 'pair', 'أحب أسمع كويس وأفهم أكتر'),
    ]) {
      now = DateTime(2026, 12, day);
      await repo.mutate('gh_answer_scenario', {
        'p_day': dayIdFor(now),
        'p_option': choice,
        'p_note': note,
      });
    }
    now = current ?? DateTime(2027, 1, 1);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          localStoreProvider.overrideWithValue(prefs),
        ],
        child: const GhareebApp(),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  for (final (width, scale) in [(320.0, 1.35), (1280.0, 1.0)]) {
    testWidgets('read-only history, filter and comparison at $width', (
      tester,
    ) async {
      final repo = await seed(tester, width: width, scale: scale);
      Map<String, Object?> device() => {
        for (final key in repo.prefs.getKeys()) key: repo.prefs.get(key),
      };
      final before = device();
      await press(tester, find.text('شخصيتي'));
      await press(tester, key('journal-open'));
      final container = ProviderScope.containerOf(
        tester.element(key('journal-list')),
        listen: false,
      );
      expect(find.text('أحب أسمع كويس وأفهم أكتر'), findsNothing);
      expect(key('journal-day-2026-12-18'), findsOneWidget);
      await press(tester, key('history-notes'));
      expect(key('journal-day-2026-12-18'), findsNothing);
      await press(tester, key('journal-day-2026-12-31'));
      expect(find.text('أحب أسمع كويس وأفهم أكتر'), findsOneWidget);
      expect(find.textContaining('اختيارك السابق يوم'), findsOneWidget);
      expect(find.textContaining('مفيش مقارنة دلوقتي'), findsOneWidget);
      expect(find.text(scenarioForDay('2027-01-01').question), findsNothing);
      for (final answer in sampleAnswers('2026-12-31')) {
        expect(find.text(answer.note), findsNothing);
      }
      await press(tester, key('journal-close'));
      await tester.pump();
      expect(container.exists(myReflectionsProvider), isFalse);
      expect(device(), before);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Older days stay private until requested, reopening resets the filter',
    (t) async {
      final repo = await seed(
        t,
        width: 390,
        scale: 1,
        current: DateTime(2027, 1, 17),
      );
      final before = await repo.load();
      await press(t, find.text('شخصيتي'));
      expect(key('journal-open'), findsOneWidget);
      await press(t, key('journal-open'));
      expect(key('journal-day-2026-12-17'), findsNothing);
      expect(key('history-notes'), findsNothing);
      await press(t, key('history-all'));
      expect(key('journal-day-2026-12-17'), findsOneWidget);
      expect(find.text('أول سبب كتبته'), findsNothing);
      await press(t, key('history-notes'));
      expect(key('journal-day-2026-12-18'), findsNothing);
      await press(t, key('journal-day-2026-12-17'));
      expect(find.text('أول سبب كتبته'), findsOneWidget);
      expect(find.textContaining('أقدم من ٣٠ يوم'), findsOneWidget);
      await press(t, key('journal-close'));
      await press(t, key('journal-open'));
      expect(key('journal-day-2026-12-17'), findsNothing);
      expect(find.text('أول سبب كتبته'), findsNothing);
      expect(await repo.load(), before);
    },
  );

  testWidgets(
    'An empty recent window still provides access to older responses',
    (t) async {
      await seed(t, width: 320, scale: 1.35, current: DateTime(2027, 2, 8));
      await press(t, find.text('شخصيتي'));
      await press(t, key('journal-open'));
      expect(find.textContaining('مفيش إجابات في آخر'), findsOneWidget);
      await press(t, key('history-all'));
      await press(t, key('journal-day-2026-12-31'));
      expect(find.text('أحب أسمع كويس وأفهم أكتر'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('empty state reveals no scenario or other replies', (
    tester,
  ) async {
    await launch(tester, 320, scale: 1.35);
    await press(tester, find.text('شخصيتي'));
    await press(tester, key('journal-open'));
    expect(find.textContaining('لسه مفيش إجابات'), findsOneWidget);
    expect(key('history-notes'), findsNothing);
    expect(find.byType(ExpansionTile), findsNothing);
    await press(tester, key('journal-close'));
  });

  testWidgets(
    'local timeline stays hidden in a connected session even with a demo on disk',
    (tester) async {
      final repo = await seed(tester, width: 390, scale: 1);
      final connected = _Connected(await repo.load());
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(connected),
            localStoreProvider.overrideWithValue(repo.prefs),
          ],
          child: const GhareebApp(),
        ),
      );
      await tester.pumpAndSettle();
      await press(tester, find.text('شخصيتي'));
      expect(key('journal-open'), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(key('profile-list')),
        listen: false,
      );
      expect(await container.read(myReflectionsProvider.future), isEmpty);
    },
  );
}
