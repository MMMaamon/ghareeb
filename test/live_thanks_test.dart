import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

class _ThanksApi {
  final writes = <Json>[];
  final sent = <String>{};
  bool withdrawn = false, blocked = false, replaced = false, switched = false;
  Completer<bool>? receipt;
  static const listener = 'سحاب 638135';

  Json _person(String id, String name, int avatar) => {
    'id': id,
    'name': name,
    'avatar': avatar,
    'created_at': '2026-01-05T17:00:00Z',
    'points': 0,
  };

  Json _post(String id, String author, String body, {bool reply = false}) => {
    'id': id,
    'author_id': author,
    'kind': reply ? 'reply' : 'story',
    if (reply) 'parent_id': 'source',
    'topic': 'work',
    'body': body,
    'created_at': reply ? '2026-03-06T10:05:00Z' : '2026-03-06T10:00:00Z',
    'helpful': 0,
    'voted': false,
  };

  Json _event(
    String id,
    String actor,
    String post,
    String kind,
    String effect,
  ) => {
    'id': id,
    'actor': actor,
    'post': post,
    'kind': kind,
    'effect': effect,
    'created_at': '2026-03-06T10:15:00Z',
    if (kind == 'impact') 'thanked': sent.contains(id),
  };

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'GET') {
      final who = _person('listener', listener, 7);
      final data = {
        'signedIn': true,
        'me': _person(switched ? 'other' : 'writer', 'مدار 381100', 0),
        'members': [who, _person('host', 'نهر 247301', 5)],
        'blocked': [if (blocked) who],
        'posts': [
          _post(
            'source',
            'host',
            'زميلي قاطعني. بعد الاجتماع سألته إيه اللي كان شاغله.',
          ),
          if (!withdrawn)
            _post(
              'reply',
              'writer',
              'أنا بستنى لحد ما يخلّص كلامه وبسأله لو محتاج رأيي.',
              reply: true,
            ),
          _post('story', 'writer', 'رجعت لزميلي واعتذرت له قدّام الفريق.'),
        ],
        'my_impacts': {'post:source': 'perspective'},
        'activity': [
          if (replaced)
            _event('new', 'listener', 'reply', 'impact', 'support')
          else
            _event('first', 'listener', 'reply', 'impact', 'understood'),
          _event('second', 'host', 'source', 'thanks', 'perspective'),
          _event('third', 'listener', 'story', 'impact', 'relief'),
        ],
      };
      return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
    }
    final data = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
    writes.add(data);
    if (receipt != null && !await receipt!.future) {
      return http.Response('{"error":"gh_limit"}', 429);
    }
    final id = data['impact'] as String;
    if (data['enabled'] == true) {
      sent.add(id);
    } else {
      sent.remove(id);
    }
    return http.Response('{"ok":true}', 200);
  }
}

Future<_ThanksApi> _launch(
  WidgetTester t, {
  Size size = const Size(650, 1400),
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
      for (final i in [0, 5, 7]) {
        if (!context.mounted) return;
        await precacheImage(
          AssetImage(PersonaAvatar.characterAsset(i)),
          context,
        );
      }
    });
  }
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = _ThanksApi();
  final client = MockClient(api.handle);
  addTearDown(client.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(prefs),
        liveHttpProvider.overrideWithValue(client),
      ],
      child: const RepaintBoundary(
        key: ValueKey('review-screen'),
        child: LiveNetwork(),
      ),
    ),
  );
  await t.pumpAndSettle();
  await press(t, key('live-tab-2'));
  return api;
}

Future<void> _poll(WidgetTester t) async {
  await t.pump(const Duration(seconds: 13));
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('thank one reaction to a reply and undo · $variant', (t) async {
      final api = await _launch(t, size: size, scale: scale, dark: dark);
      expect(
        find.text('الشكر بينك وبين ${_ThanksApi.listener} بس.'),
        findsWidgets,
      );
      expect(api.writes, isEmpty);
      await saveReview(t, 'live-thanks-$variant');
      await press(t, key('live-thank-first'));
      expect(api.writes.single, {
        'op': 'thank',
        'viewer': 'writer',
        'impact': 'first',
        'enabled': true,
      });
      expect(
        find.text('شكرت ${_ThanksApi.listener} على التفاعل.'),
        findsOneWidget,
      );
      expect(key('live-thank-first'), findsNothing);
      expect(key('live-unthank-third'), findsNothing);
      await press(t, key('live-unthank-first'));
      expect(api.writes.last, {
        'op': 'thank',
        'viewer': 'writer',
        'impact': 'first',
        'enabled': false,
      });
      expect(api.sent, isEmpty);
      expect(key('live-thank-first'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('thanks appear under appreciation without a reciprocal button', (
    t,
  ) async {
    final api = await _launch(t);
    await press(t, key('live-activity-impact'));
    expect(find.textContaining('شكرك على تفاعلك'), findsOneWidget);
    expect(find.textContaining('غيّرت تفكيري'), findsOneWidget);
    expect(key('live-thank-second'), findsNothing);
    await press(t, key('live-thank-third'));
    expect(api.sent, {'third'});
    expect(key('live-thank-first'), findsOneWidget);
    await press(t, key('live-activity-reply'));
    expect(find.textContaining('شكرك على تفاعلك'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('stale event cannot acknowledge a replacement reaction', (
    t,
  ) async {
    final api = await _launch(t);
    final action = t.widget<FilledButton>(key('live-thank-first')).onPressed!;
    api.replaced = true;
    await _poll(t);
    expect(key('live-thank-new'), findsOneWidget);
    expect(key('live-thank-first'), findsNothing);
    action();
    await t.pumpAndSettle();
    expect(api.writes, isEmpty);
    api.withdrawn = true;
    await _poll(t);
    expect(key('live-thank-new'), findsNothing);
    api.blocked = true;
    await _poll(t);
    expect(key('live-thank-third'), findsNothing);
    expect(find.textContaining(_ThanksApi.listener), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a different account cannot retain the old action', (t) async {
    final api = await _launch(t);
    final action = t.widget<FilledButton>(key('live-thank-first')).onPressed!;
    api.switched = true;
    await _poll(t);
    expect(key('live-thank-first'), findsNothing);
    action();
    await t.pumpAndSettle();
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a pending thank is not duplicated or displayed after failure', (
    t,
  ) async {
    final api = await _launch(t);
    api.receipt = Completer<bool>();
    final button = key('live-thank-first');
    await t.tap(button);
    await t.pump();
    expect(t.widget<FilledButton>(button).onPressed, isNull);
    expect(api.writes, hasLength(1));
    api.receipt!.complete(false);
    await t.pumpAndSettle();
    expect(key('live-unthank-first'), findsNothing);
    expect(t.widget<FilledButton>(button).onPressed, isNotNull);
    expect(api.sent, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
