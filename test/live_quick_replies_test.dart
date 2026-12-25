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

const _host = 'وتر 423561';
const _peer = 'ورق 947826';
const _reader = 'موج 781245';
const _other = 'شراع 357982';
const _story = 'زميل جديد بدأ يحكي فكرته، وكل شوية حد يقاطعه. اترددت أتدخل.';
const _sample = 'قلت لهم نسمع باقي الفكرة، وسكتّ عشان يكمل بنفسه.';
const _answered = 'حلو إنك سيبت له المساحة. هو كمّل كلامه؟';
const _recent = 'حصل معايا، ولما رجّعوا لي الكلمة حسّيت إنهم مقدّريني.';
const _wrong = 'ده ردّ على تعليق تاني خالص.';
const _missing = 'المشاركة اللي بردّ عليها اتشالت.';
const _deeper = 'ده ردّ أعمق في فرع النقاش.';

String _at(int minute) =>
    DateTime.utc(2026, 12, 18, 10, minute).toIso8601String();

Json _person(String id, String name, int avatar) => {
  'id': id,
  'name': name,
  'avatar': avatar,
  'created_at': _at(0),
  'points': 0,
};

Json _row(
  String id,
  String author,
  int minute,
  String body, {
  String? to,
  bool redacted = false,
}) => {
  'id': id,
  'author_id': author,
  'topic': 'work',
  'kind': id == 'meeting' ? 'story' : 'reply',
  'created_at': _at(minute),
  'body': body,
  'voted': false,
  'helpful': 0,
  if (id != 'meeting') 'parent_id': 'meeting',
  if (to != null) 'reply_to': to,
  if (redacted) 'reply_target_unavailable': true,
};

class _Board {
  final rows = [
    _row('meeting', 'host', 1, _story),
    _row('first', 'reader', 2, 'ممكن تقترحوا دور لكل شخص.'),
    _row('second', 'other', 3, 'أنا كنت بسأله بعدها لو اتضايق.'),
    _row('third', 'reader', 4, 'ممكن تساعده من غير ما تتكلم مكانه.'),
    _row('fourth', 'other', 5, 'بسأله لو يحب يكمّل.'),
    _row('sample', 'peer', 6, _sample),
    _row('question', 'host', 7, _answered, to: 'sample'),
    _row('recent', 'reader', 8, _recent, to: 'sample'),
    _row('side', 'other', 9, _wrong, to: 'first'),
    _row('deep', 'other', 10, _deeper, to: 'recent'),
    _row('removed', 'host', 11, _missing, redacted: true),
  ];
  final blocked = <String>{};
  final writes = <Json>[];

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      writes.add(jsonDecode(utf8.decode(request.bodyBytes)) as Json);
      return http.Response('{"ok":true}', 200);
    }
    final members = [
      _person('peer', _peer, 2),
      _person('reader', _reader, 4),
      _person('host', _host, 1),
      _person('other', _other, 5),
    ];
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'signedIn': true,
          'me': _person('me', 'سحاب 672854', 7),
          'members': members,
          'blocked': members.where((m) => blocked.contains(m['id'])).toList(),
          'post_intents': true,
          'posts': rows.reversed.toList(),
        }),
      ),
      200,
    );
  }
}

Future<void> _press(WidgetTester t, String id) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final list = find.descendant(
      of: find.byType(RefreshIndicator),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: list.first,
      maxScrolls: 12,
    );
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

Future<_Board> _open(
  WidgetTester t,
  Size size, {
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
  final api = _Board();
  final client = MockClient(api.handle);
  addTearDown(client.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        liveHttpProvider.overrideWithValue(client),
        localStoreProvider.overrideWithValue(prefs),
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

Finder _turn(String id) => key('live-quick-turn-$id');

void _noMisattribution() {
  for (final words in [
    _wrong,
    _deeper,
    _missing,
    _host,
    _peer,
    _reader,
    _other,
  ]) {
    expect(find.textContaining(words), findsNothing, reason: words);
  }
  for (final id in ['side', 'deep', 'removed']) {
    expect(_turn(id), findsNothing);
  }
}

Future<void> _expand(WidgetTester t) async {
  expect(_turn('recent'), findsNothing);
  await _press(t, 'live-quick-meeting');
  expect(key('live-thread'), findsNothing);
  expect(_turn('sample'), findsNothing);
  expect(find.textContaining(_sample), findsOneWidget);
  final first = ['recent', 'question', 'fourth'];
  for (final (i, id) in first.indexed) {
    expect(_turn(id), findsOneWidget);
    if (i > 0) {
      expect(
        t.getTopLeft(_turn(first[i - 1])).dy,
        lessThan(t.getTopLeft(_turn(id)).dy),
      );
    }
    for (final action in ['reply', 'impact']) {
      expect(
        find.descendant(of: _turn(id), matching: key('live-$action-$id')),
        findsOneWidget,
      );
    }
  }
  expect(
    find.descendant(of: _turn('question'), matching: find.text('صاحب النقاش')),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: _turn('recent'),
      matching: find.textContaining('مشارك'),
    ),
    findsOneWidget,
  );
  expect(_turn('third'), findsNothing);
  expect(key('live-quick-more-meeting'), findsOneWidget);
  _noMisattribution();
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
      'The feed expands three turns in context without revealing names at $variant',
      (t) async {
        final api = await _open(t, size, scale: scale, dark: dark);
        await _expand(t);
        await Scrollable.ensureVisible(
          t.element(_turn('recent')),
          alignment: .34,
        );
        await t.pumpAndSettle();
        await saveReview(t, 'live-quick-replies-$variant');
        await _press(t, 'live-quick-more-meeting');
        for (final id in [
          'first',
          'second',
          'third',
          'fourth',
          'recent',
          'question',
        ]) {
          expect(_turn(id), findsOneWidget);
        }
        expect(key('live-quick-more-meeting'), findsNothing);
        _noMisattribution();
        await _press(t, 'live-quick-meeting');
        expect(_turn('recent'), findsNothing);
        expect(_turn('first'), findsNothing);
        expect(find.textContaining(_sample), findsOneWidget);
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Reply from the third speaker targets that exact turn and leaves the feed open',
    (t) async {
      final api = await _open(t, const Size(390, 844));
      await _expand(t);
      await _press(t, 'live-reply-recent');
      final editor = key('live-composer');
      expect(
        find.descendant(of: editor, matching: find.textContaining(_recent)),
        findsOneWidget,
      );
      for (final words in [_story, _sample, _answered, _deeper]) {
        expect(
          find.descendant(of: editor, matching: find.textContaining(words)),
          findsNothing,
        );
      }
      const text = 'إيه أكتر حاجة خلتك تحس إن صوتك مسموع؟';
      await t.ensureVisible(key('live-body'));
      await t.pumpAndSettle();
      await t.enterText(key('live-body'), text);
      await t.pumpAndSettle();
      await _press(t, 'live-review');
      expect(api.writes, isEmpty);
      await _press(t, 'live-publish');
      final sent = api.writes.single;
      expect(sent['op'], 'publish');
      expect(sent['kind'], 'reply');
      expect(sent['parent'], 'meeting');
      expect(sent['replyTo'], 'recent');
      expect(sent['body'], text);
      expect(key('live-thread'), findsNothing);
      expect(key('live-card-meeting'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Reacting from the expanded card sends only the selected reply as target',
    (t) async {
      final api = await _open(t, const Size(390, 844));
      await _expand(t);
      await _press(t, 'live-impact-question');
      await _press(t, 'live-effect-perspective');
      expect(api.writes.single, {
        'op': 'impact',
        'post': 'question',
        'kind': 'perspective',
        'viewer': 'me',
      });
      expect(key('live-thread'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'Opening an extra direct reply focuses the selected turn in the full discussion',
    (t) async {
      final api = await _open(t, const Size(390, 844));
      await _expand(t);
      await _press(t, 'live-quick-read-fourth');
      expect(
        find.descendant(
          of: key('live-thread-entry-fourth'),
          matching: key('live-thread-share-reply'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining(_other), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  for (final change in [
    'block the source',
    'withdraw the source',
    'withdraw one response',
    'block a responder',
  ]) {
    testWidgets('Refresh safely updates open inline replies when we $change', (
      t,
    ) async {
      final api = await _open(t, const Size(390, 844));
      await _expand(t);
      switch (change) {
        case 'block the source':
          api.blocked.add('peer');
        case 'withdraw the source':
          api.rows.removeWhere((r) => r['id'] == 'sample');
        case 'withdraw one response':
          api.rows.removeWhere((r) => r['id'] == 'recent');
        case 'block a responder':
          api.blocked.add('reader');
      }
      await _press(t, 'live-refresh');
      expect(find.textContaining(_recent), findsNothing);
      expect(_turn('recent'), findsNothing);
      expect(key('live-reply-recent'), findsNothing);
      if (change.endsWith('the source')) {
        expect(find.textContaining(_sample), findsNothing);
        expect(find.textContaining(_answered), findsNothing);
        expect(_turn('question'), findsNothing);
      } else {
        expect(find.textContaining(_sample), findsOneWidget);
      }
      _noMisattribution();
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
