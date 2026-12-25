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
const _asked = 'تقصد إنك بتستنى لحد ما يطلب مساعدتك؟';
const _answered = 'بستنى شوية، وبعدها بسأله لو حابب نكمّل سوا.';
const _sibling = 'أنا بحب نتفق قبلها على إشارة بيننا.';
const _onPost = 'اللي فهمته إنك كنت خايف الوقت يخلص عليكم، صح؟';
const _confirmed = 'بالضبط، اتوترت لما شفت الوقت ونسيت أسأله.';
const _targetKey = 'live-understanding-target-check';
const _askKey = 'live-understanding-check-check';
const _answerKey = 'live-understanding-answer-check';
const _prefix = 'live-thread-understanding';
const _filter = 'live-style-filter-understanding';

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
    _entry('check', 'owner', 4, _asked, to: 'comment', style: 'echoCheck'),
    _entry('ordinary', 'peer', 5, 'هحكيلك عن مرة حصل لي كده.', to: 'check'),
    _entry('answer', 'peer', 6, _answered, to: 'check', style: 'echoClarify'),
  ];

  void onPost() {
    rows.addAll([
      _entry('postCheck', 'peer', 7, _onPost, style: 'echoCheck'),
      _entry(
        'postAnswer',
        'owner',
        8,
        _confirmed,
        to: 'postCheck',
        style: 'echoConfirm',
      ),
    ]);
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
      'Read the exact explanation and return to its source at $variant',
      (t) async {
        final api = await _launch(t, size: size, scale: scale, dark: dark);
        await _press(t, '$_prefix-comment');
        expect(key(_targetKey), findsOneWidget);
        expect(key(_askKey), findsOneWidget);
        expect(key(_answerKey), findsOneWidget);
        for (final text in [_comment, _asked, _answered]) {
          expect(
            find.descendant(
              of: key('live-style-understanding-check'),
              matching: find.textContaining(text),
            ),
            findsOneWidget,
          );
        }
        expect(
          find.descendant(
            of: key('live-style-understanding-check'),
            matching: find.text(_sibling),
          ),
          findsNothing,
        );
        _masked();
        await saveReview(t, 'live-understanding-thread-$variant');
        await _press(t, _answerKey);
        _focused('answer');
        expect(key('live-thread-quote-answer'), findsOneWidget);
        await _press(t, '$_prefix-answer');
        await _press(t, _targetKey);
        _focused('comment');
        await _press(t, '$_prefix-comment');
        await _press(t, _askKey);
        _focused('check');
        expect(key('live-thread-quote-check'), findsOneWidget);
        _masked();
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('A root and an exact reply keep separate scoped views', (
    t,
  ) async {
    final api = await _launch(t, board: _Discussion()..onPost());
    await _press(t, '$_prefix-opening');
    expect(key('live-understanding-answer-postCheck'), findsOneWidget);
    expect(key(_answerKey), findsNothing);
    await _press(t, 'live-understanding-answer-postCheck');
    _focused('postAnswer');
    await _press(t, 'live-thread-browse');
    await _press(t, _filter);
    expect(key('live-understanding-answer-postCheck'), findsOneWidget);
    expect(key(_answerKey), findsOneWidget);
    expect(key('live-style-open-ordinary'), findsNothing);
    await _press(t, _targetKey);
    _focused('comment');
    await _press(t, '$_prefix-comment');
    expect(key('live-understanding-answer-postCheck'), findsNothing);
    await _press(t, 'live-style-close');
    await _press(t, 'live-thread-browse');
    await _press(t, _filter);
    await _press(t, 'live-style-filter-all');
    expect(key('live-style-open-ordinary'), findsOneWidget);
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('A direct jump stays exact past a long run of ordinary replies', (
    t,
  ) async {
    final api = _Discussion();
    final answer = api.rows.removeLast();
    for (var i = 0; i < 90; i++) {
      api.rows.add(
        _entry('filler$i', 'owner', 10 + i, 'ده موقف تاني متعلق بالشغل.'),
      );
    }
    answer['created_at'] = DateTime.utc(2026, 5, 9, 12).toIso8601String();
    api.rows.add(answer);
    await _launch(t, board: api);
    await _press(t, 'live-thread-browse');
    await _press(t, _filter);
    await _press(t, _answerKey);
    _focused('answer');
    await _press(t, '$_prefix-answer');
    await _press(t, _askKey);
    _focused('check');
    _masked();
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'A live clarification updates the same card; ordinary replies never fill its place',
    (t) async {
      final api = _Discussion();
      final answer = api.rows.removeLast();
      await _launch(t, board: api);
      await _press(t, '$_prefix-comment');
      expect(key(_askKey), findsOneWidget);
      expect(key(_answerKey), findsNothing);
      api.rows.add(answer);
      await _poll(t);
      expect(key(_answerKey), findsOneWidget);
      api.rows.removeLast();
      await _poll(t);
      expect(key(_answerKey), findsNothing);
      expect(key(_askKey), findsOneWidget);
      expect(find.text(_answered), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('A scoped exchange in a branch returns to the same branch', (
    t,
  ) async {
    final api = await _launch(t);
    await _press(t, 'live-thread-dialogue-comment');
    expect(key('live-thread-all'), findsOneWidget);
    await _press(t, '$_prefix-check');
    await _press(t, _answerKey);
    _focused('answer');
    expect(key('live-thread-all'), findsOneWidget);
    await _press(t, 'live-thread-back');
    expect(key('live-thread-all'), findsNothing);
    _focused('comment');
    _masked();
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Only the explicit alias toggle reveals names in the card', (
    t,
  ) async {
    final api = await _launch(t);
    await _press(t, 'live-thread-mask');
    await _press(t, '$_prefix-comment');
    for (final (id, alias) in [
      (_targetKey, _peer),
      (_askKey, _owner),
      (_answerKey, _peer),
    ]) {
      expect(
        find.descendant(of: key(id), matching: find.textContaining(alias)),
        findsOneWidget,
      );
    }
    await _press(t, 'live-style-close');
    await _press(t, 'live-thread-mask');
    await _press(t, '$_prefix-comment');
    _masked();
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('An unrelated confirmation is not attributed to the speaker', (
    t,
  ) async {
    final api = _Discussion();
    api.rows.last['author_id'] = 'reader';
    await _launch(t, board: api);
    await _press(t, '$_prefix-comment');
    expect(key(_askKey), findsOneWidget);
    expect(key(_answerKey), findsNothing);
    expect(
      find.descendant(
        of: key('live-style-understanding-check'),
        matching: find.text(_answered),
      ),
      findsNothing,
    );
    await _press(t, 'live-style-close');
    await _press(t, 'live-thread-browse');
    await _press(t, 'live-style-open-answer');
    _focused('answer');
    expect(key('$_prefix-answer'), findsNothing);
    expect(key('live-thread-quote-answer'), findsNothing);
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final change in ['block', 'withdrawal', 'lost check', 'switch']) {
    testWidgets('Do not substitute a sibling exchange after $change', (
      t,
    ) async {
      final api = await _launch(t, board: _Discussion()..onPost());
      await _press(t, '$_prefix-comment');
      expect(key(_askKey), findsOneWidget);
      switch (change) {
        case 'block':
          api.blocked = true;
        case 'withdrawal':
          api.rows.removeWhere((row) => row['id'] == 'comment');
        case 'lost check':
          api.rows.removeWhere((row) => row['id'] == 'check');
        case 'switch':
          api.viewer = 'someone-else';
      }
      await _poll(t);
      for (final id in [
        _targetKey,
        _askKey,
        _answerKey,
        'live-understanding-answer-postCheck',
      ]) {
        expect(key(id), findsNothing);
      }
      if (change == 'switch') {
        expect(key('live-thread'), findsNothing);
      } else {
        await _press(t, 'live-style-close');
        expect(key('$_prefix-comment'), findsNothing);
        expect(key('$_prefix-check'), findsNothing);
        expect(key('$_prefix-answer'), findsNothing);
        expect(key('live-thread-quote-answer'), findsNothing);
      }
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
