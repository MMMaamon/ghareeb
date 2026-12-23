import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/field/field.dart';
import 'package:ghareeb/field/sheet.dart';
import 'package:ghareeb/field/state.dart';
import 'package:ghareeb/privacy/session_mode.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';

import 'widget_helpers.dart';

class _Repo implements CommunityRepository {
  _Repo({this.demo = true});
  @override
  final bool demo;

  String? member = 'facilitator';
  @override
  Future<Json> load() async => {
    if (member != null)
      'me': {
        'id': member,
        'avatar': 2,
        'name': 'عضو',
        'points': 0,
        'created_at': '2026-01-01T00:00:00Z',
      },
  };

  @override
  Future<void> mutate(String name, Json params) =>
      throw StateError('Unexpected profile write');
}

Future<ProviderContainer> _show(
  WidgetTester t, {
  bool trial = false,
  bool connected = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(320, 640);
  t.platformDispatcher.textScaleFactorTestValue = 1.5;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(_Repo(demo: !connected)),
        temporarySessionProvider.overrideWithValue(trial),
      ],
      child: MaterialApp(
        theme: ghareebTheme(true),
        supportedLocales: const [Locale('ar')],
        locale: const Locale('ar'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Scaffold(body: SafeArea(child: FieldButton())),
      ),
    ),
  );
  await t.pumpAndSettle();
  return ProviderScope.containerOf(
    t.element(find.byType(MaterialApp)),
    listen: false,
  );
}

void main() {
  setUpAll(loadFonts);

  test(
    'Exactly five ordered rows round-trip, rejecting extra or malformed data',
    () {
      const empty = FieldSheet.empty();
      expect(empty.code, 'GHR1:----:----:----:----:----');
      final sheet = empty
          .mark(0, FieldTask.day, Rating.success)
          .mark(0, FieldTask.impact, Rating.stuck);
      expect(sheet.code, 'GHR1:yn--:----:----:----:----');
      expect(empty.isEmpty, isTrue);
      expect(FieldSheet.parse(' ${sheet.code} ')!.code, sheet.code);
      expect(sheet.scored(0), 2);
      for (final bad in [
        '',
        '${sheet.code}:----',
        'GHR1:yn--:----:----:----',
        '${sheet.code}text',
        'GHR1:yn-z:----:----:----:----',
        sheet.code.toUpperCase(),
        sheet.code.replaceFirst('1', '2'),
      ]) {
        expect(FieldSheet.parse(bad), isNull, reason: bad);
      }
    },
  );

  test('A missing earlier task cannot establish the first failed step', () {
    final sheet = FieldSheet.parse('GHR1:-n--:ynnn:yyyn:----:----')!;
    expect(sheet.outcome, Outcome.repeated);
    expect(sheet.repeated, [FieldTask.impact, FieldTask.demo]);
    expect(sheet.counts(FieldTask.impact), (
      successful: 1,
      tried: 3,
      firstStuck: 1,
    ));
    expect(sheet.counts(FieldTask.match), (
      successful: 1,
      tried: 2,
      firstStuck: 0,
    ));
    expect(sheet.counts(FieldTask.demo), (
      successful: 0,
      tried: 2,
      firstStuck: 1,
    ));
    expect(sheet.completed, 2);
  });
  test(
    'Target four of five requires all twenty ratings, edits recalculate',
    () {
      final partial = FieldSheet.parse('GHR1:yyyy:yyyy:yyyy:yyyy:yyy-')!;
      expect(partial.outcome, Outcome.incomplete);
      final done = partial.mark(4, FieldTask.demo, Rating.stuck);
      expect(done.outcome, Outcome.met);
      expect(done.passed, 4);
      expect(
        done.mark(1, FieldTask.match, Rating.stuck).outcome,
        Outcome.missed,
      );
      expect(
        done.mark(0, FieldTask.demo, Rating.stuck).outcome,
        Outcome.repeated,
      );
      expect(done.mark(0, FieldTask.day, Rating.unknown).completed, 4);
    },
  );

  test('Account change loses results without writing any preference', () async {
    final repo = _Repo();
    final scope = ProviderContainer(
      overrides: [repositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(scope.dispose);
    await scope.read(communityProvider.future);
    scope
        .read(fieldProvider.notifier)
        .replace(FieldSheet.parse('GHR1:yn--:----:----:----:----')!);
    expect(scope.read(fieldProvider).isEmpty, isFalse);
    await scope.read(communityProvider.notifier).refresh();
    expect(scope.read(fieldProvider).isEmpty, isFalse);
    repo.member = 'other';
    await scope.read(communityProvider.notifier).refresh();
    expect(scope.read(fieldProvider).isEmpty, isTrue);
  });

  testWidgets('A trial never shows facilitator data', (t) async {
    await _show(t, trial: true);
    expect(key('field-open'), findsNothing);
  });
  testWidgets('A connected session never offers local scoring', (t) async {
    await _show(t, connected: true);
    expect(key('field-open'), findsNothing);
  });
  testWidgets(
    'Phone assessor edits and revisits records, then clears by consent',
    (t) async {
      final scope = await _show(t);
      await press(t, key('field-open'));
      await press(t, find.text('تجهيز جلسة مع مشارك بالغ'));
      expect(find.text('Ghareeb-Guest.html'), findsOneWidget);
      await press(t, key('field-task-0-y'));
      await press(t, key('field-task-1-n'));
      await press(t, key('field-session-2'));
      await press(t, key('field-task-1-n'));
      expect(find.textContaining('اتكرر التعثّر'), findsOneWidget);
      await press(t, key('field-task-1--'));
      expect(find.textContaining('اتكرر التعثّر'), findsNothing);
      await press(t, find.byType(BackButton));
      await press(t, key('field-open'));
      await press(t, key('field-preview'));
      const code = 'GHR1:yn--:----:----:----:----';
      expect(find.text(code), findsOneWidget);
      await press(t, key('field-cancel'));
      await press(t, key('field-reset'));
      await press(t, find.text('إلغاء'));
      expect(scope.read(fieldProvider).code, code);
      await press(t, key('field-reset'));
      await press(t, key('field-clear-confirm'));
      expect(scope.read(fieldProvider).isEmpty, isTrue);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Only explicit replacement imports a validated manual code', (
    t,
  ) async {
    final scope = await _show(t);
    await press(t, key('field-open'));
    await press(t, key('field-import'));
    await t.enterText(key('field-input'), 'GHR1:----:----:----:----:----extra');
    await press(t, key('field-validate'));
    expect(key('field-replace'), findsNothing);
    expect(find.textContaining('الكود غير صالح'), findsOneWidget);
    const code = 'GHR1:yyyy:yyyy:yyyy:yyyy:yyyn';
    await t.enterText(key('field-input'), code);
    await press(t, key('field-validate'));
    expect(find.text(code), findsOneWidget);
    expect(scope.read(fieldProvider).isEmpty, isTrue);
    await press(t, key('field-replace'));
    expect(scope.read(fieldProvider).code, code);
    expect(find.textContaining('اتحقق هدف'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
