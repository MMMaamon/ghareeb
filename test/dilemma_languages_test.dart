import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:ghareeb/scenarios/dilemma_catalog.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadReviewFonts();
    for (final language in AppLanguage.values) {
      await const MessageDelegate().load(language.locale);
    }
  });
  tearDown(() => activateMessages(Messages.arabic));
  for (final lang in AppLanguage.values.skip(1)) {
    testWidgets('Practice and peer replies in ${lang.code} on a narrow phone', (
      t,
    ) async {
      await mountReview(t, const Size(320, 640), 1.35, true);
      await press(t, key('language-open'));
      final option = key('language-${lang.code}');
      if (option.evaluate().isEmpty) {
        await t.drag(find.byType(ListView).last, const Offset(0, -420));
        await t.pumpAndSettle();
      }
      await press(t, option);
      await t.enterText(key('birth'), '15041995');
      await press(t, key('enter'));
      await t.ensureVisible(key('encounter-open'));
      await t.pumpAndSettle();
      await t.tap(key('dilemma-open'));
      await t.pumpAndSettle();
      for (final story in dilemmas) {
        expect(find.text(tr(story.prompt)), findsOneWidget);
        expect(story.prompt, isNot(tr(story.prompt)));
        for (final path in story.paths) {
          for (final text in [path.line, path.reply, ...path.options]) {
            expect(tr(text), isNot(text));
          }
        }
        await press(t, key('dilemma-first-1'));
        expect(find.text(tr(story.paths[1].reply)), findsOneWidget);
        await press(t, key('dilemma-second-1'));
        expect(find.text(tr(story.paths[1].options[1])), findsOneWidget);
        await press(t, key('dilemma-next'));
      }
      await press(t, key('dilemma-close'));
      await press(t, key('encounter-open'));
      await press(t, key('encounter-compare'));
      expect(find.text(tr('شوف مواقف الشخص ده')), findsNWidgets(2));
      await press(t, key('comparison-pick-2'));
      await press(t, key('encounter-reply'));
      expect(find.text(tr('ردّك هيظهر في النقاش بلقبك.')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
