import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/coffee/coffee.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:ghareeb/translation/external.dart';
import 'package:ghareeb/translation/phrases.dart';
import 'package:ghareeb/translation/text_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test(
    'offline phrase pairs match in both directions, with no partial translation',
    () async {
      final book = await PhraseBook.load();
      final rows =
          (jsonDecode(
                    await rootBundle.loadString(
                      'assets/translation/phrases.json',
                    ),
                  )
                  as List)
              .cast<Map<String, dynamic>>();
      expect(rows.length, greaterThanOrEqualTo(130));
      expect(book.options, hasLength(rows.length));
      expect(
        book.options.map((p) => p.category).toSet(),
        containsAll(PhraseCategory.values),
      );
      for (final r in rows) {
        for (final source in AppLanguage.values) {
          for (final target in AppLanguage.values) {
            final original = r[source.code] as String;
            expect(book.match(original, null, target), (
              source: source,
              text: r[target.code] as String,
            ));
          }
        }
      }
      expect(book.match('مرحبا!', null, AppLanguage.english)?.text, 'Hello');
      expect(
        book.match('¡Hola, mundo!', null, AppLanguage.arabic)?.text,
        'مرحبًا بالعالم!',
      );
      expect(
        book.match(
          'Hello, I want to explain something new.',
          null,
          AppLanguage.arabic,
        ),
        isNull,
      );
    },
  );

  test('the external destination and user input stay separate', () {
    const text = 'hello&sl=en#https://example.com/?x=3\nمرحبا 你好';
    final url = externalTranslationUrl(text, null, AppLanguage.chinese);
    expect(url.origin, 'https://translate.google.com');
    expect(url.queryParameters, {
      'sl': 'auto',
      'tl': 'zh-CN',
      'text': text,
      'op': 'translate',
    });
    expect(url.fragment, isEmpty);
    expect(contentDirection('24 · مرحبا', null), TextDirection.rtl);
    expect(contentDirection('Привет', null), TextDirection.ltr);
  });

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final view = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('translation, original, target, replies and café $view', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      await press(t, key('translate-write'));
      await t.enterText(key('translation-input'), 'Hello everyone!');
      await t.pumpAndSettle();
      await press(t, key('translation-run'));
      expect(find.text('أهلًا يا جماعة!'), findsOneWidget);
      await saveReview(t, 'translation-write-$view');
      await t.enterText(
        key('translation-input'),
        'an entirely different phrase not in the offline pack',
      );
      await t.pumpAndSettle();
      expect(key('translation-text'), findsNothing);
      await press(t, key('translation-run'));
      expect(key('translation-notice'), findsOneWidget);
      expect(key('translate-external'), findsNothing);
      await press(t, key('translation-close'));
      await press(t, key('face-2'));
      await t.enterText(key('birth'), '05041996');
      await press(t, key('enter'));
      final prefs = await SharedPreferences.getInstance();
      final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      await press(t, key('reading-toggle-t0'));
      expect(key('translation-close'), findsNothing);
      await press(t, key('reading-target-t0'));
      await press(t, key('reading-reader-t0'));
      final english = t.widget<SelectableText>(key('translation-text')).data!;
      expect(english, contains('careers'));
      expect(english, isNot(matches(RegExp('[ء-ي]'))));
      await press(t, key('translation-toggle'));
      expect(
        t.widget<SelectableText>(key('translation-original')).data,
        contains('مجالي'),
      );
      await saveReview(t, 'translation-post-$view');
      await press(t, key('translate-target'));
      await saveReview(t, 'translation-languages-$view');
      await press(t, key('translate-language-fr'));
      expect(
        t.widget<SelectableText>(key('translation-text')).data,
        isNot(english),
      );
      await press(t, key('translation-close'));
      await press(t, key('reading-target-t0'));
      expect(before, {for (final k in prefs.getKeys()) k: prefs.get(k)});
      expect(displayMessages.code, 'ar');
      await press(t, key('replies-toggle-t0'));
      await press(t, key('reading-toggle-t0-r2'));
      expect(key('translation-text'), findsNothing);
      await press(t, key('reading-target-t0-r2'));
      await press(t, key('reading-reader-t0-r2'));
      expect(key('translation-text'), findsOneWidget);
      await press(t, key('translation-close'));
      if (!coffeeEnabled) return;
      await press(t, find.text('الرئيسية'));
      await press(t, key('coffee-open'));
      await press(t, key('coffee-consent'));
      await press(t, key('coffee-join'));
      await press(t, key('translate-coffee-post-m3'));
      expect(key('translation-text'), findsOneWidget);
      await press(t, key('translate-target'));
      await press(t, key('translate-language-ko'));
      expect(
        t.widget<SelectableText>(key('translation-text')).data,
        matches(RegExp('[가-힣]')),
      );
      await press(t, key('translation-toggle'));
      await saveReview(t, 'translation-cafe-$view');
      await press(t, key('translation-close'));
      expect(key('coffee-index'), findsOneWidget);
    });
  }
}
