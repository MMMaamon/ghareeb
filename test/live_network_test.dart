import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:flutter/services.dart';
import 'package:ghareeb/live/site_mode.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

const _alias = 'وتر 580741';
const _story =
    'زميلي كان بيشرح اقتراحه واتقاطع أكتر من مرة. لما جه دوري رجّعت له الكلمة، بس حسّيت إني حرجته. أفتح معاه الموضوع؟';
const _reply =
    'شكرًا إنك استنيتني أكمّل. أكتر حاجة فرقت معايا ساعتها إن حد كان سامعني.';
Map<String, Object> _member(String id, String name, int avatar) => {
  'id': id,
  'name': name,
  'avatar': avatar,
  'created_at': '2026-03-01T07:00:00Z',
  'points': 0,
};

class _Api {
  bool auth = false, joined = false, seen = false, saved = false;
  int? chosen;
  int writes = 0;
  bool conversation = false;
  bool redacted = false;
  final times = List.generate(
    4,
    (i) => DateTime.utc(2026, 5, 5, 10, i).toIso8601String(),
  );

  final now = DateTime.now()
      .toUtc()
      .subtract(const Duration(minutes: 8))
      .toIso8601String();
  Future<http.Response> handle(http.Request request) async {
    if (request.url.path == '/api/account') {
      writes++;
      final payload = jsonDecode(utf8.decode(request.bodyBytes)) as Map;
      if (payload['op'] == 'logout') {
        auth = false;
        return http.Response('{"ok":true}', 200);
      }
      if (payload['username'] == 'invite_only' &&
          payload['invite75'] != '0123456789abcdef01234567') {
        return http.Response('{"error":"gh_invite"}', 403);
      }
      if (payload['username'] == 'unavailable') {
        return http.Response('{"error":"gh_taken"}', 409);
      }
      if (payload['password'] != '1' * 64) {
        return http.Response('{"error":"gh_login"}', 401);
      }
      auth = true;
      return http.Response(
        jsonEncode({
          'ok': true,
          'token': 'a' * 64,
          'vault': {'pub': 'test', 'wrapped': 'test'},
        }),
        200,
      );
    }
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      expect(request.headers['X-Ghareeb'], '1');
      final payload =
          jsonDecode(utf8.decode(request.bodyBytes)) as Map<String, dynamic>;
      if (payload['op'] != 'join') expect(payload['viewer'], 'me');
      switch (payload['op']) {
        case 'join':
          expect(payload['adult'], true);
          chosen = payload['avatar'] as int;
          joined = true;
        case 'seen':
          seen = true;
        case 'save':
          saved = payload['enabled'] as bool;
        default:
          fail('Unexpected write');
      }
      return http.Response('{"ok":true}', 200);
    }
    final data = {
      'signedIn': auth,
      if (auth && joined) ...{
        'post_intents': true,
        'watched': [if (conversation) 'p'],
        'hasUnreadDirect': conversation,
        'me': _member('me', 'أفق 865421', chosen ?? 2),
        'members': [_member('b', _alias, 6), _member('c', 'ورق 450337', 1)],
        'saved': [if (saved) 'p'],
        'following': ['b'],
        'mutual': ['b'],
        'posts': [
          if (conversation)
            for (final i in [1, 2, 3])
              if (i != 2 || !redacted)
                {
                  'id': 'q$i',
                  'parent_id': 'p',
                  'topic': 'work',
                  'author_id': i == 2 ? 'b' : 'c',
                  'kind': 'reply',
                  'helpful': 0,
                  'voted': false,
                  'created_at': times[i],
                  if (i > 1) 'reply_to': 'q${i - 1}',
                  'body': [
                    '',
                    'جرّب تدي له فرصة.',
                    'قال لي إنه اتكسف.',
                    'خلاص، اسأله على انفراد.',
                  ][i],
                },
          {
            'id': 'p',
            'author_id': 'b',
            'kind': 'story',
            'topic': 'work',
            'body': _story,
            'intent': 'advice',
            'created_at': now,
            'helpful': 0,
            'voted': false,
          },
          {
            'id': 'my',
            'author_id': 'me',
            'kind': 'reply',
            'parent_id': 'p',
            'topic': 'work',
            'body': 'ممكن تسيب له اختيار إنه يكمل أو لأ.',
            'created_at': now,
            'helpful': 0,
            'voted': false,
          },
          {
            'id': 'r',
            'author_id': 'c',
            'kind': 'reply',
            'reply_to': 'my',
            'parent_id': 'p',
            'topic': 'work',
            'body': _reply,
            'created_at': now,
            'helpful': 0,
            'voted': false,
          },
        ],
        'activity': [
          {'actor': 'c', 'kind': 'reply', 'post': 'r', 'created_at': now},
          {'actor': 'b', 'kind': 'follow', 'created_at': now},
        ],
        if (seen) 'seenAt': now,
      },
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<_Api> _launch(
  WidgetTester t, {
  Size size = const Size(850, 1900),
  double scale = 1,
  bool dark = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  t.platformDispatcher.platformBrightnessTestValue = dark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  if (captureReview) {
    await t.pumpWidget(const SizedBox.shrink());
    final context = t.element(find.byType(SizedBox));
    await t.runAsync(() async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      for (final asset in manifest.listAssets().where(
        (x) =>
            x.startsWith('branding/characters/') ||
            (x.startsWith('branding/') && RegExp(r'\.(jpg|webp)$').hasMatch(x)),
      )) {
        if (!context.mounted) return;
        await precacheImage(AssetImage(asset), context);
      }
    });
  }

  SharedPreferences.setMockInitialValues(nameless91);
  final prefs = await SharedPreferences.getInstance();
  final api = _Api();
  final httpClient = MockClient(api.handle);
  addTearDown(httpClient.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(prefs),
        liveHttpProvider.overrideWithValue(httpClient),
        liveVaultProvider.overrideWithValue(
          (input) async => {
            'password': input['password'] == 'ordinaryStrongTest'
                ? '1' * 64
                : '0' * 64,
            'vault': {'pub': 'test', 'wrapped': 'test'},
            'local': 'test',
            'code': 'abcde-12345-abcde-12345-abcde-12345-abcde-12345',
          },
        ),
      ],
      child: const RepaintBoundary(
        key: ValueKey('review-screen'),
        child: LiveNetwork(),
      ),
    ),
  );
  await t.pumpAndSettle();
  return api;
}

Future<void> _press(WidgetTester t, String id) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final page = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    await t.scrollUntilVisible(target, 240, scrollable: page);
    await t.pumpAndSettle();
  }
  if (target.hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  test('Only the exact hosted HTTPS origin enables social features', () {
    const site = 'ghareeb-community.lastinglapis1.chatgpt.site';
    expect(isGhareebSite(Uri.parse('https://$site/')), isTrue);
    for (final value in [
      'file:///downloads/Ghareeb.html',
      'http://localhost:8000',
      'https://$site:8800',
      'http://$site',
      'https://$site.example.org',
    ]) {
      expect(isGhareebSite(Uri.parse(value)), isFalse);
    }
  });
  test('Shared links whitelist a single public resource', () {
    const id = '02a753e2-fa8c-4a58-93eb-e3477758daba';
    expect(liveFocus(Uri.parse('/?person=$id&password=ignored')), {
      'person': id,
    });
    expect(liveFocus(Uri.parse('/?post=$id')), {'post': id});
    for (final url in [
      '/?person=x',
      '/?post=$id&person=$id',
      '/?post=$id&post=$id',
      '/?session=secret',
    ]) {
      expect(liveFocus(Uri.parse(url)), isEmpty);
    }
  });
  testWidgets('Rules and invite gate never submit an account by opening', (
    t,
  ) async {
    final api = await _launch(t);
    await _press(t, 'live-toggle-register');
    await _press(t, 'register75-rules');
    expect(find.text('قبل ما تشارك'), findsOneWidget);
    Navigator.pop(t.element(find.text('قبل ما تشارك')));
    await t.pumpAndSettle();
    expect(api.writes, 0);
    expect(key('register75-code'), findsNothing);
    await t.enterText(key('live-username'), 'invite_only');
    await t.enterText(key('live-password'), 'ordinaryStrongTest');
    await _press(t, 'live-adult');
    await _press(t, 'live-register');
    expect(api.auth, isFalse);
    expect(key('register75-code'), findsOneWidget);
    await t.enterText(key('register75-code'), '0123456789abcdef01234567');
    await _press(t, 'live-register');
    expect(api.auth, isTrue);
    expect(api.writes, 2);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });
  testWidgets(
    'Login, validation, registration and logout use separate credentials',
    (t) async {
      final api = await _launch(t);
      Future<void> type(String field, String text) async {
        await t.enterText(key('live-$field'), text);
        await t.pumpAndSettle();
      }

      await _press(t, 'live-signin');
      expect(api.writes, 0);
      await type('username', 'member_123');
      await type('password', 'incorrect-password');
      await _press(t, 'live-signin');
      expect(key('live-login-error'), findsOneWidget);
      await _press(t, 'live-toggle-register');
      await type('username', 'unavailable');
      await type('password', 'ordinaryStrongTest');
      // One password with a way to look at it, and the age on the same page.
      expect(key('live-repeat'), findsNothing);
      await _press(t, 'live-register');
      expect(api.writes, 1);
      expect(find.textContaining('غريب للبالغين بس'), findsOneWidget);
      await _press(t, 'live-adult');
      expect(find.textContaining('غريب للبالغين بس'), findsNothing);
      await _press(t, 'live-register');
      expect(key('live-login-error'), findsOneWidget);
      await type('username', 'نور ٤٣');
      await _press(t, 'live-register');
      expect(find.textContaining('ممكن تكتبه كده: نور_٤٣'), findsOneWidget);
      await type('username', 'نور_٤٣');
      await _press(t, 'live-register');
      await _press(t, 'live-reveal-code');
      await _press(t, 'live-code-saved');
      await _press(t, 'live-code-done');
      // Nothing else to fill in: the member lands on the home page.
      expect(key('live-join'), findsNothing);
      expect(api.chosen, inInclusiveRange(0, 7));
      await _press(t, 'live-tab-4');
      await _press(t, 'live-logout');
      expect(key('live-signin'), findsOneWidget);
      expect(api.auth, false);
      expect(api.writes, 4);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'A direct return is highlighted until the middle reply disappears',
    (t) async {
      final api = await _launch(t);
      api.auth = api.joined = api.conversation = true;
      final ctl = ProviderScope.containerOf(
        t.element(find.byType(LiveNetwork)),
        listen: false,
      ).read(liveProvider.notifier);
      await ctl.refresh();
      await t.pumpAndSettle();
      expect(t.widget<Badge>(key('live-badge-3').first).isLabelVisible, isTrue);
      await _press(t, 'live-feed-exchanges');
      expect(key('live-return-q3'), findsOneWidget);
      expect(find.text(_alias), findsNothing);
      api.redacted = true;
      await ctl.refresh();
      await t.pumpAndSettle();
      expect(key('live-return-q3'), findsNothing);
      await _press(t, 'live-feed-watched');
      expect(key('live-card-p'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
    (Size(320, 640), 2.0, true),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets(
      'Welcome, consent, activity, privacy and account reset $variant',
      (t) async {
        final api = await _launch(t, size: size, scale: scale, dark: dark);
        final controller = ProviderScope.containerOf(
          t.element(find.byType(LiveNetwork)),
          listen: false,
        ).read(liveProvider.notifier);
        expect(key('live-signin'), findsOneWidget);
        expect(key('live-demo'), findsOneWidget);
        await saveReview(t, 'network-welcome-$variant');
        await _press(t, 'live-forgot');
        await saveReview(t, 'network-reset-$variant');
        await _press(t, 'live-toggle-register');
        await _press(t, 'live-toggle-register');
        expect(key('live-register'), findsOneWidget);
        await saveReview(t, 'network-register-$variant');
        api.auth = true;
        await controller.refresh();
        await t.pumpAndSettle();
        expect(t.widget<FilledButton>(key('live-join')).onPressed, isNull);
        await saveReview(t, 'network-join-$variant');
        await _press(t, 'live-avatar-2');
        await _press(t, 'live-adult');
        await _press(t, 'live-join');
        expect(api.chosen, 2);
        expect(key('live-home'), findsOneWidget);
        expect(find.text(_alias), findsNothing);
        await saveReview(t, 'network-home-$variant');
        await _press(t, 'live-mask');
        await _press(t, 'live-save-p');
        expect(api.saved, true);
        await _press(t, 'live-tab-1');
        expect(find.text(_story), findsOneWidget);
        expect(find.text(_alias), findsOneWidget);
        await _press(t, 'live-tab-2');
        expect(find.text(_reply), findsOneWidget);
        await saveReview(t, 'network-activity-$variant');
        await _press(t, 'live-read');
        expect(api.seen, true);
        expect(key('live-read'), findsNothing);
        await _press(t, 'live-tab-4');
        expect(key('live-my-portrait'), findsOneWidget);
        api.auth = false;
        await t.pump(const Duration(seconds: 13));
        await t.pumpAndSettle();
        expect(key('live-signin'), findsOneWidget);
        expect(find.text(_story), findsNothing);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
