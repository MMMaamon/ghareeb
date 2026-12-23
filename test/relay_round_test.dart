import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/relay/codes.dart';
import 'package:ghareeb/relay/relay.dart';
import 'package:ghareeb/relay/round.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  test(
    'independent rounds communicate only by codes, with consent at each end',
    () {
      final host = RelayRound.host(scenarios.first, 'ask');
      final guest = RelayRound.guest();
      final invite = host.display!;
      expect(invite.optionId, isNull);
      expect(host.answer, isNull);
      expect(host.disclose(consent: true), isFalse);
      expect(guest.receive(invite.formatted), isFalse);
      expect(guest.receive(invite.formatted, consent: true), isTrue);
      expect(guest.question, host.question);
      expect(guest.commitGuess('other'), isFalse);
      expect(guest.commitGuess('change'), isTrue);
      expect(guest.commitGuess('ask'), isFalse);
      expect(host.receive(guest.display!.digits), isTrue);
      expect(host.disclose(consent: false), isFalse);
      expect(host.display, isNull);
      expect(guest.answer, isNull);
      expect(guest.receive(invite.guess('ask').reveal('ask').digits), isFalse);
      expect(guest.answer, isNull);
      expect(host.disclose(consent: true), isTrue);
      expect(guest.receive(host.display!.digits), isTrue);
      expect(guest.guess, 'change');
      expect(guest.answer, 'ask');
      expect(guest.receive(host.display!.digits), isFalse);
      for (final round in [guest, host]) {
        round.clear();
        expect(round.turn, Turn.closed);
        expect([
          round.answer,
          round.display,
          round.guess,
          round.question,
        ], everyElement(isNull));
        expect(round.receive(invite.digits, consent: true), isFalse);
        expect(round.disclose(consent: true), isFalse);
      }
    },
  );
  test(
    'cancellation never produces an answer code, even with stale clicks',
    () {
      expect(
        () => RelayRound.host(scenarios.first, 'other'),
        throwsArgumentError,
      );
      final owner = RelayRound.host(scenarios.first, 'ask');
      final invite = owner.display!;
      expect(
        owner.receive(
          CardCode.invite(scenarios.last)
              .guess(
                scenarios.last.options.keys.firstWhere((key) => key != 'other'),
              )
              .digits,
        ),
        isFalse,
      );
      expect(owner.display, invite);
      expect(owner.receive(invite.guess('ask').digits), isTrue);
      owner.clear();
      expect(owner.disclose(consent: true), isFalse);
      expect(owner.display, isNull);
    },
  );
  testWidgets(
    'guest plays without joining, rejects unrelated results and leaves no profile',
    (t) async {
      await launch(t, 320, join: false, scale: 1.35);
      if (!relayEnabled) {
        expect(key('relay-open'), findsNothing);
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      final initial = {for (final id in prefs.getKeys()) id: prefs.get(id)};
      await press(t, key('relay-open'));
      await t.enterText(key('relay-input'), '١٠٠ ٢٣٤ ٥٦٣');
      expect(t.widget<FilledButton>(key('relay-submit')).onPressed, isNull);
      await press(t, key('relay-consent'));
      await press(t, key('relay-submit'));
      expect(key('relay-option-other'), findsNothing);
      await press(t, key('relay-option-change'));
      await press(t, key('relay-submit'));
      final guess = CardCode.parse(t.widget<Text>(key('relay-code')).data!)!;
      expect(guess.optionId, 'change');
      await t.enterText(key('relay-input'), '١٠٠٢٣٤٥٦٣');
      await press(t, key('relay-submit'));
      expect(find.textContaining('الكود مش نتيجة'), findsOneWidget);
      expect(key('relay-code'), findsOneWidget);
      await t.enterText(key('relay-input'), guess.reveal('ask').digits);
      await press(t, key('relay-submit'));
      expect(find.text('كل واحد شافها من زاوية'), findsOneWidget);
      await press(t, key('relay-done'));
      expect(key('relay-open'), findsOneWidget);
      expect({for (final id in prefs.getKeys()) id: prefs.get(id)}, initial);
    },
  );
  testWidgets('switching away discards incomplete guest input', (t) async {
    await launch(t, 390, join: false);
    await press(t, key('relay-open'));
    await t.enterText(key('relay-input'), '100234563');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await t.pumpAndSettle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(key('relay-input'), findsNothing);
    expect(find.textContaining('اتقفلت الجولة'), findsOneWidget);
    await press(t, key('relay-exit'));
    await press(t, key('relay-open'));
    expect(t.widget<TextField>(key('relay-input')).controller!.text, isEmpty);
    await press(t, key('relay-exit'));
  }, skip: !relayEnabled);
}
