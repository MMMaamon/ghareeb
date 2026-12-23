import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/translation/online.dart';
import 'package:ghareeb/translation/online_consent.dart';
import 'package:ghareeb/translation/phrases.dart';
import 'package:ghareeb/translation/reading_language.dart';
import 'package:http/http.dart' as http;

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

const _post =
    'The last train left at sunrise. Did anyone see the violet bicycle by the old bridge?';
const _reply = 'Oui, je l’ai vue près du café ce matin.';
const _translated =
    'غادر آخر قطار عند شروق الشمس. هل رأى أحد الدراجة البنفسجية بجوار الجسر القديم؟';
const _comment = 'أيوه، شفتها جنب القهوة الصبح.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadReviewFonts();
    await PhraseBook.load();
  });

  for (final (size, scale, dark) in const [
    (Size(390, 844), 1.0, false),
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final view = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets(
      'Translate newly authored posts and comments in place at $view',
      (t) async {
        final requests = <Uri>[];
        Uri expected(String text, String pair) => Uri.https(
          'api.mymemory.translated.net',
          '/get',
          {'q': text, 'langpair': pair},
        );
        OnlineRequest connect() => OnlineRequest(
          get: (url) async {
            requests.add(url);
            final text = url.queryParameters['q'] == _post
                ? _translated
                : _comment;
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'responseStatus': 200,
                  'responseData': {'translatedText': text},
                }),
              ),
              200,
            );
          },
          dispose: () {},
        );
        await mountReview(t, size, scale, dark, online: connect);
        await press(t, key('face-2'));
        await t.enterText(key('birth'), '05041996');
        await press(t, key('enter'));
        final scope = ProviderScope.containerOf(
          t.element(find.byType(GhareebApp)),
          listen: false,
        );
        final board = scope.read(communityProvider.notifier);
        await board.publish('work', 'ask', _post);
        final id = scope.read(communityProvider).requireValue.threads.first.id;
        await board.publish('work', 'reply', _reply, parent: id);
        final reply = scope
            .read(communityProvider)
            .requireValue
            .replies[id]!
            .single
            .id;
        await t.pumpAndSettle();
        final toggle = key('reading-toggle-$id');
        void checkReply(String value) {
          expect(
            find.descendant(
              of: key('inline-reply-$reply'),
              matching: find.text(value),
            ),
            findsOneWidget,
          );
        }

        final replyToggle = key('reading-toggle-$reply');
        Future<void> frame(Finder widget, double alignment) async {
          await Scrollable.ensureVisible(
            t.element(widget),
            alignment: alignment,
          );
          await t.pumpAndSettle();
        }

        await press(t, toggle);
        expect(requests, isEmpty);
        expect(find.text(_post), findsOneWidget);
        expect(key('online-submit'), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
        await frame(size.width < 360 ? toggle : key('feed-surface-$id'), .08);
        await saveReview(t, 'online-offer-$view');
        await press(t, key('online-session'));
        await press(t, key('online-submit'));
        expect(requests, [expected(_post, 'en|ar')]);
        expect(find.text(_translated), findsOneWidget);
        await press(t, toggle);
        expect(find.text(_post), findsOneWidget);
        await press(t, toggle);
        expect(requests, hasLength(1));
        await press(t, key('replies-toggle-$id'));
        checkReply(_reply);
        expect(requests, hasLength(1));
        await press(t, replyToggle);
        expect(requests.last, expected(_reply, 'fr|ar'));
        checkReply(_comment);
        expect(find.byType(ThreadPage), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);
        await frame(key('feed-surface-$id'), size.width >= 880 ? .25 : .025);
        await saveReview(t, 'online-result-$view');
        expect(
          scope.read(communityProvider).requireValue.entries[id]!.body,
          _post,
        );
        expect(
          scope.read(communityProvider).requireValue.entries[reply]!.body,
          _reply,
        );
        expect(scope.read(onlineConsentProvider), (
          manual: true,
          automatic: false,
        ));
        await scope
            .read(readingLanguageProvider.notifier)
            .change(AppLanguage.arabic);
        await t.pumpAndSettle();
        expect(
          requests,
          hasLength(2),
          reason: 'Tap access cannot authorize automatic requests',
        );
        await press(t, key('reading-change'));
        await press(t, key('online-automatic'));
        await press(t, key('reading-language-ar'));
        await t.pumpAndSettle();
        expect(find.text(_translated), findsOneWidget);
        checkReply(_comment);
        expect(requests, hasLength(4));
        await press(t, key('reading-change'));
        await press(t, key('online-revoke'));
        await press(t, key('reading-language-ar'));
        expect(scope.read(onlineConsentProvider), (
          manual: false,
          automatic: false,
        ));
        expect(find.text(_post), findsOneWidget);
        checkReply(_reply);
        expect(requests, hasLength(4));
        expect(t.takeException(), isNull);
      },
    );
  }
}
