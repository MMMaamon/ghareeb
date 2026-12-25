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
const _question = 'سألته لو محتاج مساعدة قبل ما تتكلّم مكانه؟';
const _response = 'لأ، وده ضايقه. اعتذرت له واتفقنا يديني إشارة لو احتاجني.';
const _comment = 'أنا بستنى لحد ما زميلي يطلب مني أدخل.';
const _disagree = 'مش كل الناس بتعرف تطلب المساعدة وقتها.';
const _pending = 'طيب إزاي بتتطمن عليه وهو بيتكلم؟';
const _clarification = 'باتفق معاه على إشارة قبل ما نبدأ.';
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
    _entry('opening', 'owner', 1, _opening),
    _entry('question', 'peer', 2, _question, style: 'ask'),
    _entry('other', 'reader', 3, 'أنا بسأله لو يحب نكمّل سوا.', to: 'question'),
    _entry('sibling', 'owner', 4, 'كملت في الاجتماع اللي بعده.', to: 'other'),
    _entry('response', 'owner', 5, _response, to: 'question'),
    _entry(
      'later',
      'owner',
      6,
      'بعدها سألته لو حابب يجرّب تاني.',
      to: 'question',
    ),
    _entry('comment', 'reader', 7, _comment),
    _entry('objection', 'peer', 8, _disagree, to: 'comment', style: 'disagree'),
    _entry('parallel', 'owner', 9, 'كلامك مهم.', to: 'objection'),
    _entry('pending', 'owner', 10, _pending, to: 'comment', style: 'ask'),
    _entry('missing', 'peer', 11, 'كلام اتسحب أصله.', to: 'gone', style: 'ask'),
    _entry(
      'orphan',
      'owner',
      12,
      'ردّ على فرع ناقص.',
      to: 'missing',
      style: 'disagree',
    ),
  ];
  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final action = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      writes.add(action);
      expect(action['op'], 'publish');
      rows.add(
        _entry(
          action['id'] as String,
          viewer,
          15,
          action['body'] as String,
          to: action['replyTo'] as String?,
        ),
      );
      return http.Response('{"ok":true}', 200);
    }
    final speaker = _person('peer', _peer, 5);
    final data = {
      'signedIn': true,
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
    testWidgets('Navigate a conversation without revealing aliases $variant', (
      t,
    ) async {
      final api = await _launch(t, size: size, scale: scale, dark: dark);
      await _press(t, 'live-style-filter-paired');
      expect(key('live-style-open-objection'), findsNothing);
      expect(key('live-style-open-orphan'), findsNothing);
      expect(find.textContaining(_owner), findsNothing);
      expect(find.textContaining(_peer), findsNothing);
      expect(
        find.descendant(
          of: key('live-style-return-question'),
          matching: find.text(_response),
        ),
        findsOneWidget,
      );
      await saveReview(t, 'live-dialogue-thread-$variant');
      await _press(t, 'live-style-return-question');
      expect(key('live-thread-share-reply'), findsOneWidget);
      expect(key('live-thread-quote-response'), findsOneWidget);
      expect(
        t.getTopLeft(key('live-thread-entry-response')).dy,
        lessThan(t.getBottomLeft(key('live-thread-browse')).dy + 30),
      );
      expect(find.textContaining(_owner), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'Choose only prompts addressed to me and reply to that exact turn',
    (t) async {
      final api = await _launch(t);
      await _press(t, 'live-style-filter-pending');
      expect(key('live-style-open-question'), findsNothing);
      expect(key('live-style-open-objection'), findsOneWidget);
      expect(key('live-style-open-pending'), findsOneWidget);
      expect(key('live-style-open-other'), findsNothing);
      expect(
        find.descendant(
          of: key('live-style-source-pending'),
          matching: find.text(_comment),
        ),
        findsOneWidget,
      );
      await _press(t, 'live-style-reply-pending');
      expect(key('live-composer'), findsOneWidget);
      expect(
        find.descendant(
          of: key('live-composer'),
          matching: find.text(_pending),
        ),
        findsOneWidget,
      );
      await t.enterText(key('live-body'), _clarification);
      await t.pumpAndSettle();
      await _press(t, 'live-review');
      expect(api.writes, isEmpty);
      await _press(t, 'live-publish');
      expect(api.writes.single['parent'], 'opening');
      expect(api.writes.single['replyTo'], 'pending');
      expect(api.writes.single['body'], _clarification);
      await _press(t, 'live-thread-browse');
      await _press(t, 'live-style-filter-pending');
      expect(key('live-style-open-pending'), findsNothing);
      await _press(t, 'live-style-reply-objection');
      expect(key('live-composer'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('A peer response alone never substitutes for the direct return', (
    t,
  ) async {
    final api = await _launch(t);
    await _press(t, 'live-style-filter-ask');
    expect(key('live-style-open-missing'), findsNothing);
    expect(key('live-style-open-orphan'), findsNothing);
    expect(key('live-style-return-question'), findsOneWidget);
    api.rows.removeWhere((e) => e['id'] == 'response' || e['id'] == 'later');
    await _poll(t);
    expect(key('live-style-return-question'), findsNothing);
    expect(key('live-style-filter-paired'), findsNothing);
    expect(key('live-style-reply-question'), findsNothing);
    await _press(t, 'live-style-filter-pending');
    await _press(t, 'live-style-source-objection');
    expect(key('live-thread-quote-comment'), findsOneWidget);
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final change in ['blocked', 'removed', 'switched']) {
    testWidgets(
      'Refresh while browsing conceals missing ancestors on $change',
      (t) async {
        final api = await _launch(t);
        await _press(t, 'live-style-filter-paired');
        expect(key('live-style-return-question'), findsOneWidget);
        switch (change) {
          case 'blocked':
            api.blocked = true;
          case 'removed':
            api.rows.removeWhere((e) => e['id'] == 'question');
          case 'switched':
            api.viewer = 'new-reader';
        }
        await _poll(t);
        expect(key('live-style-return-question'), findsNothing);
        expect(key('live-style-source-question'), findsNothing);
        expect(key('live-style-open-question'), findsNothing);
        expect(find.text(_question), findsNothing);
        if (change == 'switched') {
          expect(key('live-thread'), findsNothing);
          expect(key('live-style-close'), findsNothing);
        }
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
