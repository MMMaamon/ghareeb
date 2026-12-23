import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
    (Size(320, 640), 2.0, true),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Read both voices before joining at $variant', (t) async {
      await mountReview(t, size, scale, dark);
      final prefs = await SharedPreferences.getInstance();
      final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      final preview = key('identity-preview');
      final group = key('sample-choice-group');
      final private = key('sample-choice-private');
      final back = key('sample-back');
      final close = key('close-identity-preview');
      final chosen = key('sample-chosen');
      final next = key('sample-followup');

      expect(find.text('أنهي ردّ أقرب لك؟'), findsOneWidget);
      // Each short reply goes straight to the same voice in a second
      // situation, without binding it to the selected portrait or profile.
      final alias = t.widget<Text>(key('selected-alias')).data;
      for (final (name, line, first, second) in [
        ('group', '«نسمع باقي الفكرة؟»', 'هقول للمجموعة', 'هقول للكل'),
        ('private', '«نكمل على جنب؟»', 'هسأل على انفراد', 'هقرّب بالشمسية'),
      ]) {
        final direct = key('first-reply-$name');
        expect(t.getSemantics(direct).label, line);
        expect(t.getSize(direct).shortestSide, greaterThanOrEqualTo(48));
        final face = key('face-0');
        if (size.width >= 860) {
          expect(t.getCenter(direct).dx, greaterThan(t.getCenter(face).dx));
        } else {
          expect(t.getBottomLeft(direct).dy, lessThan(t.getTopLeft(face).dy));
        }
        await press(t, direct);
        expect(t.widget<Text>(chosen).data, startsWith(first));
        expect(t.widget<Text>(next).data, startsWith(second));
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(alias!),
          ),
          findsNothing,
        );
        final compare = key('sample-compare');
        expect(key('sample-other-first'), findsNothing);
        await press(t, compare);
        final alternate = key('sample-other-followup');
        expect(
          t.widget<Text>(key('sample-other-first')).data,
          startsWith(name == 'group' ? 'هسأل على انفراد' : 'هقول للمجموعة'),
        );
        expect(
          t.widget<Text>(alternate).data,
          startsWith(name == 'group' ? 'هقرّب بالشمسية' : 'هقول للكل'),
        );
        await t.ensureVisible(alternate);
        await t.pumpAndSettle();
        if (name == 'group' && scale != 2) {
          await saveReview(t, 'sample-both-$variant');
        }
        if (name == 'group') {
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
        } else {
          await press(t, compare);
        }
        expect(alternate, findsNothing);
        expect(t.widget<Text>(next).data, startsWith(second));
        await press(t, back);
        expect(group, findsOneWidget);
        expect(private, findsOneWidget);
        await press(t, close);
        expect(t.widget<Text>(key('selected-alias')).data, alias);
        expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
      }
      await press(t, preview);
      for (final action in [group, private]) {
        await t.ensureVisible(action);
        await t.pumpAndSettle();
        expect(action.hitTestable(), findsOneWidget);
        expect(t.getSize(action).shortestSide, greaterThanOrEqualTo(48));
        final data = t.getSemantics(action).getSemanticsData();
        expect(data.hasAction(ui.SemanticsAction.tap), isTrue);
        expect(data.label, matches(RegExp('[ء-ي]')));
      }

      await press(t, group);
      expect(t.widget<Text>(chosen).data, startsWith('هقول للمجموعة'));
      expect(t.widget<Text>(next).data, startsWith('هقول للكل'));
      expect(find.textContaining('هسأل على انفراد'), findsNothing);
      expect(key('scenario-open'), findsNothing);
      expect(key('post-body'), findsNothing);
      expect(back.hitTestable(), findsOneWidget);
      expect(close.hitTestable(), findsOneWidget);
      await t.ensureVisible(next);
      await t.pumpAndSettle();
      expect(next.hitTestable(), findsOneWidget);
      if (scale != 2) await saveReview(t, 'sample-followup-$variant');

      await press(t, back);
      expect(group, findsOneWidget);
      expect(next, findsNothing);
      await press(t, private);
      expect(t.widget<Text>(chosen).data, startsWith('هسأل على انفراد'));
      expect(t.widget<Text>(next).data, startsWith('هقرّب بالشمسية'));
      expect(find.textContaining('هقول للكل'), findsNothing);

      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(next, findsNothing);
      expect(private, findsOneWidget);
      await press(t, private);
      await press(t, close);
      expect(next, findsNothing);
      expect(preview, findsOneWidget);
      await press(t, preview);
      expect(group, findsOneWidget);
      expect(private, findsOneWidget);
      expect(next, findsNothing);
      await press(t, close);

      expect(t.widget<TextField>(key('birth')).controller!.text, isEmpty);
      expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
      expect(t.takeException(), isNull);
    });
  }
}
