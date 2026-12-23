import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/scenarios/dilemma_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

Future<void> _enter(WidgetTester t) async {
  await press(t, key('face-2'));
  await t.enterText(key('birth'), '15041995');
  await press(t, key('enter'));
  await press(t, key('dilemma-open'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  for (final (size, scale, dark) in const [
    (Size(390, 844), 1.0, false),
    (Size(1280, 900), 1.0, false),
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, true),
    (Size(320, 640), 2.0, true),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Rehearse a disagreement at $variant, scale $scale', (t) async {
      await mountReview(t, size, scale, dark);
      await _enter(t);
      final prefs = await SharedPreferences.getInstance();
      final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      final story = dilemmas.first;
      final path = story.paths[1];

      expect(
        Directionality.of(t.element(key('dilemma-back'))),
        TextDirection.rtl,
      );
      expect(find.text(story.prompt), findsOneWidget);
      expect(find.text('تجربة خيالية، اختياراتك مش بتتحفظ.'), findsOneWidget);
      expect(key('dilemma-close').hitTestable(), findsOneWidget);
      expect(key('dilemma-back').hitTestable(), findsOneWidget);
      expect(key('dilemma-second-0'), findsNothing);
      for (final branch in story.paths) {
        expect(find.text(branch.line), findsOneWidget);
        expect(find.text(branch.reply), findsNothing);
      }
      if (scale != 2) await saveReview(t, 'dilemma-$variant');

      final choice = key('dilemma-first-1');
      await t.ensureVisible(choice);
      await t.pumpAndSettle();
      expect(t.getSize(choice).shortestSide, greaterThanOrEqualTo(48));
      final accessible = t.getSemantics(choice).getSemanticsData();
      expect(accessible.hasAction(ui.SemanticsAction.tap), isTrue);
      expect(accessible.label, contains(path.line));
      await press(t, choice);
      expect(find.text(path.line), findsOneWidget);
      expect(find.text(path.reply), findsOneWidget);
      for (final option in path.options) {
        expect(find.text(option), findsOneWidget);
      }
      expect(find.text(story.paths.first.reply), findsNothing);
      // At enlarged sizes a single viewport cannot show the story switcher
      // and all replies. Bring the new message into the reading area.
      if (size.width == 320) {
        await Scrollable.ensureVisible(
          t.element(find.text('الطرف التاني')),
          alignment: .04,
        );
        await t.pumpAndSettle();
        expect(key('dilemma-second-0').hitTestable(), findsOneWidget);
      }
      if (scale != 2) await saveReview(t, 'dilemma-turn-$variant');

      await press(t, key('dilemma-second-0'));
      expect(find.text(path.line), findsOneWidget);
      expect(find.text(path.reply), findsOneWidget);
      expect(find.text(path.options.first), findsOneWidget);
      expect(find.text(path.options.last), findsNothing);
      expect(key('dilemma-second-0'), findsNothing);
      if (size.width == 320) {
        await Scrollable.ensureVisible(
          t.element(find.text('الحوار بينكم')),
          alignment: .02,
        );
        await t.pumpAndSettle();
        expect(find.text(path.line).hitTestable(), findsOneWidget);
      }
      if (scale != 2) await saveReview(t, 'dilemma-end-$variant');

      await press(t, key('dilemma-change-second'));
      expect(find.text(path.reply), findsOneWidget);
      await press(t, key('dilemma-second-1'));
      expect(find.text(path.options.first), findsNothing);
      expect(find.text(path.options.last), findsOneWidget);
      await press(t, key('dilemma-change-first'));
      expect(find.text(path.reply), findsNothing);
      await press(t, key('dilemma-first-0'));
      expect(find.text(story.paths.first.reply), findsOneWidget);
      expect(find.text(path.reply), findsNothing);
      await press(t, key('dilemma-second-1'));
      await press(t, key('dilemma-next'));
      expect(find.text(dilemmas[1].prompt), findsOneWidget);
      expect(key('dilemma-change-second'), findsNothing);
      await press(t, key('dilemma-story-2'));
      expect(find.text(dilemmas.last.prompt), findsOneWidget);
      await press(t, key('dilemma-first-2'));
      await press(t, key('dilemma-second-0'));
      await press(t, key('dilemma-close'));
      expect(key('dilemma-open'), findsOneWidget);
      await press(t, key('dilemma-open'));
      expect(find.text(story.prompt), findsOneWidget);
      expect(key('dilemma-second-0'), findsNothing);
      await press(t, key('dilemma-back'));
      expect(key('dilemma-open'), findsOneWidget);
      expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Back, Escape and toolbar go back one reply at a time', (
    t,
  ) async {
    await mountReview(t, const Size(390, 844), 1, false);
    await _enter(t);
    for (final action in ['system', 'escape', 'toolbar']) {
      Future<void> back() async {
        switch (action) {
          case 'system':
            await t.binding.handlePopRoute();
          case 'escape':
            await t.sendKeyEvent(LogicalKeyboardKey.escape);
          case 'toolbar':
            await press(t, key('dilemma-back'));
        }
        await t.pumpAndSettle();
      }

      await press(t, key('dilemma-first-2'));
      await press(t, key('dilemma-second-1'));
      await back();
      expect(key('dilemma-second-1'), findsOneWidget);
      expect(find.text(dilemmas.first.paths.last.reply), findsOneWidget);
      await back();
      expect(key('dilemma-first-2'), findsOneWidget);
      expect(key('dilemma-second-1'), findsNothing);
      await back();
      expect(key('dilemma-open'), findsOneWidget);
      if (action != 'toolbar') await press(t, key('dilemma-open'));
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('Every story uses its own replies and can be revisited', (
    t,
  ) async {
    await mountReview(t, const Size(1280, 900), 1, false);
    await _enter(t);
    expect(dilemmas, hasLength(3));
    for (final story in dilemmas) {
      expect(find.text(story.prompt), findsOneWidget);
      expect(story.paths, hasLength(3));
      for (final (i, branch) in story.paths.indexed) {
        await press(t, key('dilemma-first-$i'));
        expect(find.text(branch.reply), findsOneWidget);
        expect(branch.options, hasLength(2));
        for (final option in branch.options) {
          expect(find.text(option), findsOneWidget);
        }
        if (i < 2) await press(t, key('dilemma-change-first'));
      }
      await press(t, key('dilemma-second-0'));
      await press(t, key('dilemma-next'));
    }
    expect(find.text(dilemmas.first.prompt), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
