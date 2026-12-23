import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/identity/character_scene.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  for (final (size, scale, dark) in const [
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
    (Size(320, 640), 1.35, false),
    (Size(320, 640), 2.0, true),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets('Switch roles and revisit either reaction at $variant', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      final prefs = await SharedPreferences.getInstance();
      Map<String, Object?> snapshot() => {
        for (final k in prefs.getKeys()) k: prefs.get(k),
      };
      final before = snapshot();
      final avatar = t.widget<Text>(key('selected-alias')).data;
      final dialog = find.byType(AlertDialog);
      final back = key('perspective-back');
      final mine = key('perspective-mine');
      final group = key('perspective-answer-group');
      final single = key('perspective-answer-private');
      for (final choice in ['group', 'private']) {
        await press(t, key('first-reply-$choice'));
        if (choice == 'private') await press(t, key('sample-compare'));
        await press(t, key('sample-perspective'));
        expect(find.byType(CharacterScene), findsOneWidget);
        expect(
          find.descendant(of: dialog, matching: find.byType(PersonaAvatar)),
          findsNothing,
        );
        expect(
          find.descendant(of: dialog, matching: find.text(avatar!)),
          findsNothing,
        );
        final notice = key('perspective-attention');
        expect(t.getSize(notice).height, greaterThanOrEqualTo(48));
        // Button-level style must keep the app's local glyph fallbacks.
        final paragraph = find
            .descendant(of: notice, matching: find.byType(RichText))
            .first;
        expect(
          t.widget<RichText>(paragraph).text.style?.fontFamilyFallback,
          containsAll(['Arabic', 'Hangul', 'Han']),
        );
        if (choice == 'group' && scale < 2) {
          await saveReview(t, 'sample-place-$variant');
        }
        await press(t, notice);
        expect(t.widget<Text>(mine).data, 'اتضايقت لما الكل بصّ لي.');
        expect(t.widget<Text>(group).data, startsWith('حقك عليّ'));
        expect(t.widget<Text>(single).data, startsWith('خلّينا هنا'));
        expect(
          t.getTopLeft(group).dy < t.getTopLeft(single).dy,
          choice == 'group',
        );
        if (choice == 'group' && scale < 2) {
          await saveReview(t, 'sample-listen-$variant');
        }
        await press(t, back);
        expect(mine, findsNothing);
        await press(t, key('perspective-finish'));
        expect(t.widget<Text>(group).data, startsWith('تمام، هاسيب'));
        expect(t.widget<Text>(single).data, startsWith('معاك حق'));
        expect(find.text('اتضايقت لما الكل بصّ لي.'), findsNothing);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(group, findsNothing);
        expect(notice, findsOneWidget);
        await press(t, back);
        expect(
          key('sample-other-first'),
          choice == 'private' ? findsOneWidget : findsNothing,
        );
        expect(key('sample-chosen'), findsOneWidget);
        await press(t, key('sample-perspective'));
        expect(mine, findsNothing);
        await press(t, notice);
        await press(t, key('close-identity-preview'));
        expect(dialog, findsNothing);
        expect(t.widget<Text>(key('selected-alias')).data, avatar);
        expect(snapshot(), before);
        expect(t.takeException(), isNull);
      }
    });
  }
}
