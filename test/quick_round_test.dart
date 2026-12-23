import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/relay/codes.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/relay/relay.dart' show relayEnabled;
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/sharing/quick_round.dart' show quickRoundEnabled;
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  Future<DemoRepository> open(WidgetTester t) async {
    final db = await launch(t, 320, join: false, scale: 1.35);
    await press(t, key('quick-open'));
    return db;
  }

  Future<void> expectNoGuestData(DemoRepository db) async {
    expect((await db.load())['me'], isNull);
    expect(await db.myAnswers(), isEmpty);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  }

  bool canConfirm(WidgetTester t) =>
      t.widget<FilledButton>(key('quick-confirm')).onPressed != null;

  Future<void> preview(WidgetTester t) async {
    await press(t, key('quick-card-outing'));
    await press(t, key('quick-option-ask'));
    await press(t, key('quick-consent'));
    await press(t, key('quick-confirm'));
    expect(find.text(scenarios.first.options['ask']!), findsNothing);
    expect(key('challenge-start'), findsOneWidget);
  }

  testWidgets(
    'profile quick choice leaves saved daily answer and journal untouched',
    (t) async {
      final db = await launch(t, 390);
      final day = Community.fromJson(await db.load()).scenario!;
      final choice = day.scenario.options.keys.first;
      await db.mutate('gh_answer_scenario', {
        'p_day': day.dayId,
        'p_option': choice,
        'p_note': 'ده اختياري الخاص',
      });
      final prefs = await SharedPreferences.getInstance();
      Map<String, Object?> current() => {
        for (final k in prefs.getKeys()) k: prefs.get(k),
      };
      await press(t, find.text('شخصيتي'));
      final before = current();
      final answers = await db.myAnswers();
      expect(answers, hasLength(1));
      await press(t, key('quick-open'));
      await preview(t);
      expect(find.text('ده اختياري الخاص'), findsNothing);
      await press(t, find.text('إلغاء'));
      expect(key('profile-list'), findsOneWidget);
      expect(current(), before);
      final saved = Community.fromJson(await db.load()).scenario!.mine!;
      expect(saved.note, 'ده اختياري الخاص');
      expect((await db.myAnswers()), hasLength(1));
    },
    skip: !quickRoundEnabled,
  );

  testWidgets(
    'guest catalog requires a fresh choice and consent for each card',
    (t) async {
      final db = await open(t);
      expect(scenarios, hasLength(14));
      for (final card in scenarios) {
        expect(key('quick-card-${card.id}'), findsOneWidget);
      }
      await press(t, key('quick-card-outing'));
      for (final option in ['ask', 'change', 'pair']) {
        expect(key('quick-option-$option'), findsOneWidget);
      }
      expect(key('quick-option-other'), findsNothing);
      expect(canConfirm(t), isFalse);
      await press(t, key('quick-option-ask'));
      expect(canConfirm(t), isFalse);
      await press(t, key('quick-consent'));
      expect(canConfirm(t), isTrue);
      await press(t, key('quick-back'));
      await press(t, key('quick-card-outing'));
      expect(canConfirm(t), isFalse);
      await press(t, key('quick-consent'));
      expect(canConfirm(t), isFalse);
      await press(t, key('quick-option-pair'));
      expect(canConfirm(t), isFalse);
      await press(t, key('quick-consent'));
      expect(canConfirm(t), isTrue);
      await press(t, key('quick-option-change'));
      expect(canConfirm(t), isFalse);
      await press(t, key('quick-consent'));
      expect(canConfirm(t), isTrue);
      await press(t, key('quick-consent'));
      expect(canConfirm(t), isFalse);
      await press(t, key('quick-back'));
      await press(t, key('quick-exit'));
      expect(key('quick-open'), findsOneWidget);
      await expectNoGuestData(db);
    },
    skip: !quickRoundEnabled,
  );

  testWidgets(
    'random question is playable with no preselected answer',
    (t) async {
      final db = await open(t);
      await press(t, key('quick-random'));
      final chosen = scenarios.singleWhere(
        (card) => find.text(card.question).evaluate().isNotEmpty,
      );
      expect(key('quick-option-other'), findsNothing);
      await press(t, key('quick-consent'));
      expect(canConfirm(t), isFalse);
      final choice = chosen.options.keys.firstWhere((id) => id != 'other');
      await press(t, key('quick-option-$choice'));
      expect(canConfirm(t), isFalse);
      await press(t, key('quick-consent'));
      expect(canConfirm(t), isTrue);
      await press(t, key('quick-back'));
      await press(t, key('quick-random'));
      expect(find.text(chosen.question), findsNothing);
      expect(canConfirm(t), isFalse);
      await press(t, key('quick-exit'));
      await expectNoGuestData(db);
    },
    skip: !quickRoundEnabled,
  );

  testWidgets(
    'guest handoff separately gates disclosure and creates no journal entry',
    (t) async {
      final db = await open(t);
      await preview(t);
      expect(t.widget<FilledButton>(key('challenge-start')).onPressed, isNull);
      await press(t, key('challenge-consent'));
      await press(t, key('challenge-start'));
      expect(key('guess-other'), findsNothing);
      await press(t, key('guess-change'));
      expect(find.text('اختياري'), findsNothing);
      await press(t, key('challenge-confirm'));
      expect(find.text('اختياري'), findsOneWidget);
      expect(find.text(scenarios.first.options['ask']!), findsOneWidget);
      expect(find.text(scenarios.first.options['change']!), findsOneWidget);
      await expectNoGuestData(db);
      await press(t, find.text('إخفاء النتيجة'));
      expect(find.text(scenarios.first.options['ask']!), findsNothing);
      await press(t, key('challenge-return'));
      expect(key('quick-open'), findsOneWidget);
      await expectNoGuestData(db);
    },
    skip: !quickRoundEnabled,
  );

  testWidgets(
    'a hidden guest round expires and cannot resume the private choice',
    (t) async {
      final db = await open(t);
      await press(t, key('quick-card-outing'));
      await press(t, key('quick-option-ask'));
      await press(t, key('quick-consent'));
      expect(canConfirm(t), isTrue);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await t.pumpAndSettle();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('انتهت الجولة'), findsOneWidget);
      expect(key('quick-confirm'), findsNothing);
      expect(find.text(scenarios.first.options['ask']!), findsNothing);
      await press(t, key('quick-exit'));
      await press(t, key('quick-open'));
      await press(t, key('quick-card-outing'));
      expect(canConfirm(t), isFalse);
      await press(t, key('quick-back'));
      await press(t, key('quick-exit'));
      await expectNoGuestData(db);
    },
    skip: !quickRoundEnabled,
  );

  testWidgets('a selected card expires after five minutes', (t) async {
    final db = await open(t);
    await press(t, key('quick-card-outing'));
    await t.pump(const Duration(minutes: 4));
    expect(key('quick-confirm'), findsOneWidget);
    await t.pump(const Duration(minutes: 1));
    await t.pumpAndSettle();
    expect(find.text('انتهت الجولة'), findsOneWidget);
    expect(key('quick-confirm'), findsNothing);
    expect(find.text(scenarios.first.question), findsNothing);
    await press(t, key('quick-exit'));
    await expectNoGuestData(db);
  }, skip: !quickRoundEnabled);

  testWidgets(
    'guest hosts a manual invite without exposing the answer or creating a profile',
    (t) async {
      final db = await open(t);
      await preview(t);
      await press(t, key('relay-host'));
      final invite = CardCode.parse(t.widget<Text>(key('relay-code')).data!)!;
      expect(invite.kind, CardKind.invite);
      expect(invite.scenario.id, 'outing');
      expect(invite.optionId, isNull);
      expect(find.text(scenarios.first.options['ask']!), findsNothing);
      await expectNoGuestData(db);
      await press(t, key('relay-exit'));
      expect(key('relay-code'), findsNothing);
      expect(key('challenge-start'), findsOneWidget);
      await press(t, find.text('إلغاء'));
      expect(key('quick-open'), findsOneWidget);
      await expectNoGuestData(db);
    },
    skip: !quickRoundEnabled || !relayEnabled,
  );
}
