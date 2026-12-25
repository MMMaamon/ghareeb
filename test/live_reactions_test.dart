import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

class _Impacts {
  String host = 'host';
  bool showReply = true;
  final choices = <String, String>{};
  final writes = <Json>[];
  Completer<bool>? receipt;

  Json person(String id, int avatar) => {
    'id': id,
    'name': 'مدار 10000$avatar',
    'avatar': avatar,
    'created_at': '2026-01-05T17:00:00Z',
    'points': 0,
  };

  Json post(String id, String author, String body) => {
    'id': id,
    'author_id': author,
    'topic': 'work',
    'body': body,
    'kind': id == 'post' ? 'ask' : 'reply',
    if (id != 'post') 'parent_id': 'post',
    'helpful': 0,
    'voted': false,
    'created_at': id == 'post'
        ? '2026-03-06T10:00:00Z'
        : '2026-03-06T11:00:00Z',
  };

  Future<http.Response> handle(http.Request request) async {
    if (request.url.path != '/api/community') return http.Response('', 404);
    if (request.method == 'GET') {
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'signedIn': true,
            'me': person('reader', 0),
            'members': [person('host', 1), person('writer', 2)],
            'posts': [
              post(
                'post',
                host,
                'اتسرّعت وحكمت على زميلي قدام الفريق. أصلّح ده إزاي؟',
              ),
              if (showReply)
                post(
                  'reply',
                  'writer',
                  'اسأله الأول إيه اللي يريّحه. يمكن يفضّل إنك توضّح الموقف قدّامهم.',
                ),
            ],
            'my_impacts': choices,
          }),
        ),
        200,
      );
    }
    final body = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
    writes.add(body);
    if (receipt != null && !await receipt!.future) {
      return http.Response('{"error":"gh_limit"}', 429);
    }
    final target = body['post'] as String;
    final kind = body['kind'] as String?;
    if (kind == null) {
      choices.remove('$target:$target');
    } else {
      choices['$target:$target'] = kind;
    }
    return http.Response('{"ok":true}', 200);
  }
}

Future<void> _launch(
  WidgetTester t,
  _Impacts api, {
  Size size = const Size(800, 1500),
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
      for (var i = 0; i < 8; i++) {
        if (!context.mounted) return;
        await precacheImage(
          AssetImage(PersonaAvatar.characterAsset(i)),
          context,
        );
      }
    });
  }
  SharedPreferences.setMockInitialValues(nameless91);
  final prefs = await SharedPreferences.getInstance();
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
}

Future<void> _tap(WidgetTester t, String id) async {
  final control = key(id);
  if (control.evaluate().isEmpty) {
    final vertical = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await t.scrollUntilVisible(
      control,
      220,
      scrollable: vertical.last,
      maxScrolls: 12,
    );
    await t.pumpAndSettle();
  }
  if (control.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(control), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(control.hitTestable(), findsOneWidget, reason: id);
  await t.tap(control);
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
    testWidgets('a post reaction can be changed or removed at $variant', (
      t,
    ) async {
      final api = _Impacts();
      api.choices['post:post'] = 'support';
      await _launch(t, api, size: size, scale: scale, dark: dark);
      await _tap(t, 'live-impact-post');
      for (final kind in ImpactKind.values) {
        expect(key('live-effect-${kind.name}'), findsOneWidget);
      }
      expect(find.textContaining('مفيش عدّاد عام.'), findsOneWidget);
      expect(find.textContaining('100001'), findsNothing);
      await saveReview(t, 'live-reactions-$variant');
      await _tap(t, 'live-effect-support');
      expect(api.writes, isEmpty);
      await _tap(t, 'live-impact-post');
      await _tap(t, 'live-effect-perspective');
      expect(api.writes.single, {
        'op': 'impact',
        'post': 'post',
        'kind': 'perspective',
        'viewer': 'reader',
      });
      expect(
        find.descendant(
          of: key('live-impact-post'),
          matching: find.text(ImpactKind.perspective.label),
        ),
        findsOneWidget,
      );
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await _tap(t, 'live-impact-post');
      await _tap(t, 'live-effect-clear');
      expect(api.writes.last['kind'], isNull);
      expect(api.choices, isEmpty);
      expect(api.writes, hasLength(2));
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'reply actions never target the parent or allow self reaction at 200%',
    (t) async {
      final api = _Impacts()..host = 'reader';
      await _launch(t, api, size: const Size(320, 640), scale: 2);
      await _tap(t, 'live-open-post');
      expect(key('live-impact-post'), findsNothing);
      await _tap(t, 'live-impact-reply');
      await _tap(t, 'live-effect-relief');
      expect(api.choices, {'reply:reply': 'relief'});
      expect(api.writes.single['post'], 'reply');
      expect(find.text(ImpactKind.relief.label), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('a server refusal never confirms a reaction or repeats a tap', (
    t,
  ) async {
    final api = _Impacts()..receipt = Completer<bool>();
    await _launch(t, api);
    await _tap(t, 'live-impact-post');
    final choice = key('live-effect-laughter');
    await t.tap(choice);
    await t.tap(choice, warnIfMissed: false);
    await t.pump();
    // The network progress bar intentionally animates until the receipt.
    await t.pump(const Duration(milliseconds: 500));
    expect(api.writes, hasLength(1));
    expect(find.text('تفاعلك وصل.'), findsNothing);
    expect(find.text(ImpactKind.laughter.label), findsNothing);
    api.receipt!.complete(false);
    await t.pumpAndSettle();
    expect(api.choices, isEmpty);
    expect(find.text('تفاعلك وصل.'), findsNothing);
    expect(find.text(ImpactKind.laughter.label), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a newer selection or a withdrawal invalidates the open picker', (
    t,
  ) async {
    final api = _Impacts();
    await _launch(t, api);
    await _tap(t, 'live-impact-post');
    api.choices['post:post'] = 'understood';
    await t.pump(const Duration(seconds: 13));
    await t.pumpAndSettle();
    expect(key('live-effect-support'), findsNothing);
    await _tap(t, 'live-effect-close');
    await _tap(t, 'live-open-post');
    await _tap(t, 'live-impact-reply');
    api.showReply = false;
    await t.pump(const Duration(seconds: 13));
    await t.pumpAndSettle();
    expect(key('live-effect-support'), findsNothing);
    await _tap(t, 'live-effect-close');
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
