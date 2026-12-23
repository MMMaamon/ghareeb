import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/coffee/cafe_menu.dart';
import 'package:ghareeb/coffee/coffee.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:ghareeb/translation/phrases.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadReviewFonts();
    await PhraseBook.load();
    for (final lang in AppLanguage.values) {
      await const MessageDelegate().load(lang.locale);
    }
  });
  tearDown(() => activateMessages(Messages.arabic));

  String output(WidgetTester t) =>
      t.widget<SelectableText>(key('translation-text')).data!;

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final view = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Preview a café phrase and read the table in Korean at $view', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      await press(t, key('translate-write'));
      await press(t, key('phrases-open'));
      await press(t, key('phrase-category-cafe'));
      final result = key('phrase-result-0');
      final tile = t.widget<ListTile>(result);
      final expected = (tile.subtitle! as Text).data!;
      await Scrollable.ensureVisible(t.element(result), alignment: .68);
      await t.pumpAndSettle();
      await saveReview(t, 'phrases-$view');
      await press(t, result);
      expect(output(t), expected);
      await press(t, key('translation-close'));
      expect(t.takeException(), isNull);
      if (!coffeeEnabled) return;

      await press(t, key('face-2'));
      await t.enterText(key('birth'), '05041996');
      await press(t, key('enter'));
      await press(t, key('coffee-open'));
      await press(t, key('coffee-consent'));
      await press(t, key('coffee-join'));
      await press(t, key('translate-coffee-post-m3'));
      await press(t, key('translate-target'));
      await press(t, key('translate-language-ko'));
      final korean = await const MessageDelegate().load(
        AppLanguage.korean.locale,
      );
      final replies = cafeTables.first.topics.first.sourceReplies;
      expect(output(t), korean.translations[replies['m3']]);
      await press(t, key('translation-next'));
      expect(output(t), korean.translations[replies['m0']]);
      await press(t, key('translation-toggle'));
      expect(
        t.widget<SelectableText>(key('translation-original')).data,
        replies['m0'],
      );
      expect(key('translate-external'), findsNothing);
      await saveReview(t, 'cafe-reader-$view');
      await press(t, key('translation-close'));
      expect(key('coffee-index'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
