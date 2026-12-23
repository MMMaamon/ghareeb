import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/l10n/detection.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/example_readings.dart';
import 'package:ghareeb/local/world.dart';
import 'package:ghareeb/translation/online.dart';
import 'package:ghareeb/translation/phrases.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

const _original = 'The blue notebook is on my desk.';
const _arabic = 'الدفتر الأزرق على مكتبي.';

class _Fixture {
  final sent = <Uri>[];
  String post = 'Hello';
  String reply = 'Bonjour';
  bool visible = true;
  bool limited = false;

  Map<String, Object> member(String id) => {
    'id': id,
    'avatar': 1,
    'points': 0,
    'created_at': '2026-03-01T07:00:00Z',
    'name': id == 'me' ? 'ورق 120275' : 'نهر 122433',
  };

  Map<String, Object> entry(String id, String text, {bool comment = false}) => {
    'id': id,
    'author_id': comment ? 'me' : 'author',
    'kind': comment ? 'reply' : 'story',
    'topic': 'relations',
    'body': text,
    'created_at': comment ? '2026-04-08T17:08:00Z' : '2026-04-08T16:08:00Z',
    if (comment) 'parent_id': 'opening',
    'helpful': 0,
    'voted': false,
  };

  Future<http.Response> api(http.Request request) async {
    expect(request.url.path, '/api/community');
    expect(request.method, 'GET');
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'signedIn': true,
          'post_intents': true,
          'me': member('me'),
          'members': [member('author')],
          'posts': [
            if (visible) entry('answer', reply, comment: true),
            entry('opening', post),
          ],
        }),
      ),
      200,
    );
  }

  OnlineRequest online() => OnlineRequest(
    get: (url) async {
      sent.add(url);
      if (limited) return http.Response('', 429);
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'responseStatus': 200,
            'responseData': {'translatedText': _arabic},
          }),
        ),
        200,
      );
    },
    dispose: () {},
  );
}

Future<void> _mount(
  WidgetTester t,
  _Fixture f, {
  Size size = const Size(390, 844),
  double scale = 1,
  bool dark = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  t.platformDispatcher.platformBrightnessTestValue = dark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  SharedPreferences.setMockInitialValues({'ghareeb.language.v1': 'ar'});
  final prefs = await SharedPreferences.getInstance();
  final client = MockClient(f.api);
  addTearDown(client.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(prefs),
        liveHttpProvider.overrideWithValue(client),
        onlineFactoryProvider.overrideWithValue(f.online),
      ],
      child: const RepaintBoundary(
        key: ValueKey('review-screen'),
        child: LiveNetwork(),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _press(WidgetTester t, String id) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final page = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    await t.scrollUntilVisible(target, 160, scrollable: page);
    await t.pumpAndSettle();
  }
  await Scrollable.ensureVisible(t.element(target), alignment: .4);
  await t.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadReviewFonts();
    await PhraseBook.load();
  });

  test('The offline catalogue covers all fictional posts and replies', () {
    final seed = LocalWorld.seeded();
    final texts = seed.posts.values.map((p) => p['body'] as String).toSet();
    expect(texts, isNotEmpty);
    expect(texts.difference(exampleReadings.keys.toSet()), isEmpty);
    expect(
      exampleReadings.values.every((line) => line.trim().isNotEmpty),
      isTrue,
    );
  });

  testWidgets(
    'Local preview translates a seeded entry entirely on the device',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      // An Arabic reader needs no translation of Arabic words. This one
      // uses the app in English.
      final before = automaticLanguage;
      automaticLanguage = AppLanguage.english;
      addTearDown(() => automaticLanguage = before);
      await t.runAsync(
        () => const MessageDelegate().load(AppLanguage.english.locale),
      );
      final w = LocalWorld.seeded();
      SharedPreferences.setMockInitialValues({});
      await t.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('review-screen'),
          child: LocalPlayground(temporary: true, world: w),
        ),
      );
      await t.pumpAndSettle();
      final card = find
          .byWidgetPredicate(
            (v) =>
                v is TextButton &&
                v.key is ValueKey<String> &&
                (v.key as ValueKey<String>).value.startsWith('reading-toggle-'),
          )
          .first;
      final id = (t.widget<TextButton>(card).key as ValueKey<String>).value
          .substring('reading-toggle-'.length);
      final original = w.posts[id]!['body'] as String;
      await _press(t, 'reading-toggle-$id');
      expect(find.text(exampleReadings[original]!), findsOneWidget);
      expect(key('online-submit'), findsNothing);
      expect(w.posts[id]!['body'], original);
      await saveReview(t, 'live-local-reading');
      await _press(t, 'reading-toggle-$id');
      expect(find.text(original), findsWidgets);
      await _close(t);
    },
  );

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Live translation of post, comment, language change and original $variant',
      (t) async {
        final f = _Fixture();
        await _mount(t, f, size: size, scale: scale, dark: dark);
        await _press(t, 'reading-toggle-opening');
        expect(key('live-thread'), findsNothing);
        expect(find.text('مرحبًا'), findsOneWidget);
        expect(find.text('Bonjour'), findsOneWidget);
        await saveReview(t, 'live-translation-$variant');
        await _press(t, 'reading-target-opening');
        await _press(t, 'reading-choice-opening-ko');
        expect(find.text('안녕하세요'), findsOneWidget);
        await _press(t, 'reading-toggle-opening');
        expect(find.text('Hello'), findsOneWidget);
        await _press(t, 'reading-toggle-answer');
        expect(find.text('مرحبًا'), findsOneWidget);
        expect(find.text('Hello'), findsOneWidget);
        await _press(t, 'reading-toggle-answer');
        await _press(t, 'live-open-opening');
        await _press(t, 'reading-toggle-opening');
        await _press(t, 'reading-toggle-answer');
        expect(find.text('مرحبًا'), findsNWidgets(2));
        await saveReview(t, 'live-thread-translation-$variant');
        await _press(t, 'reading-toggle-answer');
        expect(find.text('Bonjour'), findsWidgets);
        expect(find.text('مرحبًا'), findsOneWidget);
        expect(f.sent, isEmpty);
        await _close(t);
      },
    );
  }

  testWidgets(
    'Live external fallback is per public text and sends only that text',
    (t) async {
      final f = _Fixture()
        ..post = _original
        ..reply = 'عندك دفتر من نفس النوع؟';
      await _mount(t, f);
      await _press(t, 'reading-toggle-opening');
      expect(f.sent, isEmpty);
      expect(key('online-session'), findsNothing);
      await saveReview(t, 'live-translation-consent');
      await _press(t, 'online-submit');
      expect(f.sent.single.host, 'api.mymemory.translated.net');
      expect(f.sent.single.queryParameters, {
        'q': _original,
        'langpair': 'en|ar',
      });
      expect(find.text(_arabic), findsOneWidget);
      await _press(t, 'reading-toggle-opening');
      expect(find.text(_original), findsOneWidget);
      await _press(t, 'reading-toggle-answer');
      expect(f.sent, hasLength(1));
      f.limited = true;
      await _press(t, 'online-submit');
      expect(f.sent.last.queryParameters['q'], f.reply);
      expect(find.text(f.reply), findsOneWidget);
      expect(key('online-submit'), findsOneWidget);
      await _close(t);
    },
  );

  testWidgets(
    'A refresh cannot attach a translation to replacement text or a withdrawn comment',
    (t) async {
      final f = _Fixture();
      await _mount(t, f, size: const Size(840, 1700));
      await _press(t, 'reading-toggle-opening');
      await _press(t, 'reading-toggle-answer');
      f.post = 'صاحب الموقف عدّل كلامه.';
      f.visible = false;
      await t.pump(const Duration(seconds: 13));
      await t.pumpAndSettle();
      expect(find.text('مرحبًا'), findsNothing);
      expect(key('reading-toggle-answer'), findsNothing);
      expect(find.text(f.post), findsOneWidget);
      expect(f.sent, isEmpty);
      await _close(t);
    },
  );
}
