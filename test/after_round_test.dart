import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/relay/after_round.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/scenarios/scenario.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';

import 'widget_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  Widget example(Scenario scenario, bool matched) => MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ghareebTheme(matched),
    themeAnimationDuration: Duration.zero,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: AfterRound(scenario: scenario, matched: matched),
      ),
    ),
  );

  testWidgets(
    'each prompt has two distinct openers and a shared follow-up in RTL',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      t.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

      final questions = <String>{};
      final toggle = key('after-round-toggle');
      final prompt = key('after-round-question');
      String current() => t.widget<Text>(prompt).data!;
      for (final scenario in scenarios) {
        String? followUp;
        for (final matched in [false, true]) {
          await t.pumpWidget(example(scenario, matched));
          await t.pumpAndSettle();
          expect(find.text('نكمّل كلام؟'), findsOneWidget);
          expect(find.text('سؤال تاني'), findsOneWidget);
          expect(find.byType(EditableText), findsNothing);
          expect(Directionality.of(t.element(prompt)), TextDirection.rtl);
          expect(t.getSize(toggle).height, greaterThanOrEqualTo(48));
          final first = current();
          expect(questions.add(first), isTrue, reason: scenario.id);
          await press(t, toggle);
          expect(find.text(first), findsNothing);
          expect(find.text('السؤال الأول'), findsOneWidget);
          if (followUp == null) {
            followUp = current();
            expect(questions.add(followUp), isTrue, reason: scenario.id);
          } else {
            expect(current(), followUp);
            await press(t, toggle);
            expect(current(), first);
            await press(t, toggle);
          }
          expect(t.takeException(), isNull);
        }
      }
      expect(questions, hasLength(scenarios.length * 3));
      expect(questions, everyElement(endsWith('؟')));
    },
  );

  testWidgets('unknown scenarios never echo arbitrary content', (t) async {
    const unknown = Scenario(
      id: 'new',
      title: 'خاص',
      question: 'سر',
      options: {},
    );
    await t.pumpWidget(example(unknown, false));
    expect(find.byType(Text), findsNothing);
    expect(key('after-round-toggle'), findsNothing);
  });
}
