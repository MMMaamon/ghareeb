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
import 'widget_helpers.dart' show key, nameless91;

const _owner = 'ورق 839554';
const _peer = 'وتر 272512';
const _opening = 'زميلي اتلخبط في الاجتماع. كمّلت كلامه عشان ألحق الوقت.';
const _comment = 'أنا استنيت لحد ما زميلي طلب مني أدخل، وساعتها الاجتماع خلص.';
const _current = 'هقوله قبل الاجتماع نتفق على إشارة، عشان يفضل القرار في إيده.';
const _earlier = 'هسأله حابب أساعد إزاي قبل ما أتصرف.';
const _direct = 'هستنى ثواني عشان أسيب له مساحة يجمع أفكاره.';
const _response = 'اعتذرت له واتفقنا نتكلم بعد الاجتماع.';

Json _person(String id, String alias, int avatar) => {
  'id': id,
  'name': alias,
  'avatar': avatar,
  'points': 0,
  'created_at': '2026-04-08T06:00:00Z',
};

Json _entry(
  String id,
  String author,
  int time,
  String body, {
  String? to,
  String? style,
}) => {
  'id': id,
  'author_id': author,
  'kind': id == 'opening' ? 'story' : 'reply',
  'topic': 'work',
  'body': body,
  'created_at': DateTime.utc(2026, 5, 9, 9, time).toIso8601String(),
  'voted': false,
  'helpful': 0,
  if (id != 'opening') 'parent_id': 'opening',
  if (to != null) 'reply_to': to,
  if (style != null) 'intent': style,
};

class _Discussion {
  final writes = <Json>[];
  bool blocked = false;
  String viewer = 'reader';
  final rows = [
    _entry('opening', 'owner', 1, _opening, style: 'invite'),
    _entry('question', 'peer', 2, 'كلمته بعدها عشان تعرف رأيه؟', style: 'ask'),
    _entry('response', 'owner', 3, _response, to: 'question'),
    _entry('comment', 'peer', 4, _comment),
    _entry('previous', 'owner', 5, _earlier, to: 'comment', style: 'moveHear'),
    _entry('missing', 'owner', 6, 'أصل ناقص.', to: 'gone', style: 'moveHelp'),
    _entry('rootMove', 'reader', 7, _direct, style: 'moveWait'),
    _entry(
      'other',
      'reader',
      8,
      'هعرض عليه نكمّل مع بعض بعد الاجتماع عشان ياخد وقته.',
      to: 'comment',
      style: 'moveHelp',
    ),
    _entry('current', 'owner', 9, _current, to: 'comment', style: 'moveTalk'),
  ];

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final action = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      writes.add(action);
      return http.Response('{"ok":true}', 200);
    }
    final speaker = _person('peer', _peer, 5);
    final data = {
      'signedIn': true,
      'post_intents': true,
      'me': _person(viewer, 'سحاب 191800', 6),
      'members': [_person('owner', _owner, 4), speaker],
      'blocked': [if (blocked) speaker],
      'posts': viewer == 'reader' ? rows.reversed.toList() : const <Json>[],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<_Discussion> _launch(
  WidgetTester t, {
  Size size = const Size(840, 1600),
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
      for (var index = 0; index < 8; index++) {
        if (!context.mounted) return;
        await precacheImage(
          AssetImage(PersonaAvatar.characterAsset(index)),
          context,
        );
      }
    });
  }

  SharedPreferences.setMockInitialValues(nameless91);
  final prefs = await SharedPreferences.getInstance();
  final api = _Discussion();
  final httpClient = MockClient(api.handle);
  addTearDown(httpClient.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(prefs),
        liveHttpProvider.overrideWithValue(httpClient),
      ],
      child: const RepaintBoundary(
        key: ValueKey('review-screen'),
        child: LiveNetwork(),
      ),
    ),
  );
  await t.pumpAndSettle();

  await _press(t, 'live-open-opening');
  await _press(t, 'live-thread-browse');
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
    await Scrollable.ensureVisible(t.element(target), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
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
    testWidgets('Read the action in context without revealing names $variant', (
      t,
    ) async {
      final api = await _launch(t, size: size, scale: scale, dark: dark);
      await _press(t, 'live-style-filter-moves');
      expect(key('live-style-open-previous'), findsNothing);
      expect(key('live-style-open-missing'), findsNothing);
      expect(key('live-style-open-current'), findsOneWidget);
      expect(
        find.descendant(
          of: key('live-style-source-current'),
          matching: find.text(_comment),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: key('live-style-open-current'),
          matching: find.text(_current),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: key('live-style-open-current'),
          matching: find.textContaining('هتكلم معاه'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining(_owner), findsNothing);
      expect(find.textContaining(_peer), findsNothing);
      await saveReview(t, 'live-move-thread-$variant');
      await _press(t, 'live-style-open-current');
      expect(key('live-thread-quote-current'), findsOneWidget);
      expect(key('live-thread-move-current'), findsOneWidget);
      expect(key('live-thread-share-reply'), findsOneWidget);
      expect(find.textContaining(_owner), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Separate choices on a post from those on an exact comment', (
    t,
  ) async {
    final api = await _launch(t);
    await _press(t, 'live-style-filter-moves');
    expect(
      find.descendant(
        of: key('live-style-source-rootMove'),
        matching: find.text(_opening),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: key('live-style-open-rootMove'),
        matching: find.text(_direct),
      ),
      findsOneWidget,
    );
    expect(key('live-style-open-previous'), findsNothing);
    await _press(t, 'live-style-move-scope-opening');
    expect(key('live-style-open-rootMove'), findsOneWidget);
    expect(key('live-style-open-current'), findsNothing);
    expect(key('live-style-open-other'), findsNothing);
    await _press(t, 'live-style-move-reset');
    await _press(t, 'live-style-move-scope-comment');
    expect(key('live-style-open-rootMove'), findsNothing);
    expect(key('live-style-open-current'), findsOneWidget);
    expect(key('live-style-open-other'), findsOneWidget);
    expect(key('live-style-source-other'), findsNothing);
    await _press(t, 'live-style-source-current');
    expect(key('live-thread-quote-comment'), findsOneWidget);
    await _press(t, 'live-thread-browse');
    await _press(t, 'live-style-filter-paired');
    expect(key('live-style-return-question'), findsOneWidget);
    expect(
      find.descendant(
        of: key('live-style-return-question'),
        matching: find.text(_response),
      ),
      findsOneWidget,
    );
    expect(key('live-style-open-current'), findsNothing);
    await _press(t, 'live-style-filter-all');
    await _press(t, 'live-style-open-previous');
    expect(key('live-thread-move-previous'), findsOneWidget);
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final change in ['blocked', 'removed', 'switched']) {
    testWidgets('Never shift a filtered answer to the root on $change', (
      t,
    ) async {
      final api = await _launch(t);
      await _press(t, 'live-style-filter-moves');
      await _press(t, 'live-style-move-scope-comment');
      expect(key('live-style-open-current'), findsOneWidget);
      switch (change) {
        case 'blocked':
          api.blocked = true;
        case 'removed':
          api.rows.removeWhere((e) => e['id'] == 'comment');
        case 'switched':
          api.viewer = 'new-reader';
      }
      await _poll(t);
      expect(key('live-style-open-current'), findsNothing);
      expect(key('live-style-source-current'), findsNothing);
      expect(key('live-style-open-rootMove'), findsNothing);
      expect(find.text(_comment), findsNothing);
      expect(key('live-style-open-other'), findsNothing);
      if (change == 'switched') {
        expect(key('live-thread'), findsNothing);
        expect(key('live-style-close'), findsNothing);
      } else {
        await _press(t, 'live-style-move-reset');
        expect(key('live-style-open-rootMove'), findsOneWidget);
        expect(key('live-style-open-current'), findsNothing);
      }
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
