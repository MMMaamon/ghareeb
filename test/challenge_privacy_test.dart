import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/relay/codes.dart';
import 'package:ghareeb/relay/relay.dart' show relayEnabled;
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/scenarios/journal.dart';
import 'package:ghareeb/sharing/challenge.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  const day = '2026-12-17';
  const note = 'السبب ده خاص بيا';
  late SharedPreferences prefs;
  Future<void> open(
    WidgetTester t, {
    String? answer = 'ask',
    bool old = false,
    bool direct = false,
  }) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    var now = DateTime(2026, 12, 17);
    final demo = DemoRepository(prefs, clock: () => now);
    await demo.mutate('gh_join', {
      'p_birth': '1996-04-05',
      'p_avatar': 2,
      'p_alias': aliases[2],
    });
    if (answer != null) {
      await demo.mutate('gh_answer_scenario', {
        'p_day': day,
        'p_option': answer,
        'p_note': note,
      });
    }
    if (old) now = now.add(const Duration(days: 2));
    await t.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(demo)],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ghareebTheme(true),
          home: Scaffold(
            body: SingleChildScrollView(
              child: direct
                  ? ChallengeButton(
                      scenario: scenarios.first,
                      dayId: day,
                      optionId: 'ask',
                    )
                  : const JournalPanel(),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    if (!direct) {
      await press(t, key('journal-open'));
      await press(t, key('journal-day-$day'));
      expect(find.text(note), findsOneWidget);
    }
  }

  Future<void> start(WidgetTester t) async {
    await press(t, key('challenge-$day'));
    expect(t.widget<FilledButton>(key('challenge-start')).onPressed, isNull);
    await press(t, key('challenge-consent'));
    await press(t, key('challenge-start'));
    expect(find.text(note), findsNothing);
    expect(key('guess-other'), findsNothing);
    expect(find.text('اختياري'), findsNothing);
    expect(t.widget<FilledButton>(key('challenge-confirm')).onPressed, isNull);
  }

  testWidgets('only a generic question can leave the preview', (t) async {
    await open(t, old: true);
    await press(t, key('challenge-$day'));
    expect(find.text(note), findsNothing);
    expect(find.text(scenarios.first.options['ask']!), findsNothing);
    String? copied;
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<dynamic, dynamic>)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await press(t, key('challenge-copy'));
    expect(copied, 'غريب · تفتكر عارفني؟\n${scenarios.first.question}');
    await press(t, find.text('إلغاء'));
    expect(find.text(note), findsOneWidget);
  });

  for (final option in ['change', 'ask']) {
    testWidgets('one $option guess reveals no notes and writes nothing', (
      t,
    ) async {
      await open(t);
      final before = {
        for (final item in prefs.getKeys()) item: prefs.get(item),
      };
      await start(t);
      await press(t, key('guess-$option'));
      expect(find.text('اختياري'), findsNothing);
      await press(t, key('challenge-confirm'));
      expect(find.text(note), findsNothing);
      expect(find.text('اختياري'), findsOneWidget);
      expect(find.text(scenarios.first.options['ask']!), findsOneWidget);
      expect(key('guess-ask'), findsNothing);
      expect(key('challenge-confirm'), findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text(note), findsNothing);
      expect(find.text(scenarios.first.options['ask']!), findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text(note), findsNothing);
      await press(t, key('challenge-return'));
      expect(find.text(note), findsOneWidget);
      expect({
        for (final item in prefs.getKeys()) item: prefs.get(item),
      }, before);
      expect(t.takeException(), isNull);
    });
  }

  for (final end in ['cancel', 'expire', 'expire-result']) {
    testWidgets('$end leaves a blank handoff with no answers', (t) async {
      await open(t);
      await start(t);
      await press(t, key('guess-ask'));
      if (end == 'cancel') {
        await press(t, key('challenge-cancel'));
      } else {
        if (end == 'expire-result') await press(t, key('challenge-confirm'));
        await t.pump(const Duration(minutes: 2));
        await t.pumpAndSettle();
        expect(find.text('انتهى وقت البطاقة'), findsOneWidget);
      }
      expect(key('challenge-return'), findsOneWidget);
      expect(key('challenge-confirm'), findsNothing);
      expect(find.text(scenarios.first.options['ask']!), findsNothing);
      expect(find.text(note), findsNothing);
    });
  }

  testWidgets('no challenge for custom answers', (t) async {
    await open(t, answer: 'other');
    expect(key('challenge-$day'), findsNothing);
  });

  for (final answer in [null, 'change']) {
    testWidgets(
      'a fabricated choice is rejected when actual answer is $answer',
      (t) async {
        await open(t, answer: answer, direct: true);
        expect(key('challenge-$day'), findsNothing);
      },
    );
  }

  testWidgets(
    'host previews guess and can cancel or reveal just the recorded option',
    (t) async {
      await open(t);
      final initial = {for (final id in prefs.getKeys()) id: prefs.get(id)};
      await press(t, key('challenge-$day'));
      if (!relayEnabled) {
        expect(key('relay-host'), findsNothing);
        return;
      }
      for (final reveal in [false, true]) {
        await press(t, key('relay-host'));
        final invite = CardCode.parse(t.widget<Text>(key('relay-code')).data!)!;
        expect(invite.optionId, isNull);
        expect(find.text(note), findsNothing);
        await t.enterText(key('relay-input'), invite.digits);
        await press(t, key('relay-submit'));
        expect(find.textContaining('الكود مش لتخمين'), findsOneWidget);
        final guess = invite.guess('change');
        await t.enterText(key('relay-input'), guess.digits);
        await press(t, key('relay-submit'));
        expect(key('relay-code'), findsNothing);
        expect(t.widget<FilledButton>(key('relay-submit')).onPressed, isNull);
        expect(find.text(note), findsNothing);
        if (reveal) {
          await press(t, key('relay-consent'));
          await press(t, key('relay-submit'));
          expect(
            t.widget<Text>(key('relay-code')).data,
            guess.reveal('ask').formatted,
          );
          expect(find.text(note), findsNothing);
        }
        await press(t, key('relay-done'));
        expect(key('relay-code'), findsNothing);
      }
      expect({for (final id in prefs.getKeys()) id: prefs.get(id)}, initial);
    },
  );
  testWidgets('five minutes clears host invite and input', (t) async {
    await open(t);
    await press(t, key('challenge-$day'));
    await press(t, key('relay-host'));
    await t.pump(const Duration(minutes: 5, seconds: 1));
    await t.pumpAndSettle();
    expect(key('relay-code'), findsNothing);
    expect(key('relay-input'), findsNothing);
    expect(find.text('انتهت الخمس دقايق'), findsOneWidget);
    await press(t, key('relay-exit'));
  }, skip: !relayEnabled);
}
