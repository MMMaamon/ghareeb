import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/scenarios/scenario_card.dart';
import 'package:ghareeb/scenarios/visibility.dart';

import 'widget_helpers.dart';

class _FailOnce implements CommunityRepository {
  _FailOnce(this.inner);
  final DemoRepository inner;
  bool fail = true;

  @override
  bool get demo => true;

  @override
  Future<Json> load() => inner.load();

  @override
  Future<void> mutate(String name, Json params) async {
    if (fail && name == 'gh_answer_scenario') {
      fail = false;
      throw const CommunityError('gh_store');
    }
    await inner.mutate(name, params);
  }
}

Future<void> _mount(
  WidgetTester t,
  DemoRepository db, {
  bool fail = false,
}) async {
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        repositoryProvider.overrideWithValue(fail ? _FailOnce(db) : db),
        localStoreProvider.overrideWithValue(db.prefs),
      ],
      child: const GhareebApp(),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  testWidgets(
    'Arabic note counter uses layout direction without font controls',
    (t) async {
      await launch(t, 390);
      await press(t, key('scenario-open'));
      expect(find.text('0 / 280'), findsOneWidget);
      await t.enterText(key('scenario-note'), 'موقف');
      await t.pumpAndSettle();
      final counter = t.widget<Text>(find.text('4 / 280'));
      expect(counter.textDirection, TextDirection.ltr);
      expect(find.bySemanticsLabel('4 من 280 حرف'), findsOneWidget);
    },
  );

  for (final width in [320.0, 390.0, 880.0, 1280.0]) {
    testWidgets('Scenario skip, preview, submit and restart at $width', (
      t,
    ) async {
      final db = await launch(t, width, scale: width == 320 ? 1.35 : 1);
      final today = Community.fromJson(await db.load()).scenario!;
      final sample = sampleAnswers(today.dayId).first;
      expect(find.byType(ScenarioCard), findsOneWidget);
      await press(t, key('scenario-skip'));
      expect(key('scenario-open'), findsNothing);
      expect(find.text(sample.note), findsNothing);
      await press(t, key('scenario-back'));
      await press(t, key('scenario-open'));
      await press(t, key('scenario-option-other'));
      await t.enterText(key('scenario-note'), 'محتاجة وقت عشان أفكر');
      await press(t, key('scenario-preview'));
      expect(find.text(sample.note), findsNothing);
      expect(Community.fromJson(await db.load()).scenario!.mine, isNull);
      await press(t, key('scenario-edit'));
      await press(t, key('scenario-option-${sample.optionId}'));
      await press(t, key('scenario-preview'));
      await press(t, key('scenario-confirm'));
      expect(find.text(sample.note), findsOneWidget);
      expect(key('impact-scenario:${sample.id}'), findsOneWidget);
      expect(key('impact-scenario:${today.dayId}:me'), findsNothing);
      await press(t, key('scenario-journal'));
      expect(key('journal-day-${today.dayId}'), findsOneWidget);
      expect(
        find.descendant(
          of: key('journal-list'),
          matching: find.text(sample.note),
        ),
        findsNothing,
      );
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('journal-list'), findsNothing);
      await _mount(t, db);
      expect(find.text(sample.note), findsNothing);
      expect(key('highlight-m1').hitTestable(), findsOneWidget);
      expect(key('scenario-journal'), findsOneWidget);
      await press(t, key('scenario-show'));
      expect(find.text(sample.note), findsOneWidget);
      expect(key('scenario-open'), findsNothing);
      await press(t, key('scenario-collapse'));
      expect(find.text(sample.note), findsNothing);
      expect(key('scenario-show'), findsOneWidget);
      await press(t, key('scenario-show'));
      expect(find.text(sample.note), findsOneWidget);
      await press(t, find.text('المحفوظات'));
      expect(find.byType(ScenarioCard), findsNothing);
      expect(find.text(sample.note), findsNothing);
    });
  }

  testWidgets(
    'Reporting, blocking and search use the same visibility boundary',
    (t) async {
      final db = await launch(t, 1280);
      final day = Community.fromJson(await db.load()).scenario!;
      final sample = sampleAnswers(day.dayId).first;
      await t.enterText(key('search'), sample.note);
      await t.pumpAndSettle();
      expect(find.byType(ScenarioCard), findsNothing);
      expect(find.textContaining('مطابقة لبحثك'), findsOneWidget);
      await t.enterText(key('search'), '');
      await t.pumpAndSettle();
      await press(t, key('scenario-open'));
      await press(t, key('scenario-option-other'));
      await press(t, key('scenario-preview'));
      await press(t, key('scenario-confirm'));
      await press(t, key('scenario-menu-${sample.id}'));
      await press(t, find.text('إبلاغ'));
      await press(t, key('report-spam'));
      await press(t, key('report-submit'));
      expect(find.textContaining('اتسجّل البلاغ'), findsOneWidget);
      await press(t, key('scenario-menu-${sample.id}'));
      await press(t, find.text('حظر الشخصية'));
      await press(t, find.text('تأكيد الحظر'));
      expect(find.text(sample.note), findsNothing);
      expect(key('impact-scenario:${sample.id}'), findsNothing);
      expect(key('scenario-menu-${sample.id}'), findsNothing);
    },
  );

  testWidgets('Failed storage preserves editor, choice and note until retry', (
    t,
  ) async {
    final db = await launch(t, 390);
    await _mount(t, db, fail: true);
    await press(t, key('scenario-open'));
    await press(t, key('scenario-option-other'));
    await t.enterText(key('scenario-note'), 'هفكر تاني');
    await press(t, key('scenario-share-note'));
    await press(t, key('scenario-preview'));
    await press(t, key('scenario-confirm'));
    expect(find.textContaining('تعذّر الحفظ'), findsOneWidget);
    expect(
      t.widget<TextField>(key('scenario-note')).controller!.text,
      'هفكر تاني',
    );
    expect(Community.fromJson(await db.load()).scenario!.mine, isNull);
    await press(t, key('scenario-preview'));
    await press(t, key('scenario-confirm'));
    expect(
      Community.fromJson(await db.load()).scenario!.mine!.note,
      'هفكر تاني',
    );
  });

  testWidgets(
    'A draft crossing midnight stays read-only until a new selection',
    (t) async {
      final initial = await launch(t, 390);
      var now = DateTime(2026, 12, 17, 23, 59);
      final db = DemoRepository(initial.prefs, clock: () => now);
      await _mount(t, db);
      await press(t, key('scenario-open'));
      await press(t, key('scenario-option-ask'));
      await t.enterText(key('scenario-note'), 'أسمع رأيه الأول');
      await press(t, key('scenario-preview'));
      now = DateTime(2026, 12, 18, 0, 1);
      await press(t, key('scenario-confirm'));
      expect(key('scenario-confirm'), findsNothing);
      expect(key('scenario-note'), findsNothing);
      expect(find.text('أسمع رأيه الأول'), findsOneWidget);
      await press(t, key('scenario-today'));
      await press(t, key('scenario-previous'));
      expect(find.text('أسمع رأيه الأول'), findsOneWidget);
      await press(t, key('scenario-today'));
      await press(t, key('scenario-open'));
      expect(find.text('أسمع رأيه الأول'), findsNothing);
      expect(
        t.widget<TextField>(key('scenario-note')).controller!.text,
        isEmpty,
      );
      expect(Community.fromJson(await db.load()).scenario!.mine, isNull);
    },
  );
}
