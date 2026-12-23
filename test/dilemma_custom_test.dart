import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/scenarios/dilemma_catalog.dart';
import 'package:ghareeb/widgets/common/character_counter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

Future<void> _start(WidgetTester t) async {
  await t.enterText(key('birth'), '15041995');
  await press(t, key('enter'));
  await press(t, key('dilemma-open'));
  await press(t, key('dilemma-first-1'));
  await press(t, key('dilemma-write'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  final input = key('dilemma-input');
  final show = key('dilemma-show');
  TextField field(WidgetTester t) => t.widget<TextField>(input);

  for (final (size, scale, dark) in const [
    (Size(390, 844), 1.0, false),
    (Size(1280, 900), 1.0, false),
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, true),
    (Size(320, 640), 2.0, true),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Write and edit a private second reply at $variant', (t) async {
      await mountReview(t, size, scale, dark);
      await _start(t);
      final prefs = await SharedPreferences.getInstance();
      final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      final path = dilemmas.first.paths[1];
      expect(find.text(path.reply), findsOneWidget);
      expect(key('dilemma-second-0'), findsNothing);
      expect(field(t).enableIMEPersonalizedLearning, isFalse);
      for (final blank in ['', '  \n\t ', '\u200e\u200b\u2066\u200d']) {
        await t.enterText(input, blank);
        await t.pumpAndSettle();
        expect(t.widget<FilledButton>(show).onPressed, isNull);
      }
      const draft = '  أنا آسف إني حكيتها.  تحب أكلّمهم؟  ';
      await t.enterText(input, draft);
      await t.pumpAndSettle();
      expect(field(t).textDirection, TextDirection.rtl);
      expect(t.widget<FilledButton>(show).onPressed, isNotNull);
      FocusManager.instance.primaryFocus?.unfocus();
      await Scrollable.ensureVisible(t.element(input), alignment: .5);
      await t.pumpAndSettle();
      if (scale != 2) await saveReview(t, 'dilemma-own-$variant');
      await press(t, show);
      expect(input, findsNothing);
      expect(find.text(path.line), findsOneWidget);
      expect(find.text(path.reply), findsOneWidget);
      expect(
        t.widget<Text>(find.text(draft.trim())).textDirection,
        TextDirection.rtl,
      );
      await press(t, key('dilemma-edit'));
      expect(field(t).controller!.text, draft);
      const edit = 'I hear you.\nحقك عليّ.';
      await t.enterText(input, edit);
      await t.pumpAndSettle();
      expect(field(t).textDirection, TextDirection.ltr);
      await press(t, show);
      expect(t.widget<Text>(find.text(edit)).textDirection, TextDirection.ltr);
      expect(find.text(draft.trim()), findsNothing);
      await press(t, key('dilemma-next'));
      expect(find.text(dilemmas[1].prompt), findsOneWidget);
      expect(find.text(edit), findsNothing);
      await press(t, key('dilemma-first-1'));
      await press(t, key('dilemma-write'));
      expect(field(t).controller!.text, isEmpty);
      await press(t, key('dilemma-close'));
      expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('Back edits a preview, then returns to clean options', (t) async {
    await mountReview(t, const Size(390, 844), 1, false);
    await _start(t);
    const text = 'ردّ تجريبي عن الخلاف';
    await t.enterText(input, text);
    await t.pumpAndSettle();
    await press(t, show);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(field(t).controller!.text, text);
    await press(t, key('dilemma-back'));
    expect(input, findsNothing);
    expect(key('dilemma-second-0'), findsOneWidget);
    await press(t, key('dilemma-write'));
    expect(field(t).controller!.text, isEmpty);
    await t.enterText(input, text);
    await t.pumpAndSettle();
    await press(t, show);
    await press(t, key('dilemma-options'));
    expect(find.text(text), findsNothing);
    await press(t, key('dilemma-second-0'));
    expect(find.text(dilemmas.first.paths[1].options.first), findsOneWidget);
    expect(key('dilemma-edit'), findsNothing);
    await press(t, key('dilemma-change-second'));
    await press(t, key('dilemma-write'));
    expect(field(t).controller!.text, isEmpty);
    for (final action in ['change-first', 'story-2', 'close']) {
      await t.enterText(input, text);
      await t.pumpAndSettle();
      await press(t, key('dilemma-$action'));
      if (action == 'close') await press(t, key('dilemma-open'));
      await press(t, key('dilemma-first-1'));
      await press(t, key('dilemma-write'));
      expect(field(t).controller!.text, isEmpty);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('User wording that matches a translation key stays verbatim', (
    t,
  ) async {
    await mountReview(t, const Size(390, 844), 1, false);
    await press(t, key('language-open'));
    await press(t, key('language-en'));
    await _start(t);
    const keyText = 'ردّك التاني';
    await t.enterText(input, keyText);
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await press(t, show);
    expect(find.text(keyText), findsOneWidget);
    expect(input, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Counter and limit treat combined emoji as a single character', (
    t,
  ) async {
    await mountReview(t, const Size(320, 640), 2, true);
    await _start(t);
    final draft = '${"قّ" * 239}👩🏽‍💻';
    await t.enterText(input, '${draft}x');
    await t.pumpAndSettle();
    expect(field(t).controller!.text, draft);
    final count = t.widget<CharacterCounter>(
      find.descendant(of: input, matching: find.byType(CharacterCounter)),
    );
    expect(count.count, 240);
    expect(count.limit, 240);
    await press(t, show);
    expect(find.text(draft), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
