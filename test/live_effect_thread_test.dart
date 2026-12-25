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
const _opening = 'زميلي وقف وسط العرض، فكمّلت مكانه من غير ما أسأله.';
const _comment = 'أنا بسيب له وقت يجمع أفكاره، وبفضل جنبه.';
const _effect = 'كنت فاكر إني لازم أتدخل فورًا. المرة الجاية هسأله الأول.';
const _another = 'ريّحني إن في حد ممكن يستنى من غير ما يستعجلني.';
const _sibling = 'أنا بحب نتفق قبلها على إشارة بيننا.';
const _onPost = 'افتكرت لما حد وقف جنبي وأنا متوتر وسط العرض.';
const _targetKey = 'live-effect-target-change';
const _replyKey = 'live-effect-reply-change';
const _prefix = 'live-thread-effects';
const _filter = 'live-style-filter-effects';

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
    _entry('comment', 'peer', 2, _comment),
    _entry('sibling', 'peer', 3, _sibling),
    _entry('ordinary', 'owner', 4, 'هحكيلك عن مرة حصل لي كده.', to: 'comment'),
    _entry(
      'change',
      'owner',
      5,
      _effect,
      to: 'comment',
      style: 'effectPerspective',
    ),
  ];

  void onPost() {
    rows.add(_entry('postEffect', 'peer', 7, _onPost, style: 'effectSupport'));
  }

  void another() {
    rows.add(
      _entry(
        'another',
        'third',
        8,
        _another,
        to: 'comment',
        style: 'effectRelief',
      ),
    );
  }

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
      'members': [
        _person('owner', _owner, 4),
        speaker,
        _person('third', 'رمل 284739', 3),
      ],
      'blocked': [if (blocked) speaker],
      'my_impacts': {'reply:sibling': 'laughter'},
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
  _Discussion? board,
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
  final api = board ?? _Discussion();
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

void _masked() {
  expect(find.textContaining(_owner), findsNothing);
  expect(find.textContaining(_peer), findsNothing);
}

void _focused(String id) {
  expect(
    find.descendant(
      of: key('live-thread-entry-$id'),
      matching: key('live-thread-share-reply'),
    ),
    findsOneWidget,
  );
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
    testWidgets(
      'See the two exact public turns and jump to the reply at $variant',
      (t) async {
        final api = await _launch(t, size: size, scale: scale, dark: dark);
        await _press(t, '$_prefix-comment');
        expect(key(_targetKey), findsOneWidget);
        expect(key(_replyKey), findsOneWidget);
        for (final text in [_comment, _effect]) {
          expect(
            find.descendant(
              of: key('live-style-effect-change'),
              matching: find.textContaining(text),
            ),
            findsOneWidget,
          );
        }
        _masked();
        await saveReview(t, 'live-effect-thread-$variant');
        await _press(t, _replyKey);
        _focused('change');
        expect(key('live-thread-quote-change'), findsOneWidget);
        expect(key('live-thread-effect-change'), findsOneWidget);
        expect(key('live-reply-change'), findsOneWidget);
        _masked();
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Scoped post and reply effects stay separate and the general filter returns to either turn',
    (t) async {
      final api = await _launch(t, board: _Discussion()..onPost());
      await _press(t, '$_prefix-opening');
      expect(key('live-effect-reply-postEffect'), findsOneWidget);
      expect(key(_replyKey), findsNothing);
      await _press(t, 'live-effect-reply-postEffect');
      _focused('postEffect');
      expect(key('live-thread-quote-postEffect'), findsOneWidget);
      await _press(t, 'live-thread-browse');
      await _press(t, _filter);
      expect(key('live-effect-reply-postEffect'), findsOneWidget);
      expect(key(_replyKey), findsOneWidget);
      expect(key('live-style-open-ordinary'), findsNothing);
      await _press(t, _targetKey);
      _focused('comment');
      await _press(t, '$_prefix-comment');
      expect(key('live-effect-reply-postEffect'), findsNothing);
      await _press(t, 'live-style-close');
      await _press(t, 'live-thread-browse');
      await _press(t, _filter);
      await _press(t, 'live-style-filter-all');
      expect(key('live-style-open-ordinary'), findsOneWidget);
      await _press(t, 'live-style-open-change');
      _focused('change');
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Private reactions and ordinary replies never become public explanations',
    (t) async {
      final api = _Discussion()..rows.removeLast();
      await _launch(t, board: api);
      expect(key('live-impact-sibling'), findsOneWidget);
      expect(key('$_prefix-sibling'), findsNothing);
      expect(key('$_prefix-comment'), findsNothing);
      await _press(t, 'live-thread-browse');
      expect(key(_filter), findsNothing);
      expect(key('live-style-open-ordinary'), findsOneWidget);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A direct jump across a thousand ordinary replies retains the correct quote',
    (t) async {
      final api = _Discussion();
      final answer = api.rows.removeLast();
      for (var i = 0; i < 1000; i++) {
        api.rows.add(
          _entry('filler$i', 'owner', 10 + i, 'ده موقف تاني متعلق بالشغل.'),
        );
      }
      answer['created_at'] = DateTime.utc(2026, 5, 10, 12).toIso8601String();
      api.rows.add(answer);
      await _launch(t, board: api);
      await _press(t, 'live-thread-browse');
      await _press(t, _filter);
      await _press(t, _replyKey);
      _focused('change');
      await _press(t, 'live-thread-quote-change');
      _focused('comment');
      _masked();
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A new explanation joins only its own list and can be withdrawn independently',
    (t) async {
      final api = await _launch(t);
      await _press(t, '$_prefix-comment');
      expect(key(_replyKey), findsOneWidget);
      expect(key('live-effect-reply-another'), findsNothing);
      api.another();
      await _poll(t);
      expect(key('live-effect-reply-another'), findsOneWidget);
      expect(key(_replyKey), findsOneWidget);
      expect(
        t.getTopLeft(key('live-effect-reply-another')).dy,
        lessThan(t.getTopLeft(key(_replyKey)).dy),
      );
      api.rows.removeLast();
      await _poll(t);
      expect(key('live-effect-reply-another'), findsNothing);
      expect(key(_replyKey), findsOneWidget);
      expect(find.text(_another), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('The thread branch is preserved when opening an explanation', (
    t,
  ) async {
    final api = await _launch(t);
    await _press(t, 'live-thread-dialogue-comment');
    expect(key('live-thread-all'), findsOneWidget);
    await _press(t, '$_prefix-comment');
    await _press(t, _replyKey);
    _focused('change');
    expect(key('live-thread-all'), findsOneWidget);
    await _press(t, 'live-thread-back');
    expect(key('live-thread-all'), findsNothing);
    _focused('comment');
    _masked();
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Removing an ancestor detaches the explanation even if its immediate target survives',
    (t) async {
      final api = _Discussion();
      api.rows.add(_entry('earlier', 'owner', 1, 'كان عنده وقت يكمّل؟'));
      api.rows.firstWhere((e) => e['id'] == 'earlier')['created_at'] =
          DateTime.utc(2026, 5, 9, 9, 1, 30).toIso8601String();
      api.rows.firstWhere((e) => e['id'] == 'comment')['reply_to'] = 'earlier';
      await _launch(t, board: api);
      await _press(t, '$_prefix-comment');
      expect(key(_replyKey), findsOneWidget);
      api.rows.removeWhere((row) => row['id'] == 'earlier');
      await _poll(t);
      expect(key(_replyKey), findsNothing);
      await _press(t, 'live-style-close');
      expect(key('live-thread-entry-comment'), findsOneWidget);
      expect(key('$_prefix-comment'), findsNothing);
      expect(key('live-thread-effect-change'), findsNothing);
      expect(key('live-thread-quote-change'), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('A self-attributed explanation cannot generate a public effect', (
    t,
  ) async {
    final api = _Discussion();
    api.rows.last['author_id'] = 'peer';
    await _launch(t, board: api);
    expect(key('$_prefix-comment'), findsNothing);
    await _press(t, 'live-thread-browse');
    expect(key(_filter), findsNothing);
    await _press(t, 'live-style-open-change');
    _focused('change');
    expect(key('live-thread-effect-change'), findsNothing);
    expect(key('live-thread-quote-change'), findsNothing);
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final change in ['block', 'withdrawal', 'lost reply', 'switch']) {
    testWidgets('Do not replace a scoped personal effect after $change', (
      t,
    ) async {
      final api = await _launch(t, board: _Discussion()..onPost());
      await _press(t, '$_prefix-comment');
      expect(key(_replyKey), findsOneWidget);
      switch (change) {
        case 'block':
          api.blocked = true;
        case 'withdrawal':
          api.rows.removeWhere((row) => row['id'] == 'comment');
        case 'lost reply':
          api.rows.removeWhere((row) => row['id'] == 'change');
        case 'switch':
          api.viewer = 'someone-else';
      }
      await _poll(t);
      for (final id in [
        _targetKey,
        _replyKey,
        'live-effect-reply-postEffect',
      ]) {
        expect(key(id), findsNothing);
      }
      if (change == 'switch') {
        expect(key('live-thread'), findsNothing);
      } else {
        await _press(t, 'live-style-close');
        expect(key('$_prefix-comment'), findsNothing);
        expect(key('live-thread-effect-change'), findsNothing);
        expect(key('live-thread-quote-change'), findsNothing);
      }
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
