import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:ghareeb/translation/phrases.dart';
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
  String output(WidgetTester tester) =>
      tester.widget<SelectableText>(key('translation-text')).data!;
  Future<void> enter(WidgetTester tester) async {
    await press(tester, key('face-2'));
    await tester.enterText(key('birth'), '05041996');
    await press(tester, key('enter'));
  }

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final view = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Read replies in French and translate a draft at $view', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      await enter(t);
      final scope = ProviderScope.containerOf(
        t.element(find.byType(GhareebApp)),
        listen: false,
      );
      final board = scope.read(communityProvider).requireValue;
      final replies = board.replies['t0']!;
      final french = await const MessageDelegate().load(
        AppLanguage.french.locale,
      );
      final prefs = await SharedPreferences.getInstance();
      final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      await press(t, key('reading-toggle-t0'));
      await press(t, key('reading-target-t0'));
      expect(key('translation-close'), findsNothing);
      final button = key('reading-reader-t0');
      final next = key('translation-next');
      final previous = key('translation-previous');
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      final artwork = key('post-art-t0');
      final position = t.getTopLeft(artwork);
      await press(t, button);
      expect(output(t), contains('careers'));
      expect(t.widget<IconButton>(previous).onPressed, isNull);
      await press(t, key('translate-target'));
      await press(t, key('translate-language-fr'));
      final root = output(t);
      final nextPosition = t.getCenter(next);
      for (final reply in replies) {
        await press(t, next);
        expect(t.getCenter(next), nextPosition);
        expect(output(t), french.translations[reply.translationSource]);
        if (reply == replies.first) {
          await press(t, key('translation-toggle'));
          expect(t.getCenter(next), nextPosition);
          await saveReview(t, 'translation-reader-$view');
        }
      }
      expect(t.widget<IconButton>(next).onPressed, isNull);
      for (final _ in replies) {
        await press(t, previous);
      }
      expect(output(t), root);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(t.getTopLeft(artwork), position);
      expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
      await press(t, key('quick-reply-t0'));
      const draft = 'أنا من مصر. بحب القراءة. ممكن نتكلم بكرة؟';
      await t.enterText(key('post-body'), draft);
      await t.pumpAndSettle();
      await press(t, key('translate-draft'));
      expect(output(t), contains('I love reading.'));
      expect(output(t), contains('Can we talk tomorrow?'));
      await press(t, key('translation-toggle'));
      await saveReview(t, 'translation-compose-$view');
      await press(t, key('translation-apply'));
      await press(t, key('translation-undo'));
      expect(t.widget<TextField>(key('post-body')).controller!.text, draft);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Swapping languages uses the result and clears stale output', (
    t,
  ) async {
    await mountReview(t, const Size(390, 844), 1, false);
    await press(t, key('translate-write'));
    await t.enterText(
      key('translation-input'),
      'I love reading. Can we talk tomorrow?',
    );
    await t.pumpAndSettle();
    await press(t, key('translation-run'));
    final arabic = output(t);
    expect(arabic, contains('بحب القراءة'));
    await press(t, key('translation-swap'));
    expect(
      t.widget<TextField>(key('translation-input')).controller!.text,
      arabic,
    );
    expect(output(t), 'I love reading. Can we talk tomorrow?');
    await t.enterText(key('translation-input'), '');
    await t.pumpAndSettle();
    expect(key('translation-swap'), findsNothing);
    expect(key('translation-text'), findsNothing);
  });

  testWidgets('Repository changes close the live discussion reader', (t) async {
    await mountReview(t, const Size(390, 844), 1, false);
    await enter(t);
    final scope = ProviderScope.containerOf(
      t.element(find.byType(GhareebApp)),
      listen: false,
    );
    await press(t, key('reading-toggle-t0'));
    await press(t, key('reading-target-t0'));
    await press(t, key('reading-reader-t0'));
    await press(t, key('translation-next'));
    expect(key('translation-text'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    scope.updateOverrides([
      repositoryProvider.overrideWithValue(DemoRepository(prefs)),
      localStoreProvider.overrideWithValue(prefs),
    ]);
    await scope.read(communityProvider.future);
    await t.pumpAndSettle();
    expect(key('translation-text'), findsNothing);
    expect(key('translation-next'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
