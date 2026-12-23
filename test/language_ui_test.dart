import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/coffee/coffee.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/language_controller.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

void main() {
  setUpAll(() async {
    await loadReviewFonts();
    for (final language in AppLanguage.values) {
      await const MessageDelegate().load(language.locale);
    }
  });
  tearDown(() => activateMessages(Messages.arabic));
  for (final lang in AppLanguage.values.skip(1)) {
    for (final (size, scale, dark) in const [
      (Size(320, 640), 1.35, false),
      (Size(360, 850), 1.0, false),
      (Size(390, 844), 1.0, false),
      (Size(390, 844), 1.0, true),
      (Size(1280, 900), 1.0, false),
    ]) {
      final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
      final tag = 'locale-${lang.code}-$variant';
      testWidgets(tag, (t) async {
        await mountReview(t, size, scale, dark);
        await press(t, key('language-open'));
        if (lang.code == 'en') await saveReview(t, 'picker-$variant');
        final option = key("language-${lang.code}");
        if (option.evaluate().isEmpty) {
          await t.drag(find.byType(ListView).last, const Offset(0, -420));
          await t.pumpAndSettle();
        }
        await press(t, option);
        expect(displayMessages.code, lang.code);
        expect(Directionality.of(t.element(key('enter'))), TextDirection.ltr);
        expect(find.text(tr('اختار رسمة غريب')), findsOneWidget);
        for (final line in [
          '«نسمع باقي الفكرة؟»',
          '«نكمل على جنب؟»',
          'أنهي ردّ أقرب لك؟',
        ]) {
          expect(tr(line), isNot(line));
          expect(find.text(tr(line)), findsOneWidget);
        }
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(LanguageController.key), lang.code);
        if (['en', 'tr'].contains(lang.code)) await saveReview(t, tag);
        await press(t, key('face-2'));
        await t.enterText(key('birth'), '05041996');
        await press(t, key('enter'));
        if (['ru', 'ko', 'es'].contains(lang.code)) await saveReview(t, tag);
        expect(find.text(tr('الرئيسية')), findsWidgets);
        if (!coffeeEnabled) return;
        await press(t, key('coffee-open'));
        if (lang.code == 'fr') await saveReview(t, tag);
        await press(t, key('coffee-consent'));
        await press(t, key('coffee-join'));
        if (lang.code == 'zh') await saveReview(t, tag);
        await press(t, key('coffee-index'));
        if (lang.code == 'de') await saveReview(t, tag);
        expect(key('coffee-index-all'), findsOneWidget);
      });
    }
  }
  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'profile and appearance change language without resetting navigation at $width',
      (t) async {
        await mountReview(t, Size(width, 860), 1, false);
        await t.enterText(key('birth'), '05041996');
        await press(t, key('enter'));
        await press(t, find.text('شخصيتي'));
        await press(t, key('language-open'));
        await press(t, key('language-de'));
        expect(key('profile-list'), findsOneWidget);
        expect(displayMessages.code, 'de');
        await saveReview(t, 'profile-de-${width.toInt()}');
        await press(t, find.text(tr('الرئيسية')));
        await press(t, find.byTooltip(tr('مظهر التطبيق')));
        await press(t, key('language-menu'));
        await press(t, key('language-zh'));
        expect(displayMessages.code, 'zh');
        expect(key('coffee-open'), findsWidgets);
        expect(find.text(tr('شخصيتي')), findsWidgets);
      },
    );
  }
  testWidgets('cancel preserves selection, automatic clears the override', (
    t,
  ) async {
    await mountReview(t, const Size(320, 680), 1.25, true);
    await press(t, key('language-open'));
    await press(t, key('language-fr'));
    await press(t, key('language-open'));
    await press(t, find.byType(CloseButton));
    expect(displayMessages.code, 'fr');
    await press(t, key('language-open'));
    await press(t, key('language-auto'));
    expect(displayMessages.code, 'ar');
    expect(Directionality.of(t.element(key('enter'))), TextDirection.rtl);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(LanguageController.key), isFalse);
  });
}
