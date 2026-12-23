import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';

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
    testWidgets('Anonymous conversations in ${lang.code} at 320px', (t) async {
      await mountReview(t, const Size(320, 640), 1.35, true);
      await press(t, key('language-open'));
      final option = key('language-${lang.code}');
      if (option.evaluate().isEmpty) {
        await t.drag(find.byType(ListView).last, const Offset(0, -420));
        await t.pumpAndSettle();
      }
      await press(t, option);
      expect(displayMessages.code, lang.code);
      await press(t, key('identity-preview'));
      await press(t, key('sample-choice-private'));
      expect(key('sample-followup'), findsOneWidget);
      await press(t, key('sample-perspective'));
      await press(t, key('perspective-attention'));
      expect(tr('لو إنت اللي اتقاطعت؟'), isNot('لو إنت اللي اتقاطعت؟'));
      for (final name in ['group', 'private']) {
        final line = t.widget<Text>(key('perspective-answer-$name')).data!;
        expect(line, isNotEmpty);
        expect(RegExp('[ء-ي]').hasMatch(line), isFalse);
      }
      await press(t, key('close-identity-preview'));
      await t.enterText(key('birth'), '15041995');
      await press(t, key('enter'));
      await press(t, key('encounter-open'));
      expect(
        Directionality.of(t.element(key('encounter-reader'))),
        TextDirection.ltr,
      );
      expect(find.text(tr('تعقيب من الطرف التاني')), findsOneWidget);
      expect(tr('مواقف وردود'), isNot('مواقف وردود'));
      await press(t, key('portrait-open'));
      await press(t, key('portrait-filter'));
      expect(find.textContaining(RegExp('[ء-ي]')), findsNothing);
      expect(key('portrait-line-t7-r4'), findsOneWidget);
      await press(t, key('portrait-back'));
      await press(t, key('encounter-compare'));
      await press(t, key('comparison-shared'));
      await press(t, key('comparison-after-1'));
      expect(
        find.text(tr('أكيد، والتفاصيل تفضل بينكم. حقّك عليّ إني سألت.')),
        findsOneWidget,
      );
      expect(find.textContaining(RegExp('[ء-ي]')), findsNothing);
      await press(t, key('comparison-back'));
      await press(t, key('comparison-back'));
      await press(t, key('encounter-next'));
      final text = t.widget<Text>(key('encounter-response')).data!;
      expect(text, isNotEmpty);
      expect(RegExp('[ء-ي]').hasMatch(text), isFalse);
      expect(find.textContaining('7951'), findsNothing);
      await press(t, key('encounter-previous'));
      await press(t, key('encounter-switch'));
      expect(find.text(tr('التعليق الأصلي')), findsOneWidget);
      await press(t, key('encounter-close'));
      await press(t, key('quick-reply-t0'));
      await press(t, key('reply-context-toggle'));
      await t.enterText(key('post-body'), 'A short reply');
      await t.pumpAndSettle();
      expect(key('reply-context-check'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
