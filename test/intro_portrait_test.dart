import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/identity/character_scene.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadReviewFonts();
    for (final lang in AppLanguage.values) {
      await const MessageDelegate().load(lang.locale);
    }
  });
  tearDown(() => activateMessages(Messages.arabic));

  for (final (size, scale, dark) in const [
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
    (Size(320, 640), 1.35, false),
    (Size(320, 640), 2.0, true),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets(
      'Revisit three fictional exchanges before joining at $variant',
      (t) async {
        await mountReview(t, size, scale, dark);
        final prefs = await SharedPreferences.getInstance();
        Map<String, Object?> snapshot() => {
          for (final key in prefs.getKeys()) key: prefs.get(key),
        };
        final before = snapshot();
        final alias = t.widget<Text>(key('selected-alias')).data!;
        final open = key('intro-portrait');
        final previous = key('intro-portrait-previous');
        final next = key('intro-portrait-next');
        final close = key('intro-portrait-close');
        final heading = key('intro-portrait-heading');
        final dialog = find.byType(AlertDialog);
        expect(t.getSemantics(open).label, 'شخص واحد في ٣ مواقف');
        expect(t.getSize(open).height, greaterThanOrEqualTo(48));
        await press(t, open);
        for (final (index, title, feedback, response) in [
          (0, 'بعد يوم صعب', 'هرتّب كلامي شوية.', 'براحتك، أنا هنا.'),
          (1, 'قدّام الفريق', 'بس الكل شكرك إنت.', 'حقك عليّ.'),
          (
            2,
            'صورة الخروجة',
            'بفضّل إن الصورة ما تتبعتش خالص.',
            'تمام، مش هبعتها تاني.',
          ),
        ]) {
          expect(t.widget<Text>(heading).data, title);
          expect(find.byType(CharacterScene), findsOneWidget);
          expect(find.text('نفس الشخص'), findsNWidgets(2));
          expect(find.text('الطرف التاني'), findsNWidgets(2));
          expect(
            find.descendant(of: dialog, matching: find.text(alias)),
            findsNothing,
          );
          expect(
            find.descendant(of: dialog, matching: find.byType(PersonaAvatar)),
            findsNothing,
          );
          expect(key('scenario-open'), findsNothing);
          expect(previous, index == 0 ? findsNothing : findsOneWidget);
          expect(next, index == 2 ? findsNothing : findsOneWidget);
          expect(close.hitTestable(), findsOneWidget);
          expect(t.widget<Text>(key('intro-portrait-line-2')).data, feedback);
          final end = key('intro-portrait-line-3');
          expect(t.widget<Text>(end).data, startsWith(response));
          if (index == 1 && scale < 2) {
            await saveReview(t, 'intro-portrait-$variant');
          }
          for (var i = 0; i < 4; i++) {
            final turn = key('intro-portrait-line-$i');
            await t.ensureVisible(turn);
            await t.pumpAndSettle();
            expect(turn.hitTestable(), findsOneWidget);
          }
          if (index < 2) await press(t, next);
        }
        expect(
          find.text('إيه اللي لاحظته لما حد اعترض على تصرّفه؟'),
          findsOneWidget,
        );
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(t.widget<Text>(heading).data, 'قدّام الفريق');
        await press(t, previous);
        expect(t.widget<Text>(heading).data, 'بعد يوم صعب');
        await press(t, next);
        await press(t, close);
        expect(dialog, findsNothing);
        await press(t, open);
        expect(t.widget<Text>(heading).data, 'بعد يوم صعب');
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(dialog, findsNothing);
        expect(t.widget<Text>(key('selected-alias')).data, alias);
        expect(t.widget<TextField>(key('birth')).controller!.text, isEmpty);
        expect(snapshot(), before);
        expect(t.takeException(), isNull);
      },
    );
  }

  for (final lang in AppLanguage.values.skip(1)) {
    testWidgets('Read all three scenes in ${lang.code} at 320px', (t) async {
      await mountReview(t, const Size(320, 640), 1.35, true);
      await press(t, key('language-open'));
      final option = key('language-${lang.code}');
      if (option.evaluate().isEmpty) {
        await t.drag(find.byType(ListView).last, const Offset(0, -420));
        await t.pumpAndSettle();
      }
      await press(t, option);
      expect(displayMessages.code, lang.code);
      await press(t, key('intro-portrait'));
      for (var i = 0; i < 3; i++) {
        final dialog = find.byType(AlertDialog);
        expect(dialog, findsOneWidget);
        expect(
          find.descendant(
            of: dialog,
            matching: find.textContaining(RegExp('[ء-ي]')),
          ),
          findsNothing,
        );
        final end = key('intro-portrait-line-3');
        await t.ensureVisible(end);
        await t.pumpAndSettle();
        expect(end.hitTestable(), findsOneWidget);
        if (i < 2) await press(t, key('intro-portrait-next'));
      }
      await press(t, key('intro-portrait-close'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
