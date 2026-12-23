import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/post_artwork.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:ghareeb/translation/phrases.dart';
import 'package:ghareeb/translation/reading_language.dart';
import 'package:ghareeb/translation/sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Messages english, french;
  setUpAll(() async {
    await loadReviewFonts();
    await PhraseBook.load();
    english = await const MessageDelegate().load(AppLanguage.english.locale);
    french = await const MessageDelegate().load(AppLanguage.french.locale);
  });
  tearDown(() => activateMessages(Messages.arabic));

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final view = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Translate one card, one reply, then the whole feed at $view', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      await press(t, key('face-2'));
      await t.enterText(key('birth'), '05041996');
      await press(t, key('enter'));

      final scope = ProviderScope.containerOf(
        t.element(find.byType(GhareebApp)),
        listen: false,
      );
      final board = scope.read(communityProvider).requireValue;
      final preferences = await SharedPreferences.getInstance();
      Map<String, Object?> snapshot() => {
        for (final key in preferences.getKeys()) key: preferences.get(key),
      };
      final before = snapshot();
      final original = board.entries['t0']!.translationSource!;
      final translated = french.translations[original]!;
      final replies = board.replies['t0']!;
      final artwork = key('post-art-t0');
      final toggle = key('reading-toggle-t0');
      final language = key('reading-target-t0');
      final heading = key('author-name-t0');
      final disclosure = key('replies-toggle-t0');
      final panel = key('inline-replies-t0');

      Future<void> frame(Finder widget, double alignment) async {
        await Scrollable.ensureVisible(t.element(widget), alignment: alignment);
        await t.pumpAndSettle();
      }

      void checkPost(String text) {
        final post = t.widget<PostArtwork>(artwork);
        expect(post.title, text.split('\n').first);
        expect(post.body, text.split('\n').skip(1).join('\n'));
        expect(Localizations.localeOf(t.element(artwork)).languageCode, 'ar');
        expect(find.byType(ThreadPage), findsNothing);
        expect(find.byType(TranslationSheet), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);
      }

      void checkReply(String id, String text) {
        expect(
          find.descendant(
            of: key('inline-reply-$id'),
            matching: find.text(text),
          ),
          findsOneWidget,
        );
      }

      checkPost(original);
      expect(
        t.getTopLeft(toggle).dy,
        greaterThanOrEqualTo(t.getBottomLeft(artwork).dy),
      );
      await press(t, toggle);
      checkPost(english.translations[original]!);
      await press(t, toggle);
      checkPost(original);
      await press(t, toggle);
      checkPost(english.translations[original]!);
      await press(t, language);
      checkPost(english.translations[original]!);
      await press(t, key('reading-choice-t0-fr'));
      expect(key('reading-all-t0'), findsNothing);
      checkPost(translated);
      await frame(toggle, .25);
      expect(
        find.descendant(
          of: key('feed-surface-t1'),
          matching: find.text(board.entries['t1']!.body.split('\n').first),
        ),
        findsOneWidget,
      );
      await frame(heading, size.width >= 880 ? .33 : .025);
      await saveReview(t, 'inline-post-$view');

      // Leave the post in French and change just the most recent reply.
      await press(t, disclosure);
      expect(panel, findsOneWidget);
      final latest = replies.last;
      final replyToggle = key('reading-toggle-${latest.id}');
      await press(t, replyToggle);
      checkPost(translated);
      for (final reply in replies) {
        final source = reply.translationSource!;
        checkReply(
          reply.id,
          reply == latest ? english.translations[source]! : source,
        );
      }
      await frame(key('inline-heading-t0'), .12);
      await saveReview(t, 'inline-reply-$view');
      await press(t, replyToggle);
      checkReply(latest.id, latest.translationSource!);
      await press(t, disclosure);
      checkPost(translated);
      expect(scope.read(readingLanguageProvider), isNull);
      expect(snapshot(), before);

      // The wider preference requires a separate, explicit action.
      await press(t, language);
      await frame(language, size.width < 360 ? .1 : .45);
      await saveReview(t, 'inline-languages-$view');
      final apply = key('reading-all-t0');
      await frame(apply, .8);
      await t.tap(apply);
      await t.pumpAndSettle();
      expect(apply, findsNothing);
      expect(scope.read(readingLanguageProvider), AppLanguage.french);
      checkPost(translated);
      await frame(heading, .12);
      await saveReview(t, 'reading-feed-$view');

      await press(t, toggle);
      checkPost(original);
      await press(t, toggle);
      checkPost(translated);
      await press(t, disclosure);
      expect(panel, findsOneWidget);
      for (final reply in replies) {
        checkReply(reply.id, french.translations[reply.translationSource]!);
        final source = board.entries[reply.replyTo];
        if (source == null) continue;
        expect(
          find.descendant(
            of: key('inline-source-${reply.id}'),
            matching: find.text(french.translations[source.translationSource]!),
          ),
          findsOneWidget,
        );
      }
      await frame(key('inline-heading-t0'), .12);
      await saveReview(t, 'reading-replies-$view');
      expect(
        scope.read(communityProvider).requireValue.entries['t0']!.body,
        original,
      );
      expect(t.takeException(), isNull);
    });
  }
}
