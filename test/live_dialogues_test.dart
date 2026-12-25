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

const _writer = 'ورق 947826';
const _sourceWriter = 'موج 781245';
const _otherWriter = 'وتر 423561';

const _root = 'كلّمت زميلي على انفراد بعد ما اتأخر في تسليم الشغل.';
const _ask = 'إزاي عرفت إنّه حابب يتكلّم في الموضوع؟';
const _return = 'سألته إذا كان الوقت مناسب، واتفقنا نتكلّم بعد الاجتماع.';
const _challenge = 'بس الناس اللي استنّت التسليم محتاجة تعرف برضه.';
const _rethink = 'فعلاً. اتفقنا هو اللي يبلغ الفريق بالميعاد الجديد.';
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
  String text, {
  String? parent,
  String? reply,
  String? intent,
  String topic = 'relations',
}) => {
  'id': id,
  'author_id': author,
  'body': text,
  'topic': topic,
  'kind': parent == null ? 'story' : 'reply',
  'created_at': _at(minute),
  'voted': false,
  'helpful': 0,
  if (parent != null) 'parent_id': parent,
  if (reply != null) 'reply_to': reply,
  if (intent != null) 'intent': intent,
};

class _Board {
  final rows = [
    _row('p', 'host', 1, _root),
    _row('q', 'peer', 2, _ask, parent: 'p', intent: 'ask'),
    _row(
      'outside',
      'author',
      3,
      'في رأيي كان الوقت مناسب.',
      parent: 'p',
      reply: 'q',
    ),
    _row('sibling', 'host', 4, 'كان عندي مكالمة قبليها.', parent: 'p'),
    _row('r', 'host', 5, _return, parent: 'p', reply: 'q'),
    _row(
      'later',
      'host',
      6,
      'ودلوقتي بنراجع التقدم كل يوم.',
      parent: 'p',
      reply: 'q',
    ),
    _row('c', 'me', 7, _challenge, parent: 'p', reply: 'r', intent: 'disagree'),
    _row('z', 'host', 8, _rethink, parent: 'p', reply: 'c', intent: 'rethink'),
  ];
  final blocked = <String>{};
  final activity = <Json>[];
  final writes = <Json>[];
  Json row(String id) => rows.singleWhere((item) => item['id'] == id);
  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final body = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      writes.add(body);

      return http.Response('{"ok":true}', 200);
    }
    final members = [
      _person('host', _otherWriter, 4),
      _person('peer', _sourceWriter, 3),
      _person('author', _writer, 1),
    ];
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'signedIn': true,
          'me': _person('me', 'سحاب 672854', 7),
          'members': members,
          'blocked': members.where((m) => blocked.contains(m['id'])).toList(),
          'post_intents': true,
          'activity': activity,
          // A reference normally arrives before the earlier entry it points to.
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
  await _press(t, 'live-feed-dialogues');
  return api;
}

Finder _card(String id) => key('live-dialogue-card-$id');
void _expectAnonymous() {
  for (final alias in [_writer, _sourceWriter, _otherWriter]) {
    expect(find.textContaining(alias), findsNothing);
  }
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
      'A complete two-speaker exchange with an exact jump at $variant',
      (t) async {
        final api = await _open(t, size, scale: scale, dark: dark);
        expect(_card('z'), findsOneWidget);
        _expectAnonymous();
        expect(
          find.descendant(of: _card('z'), matching: find.text(_challenge)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: _card('z'), matching: find.text(_rethink)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _card('z'),
            matching: find.textContaining('أنت · مختلف معاك'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _card('z'),
            matching: find.textContaining('راجعت رأيي'),
          ),
          findsOneWidget,
        );
        await saveReview(t, 'live-dialogues-$variant');
        await _press(t, 'live-dialogue-context-z');
        expect(key('live-thread-body-z'), findsOneWidget);
        _expectAnonymous();
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets(
    'Filter by intent or my own participation, and search actual excerpts',
    (t) async {
      await _open(t, const Size(1080, 2000));
      await _press(t, 'live-dialogues-mine');
      expect(_card('z'), findsOneWidget);
      expect(_card('r'), findsNothing);
      await _press(t, 'live-dialogues-ask');
      expect(_card('z'), findsNothing);
      expect(_card('r'), findsOneWidget);
      await _press(t, 'live-dialogues-disagree');
      expect(_card('z'), findsOneWidget);
      expect(_card('r'), findsNothing);
      await _press(t, 'live-dialogues-all');
      await _press(t, 'live-search-button');
      for (final term in ['اتأخر', 'الموضوع', 'مناسب', 'مكالمة', 'التقدم']) {
        await t.enterText(key('live-search'), term);
        await t.pumpAndSettle();
        expect(
          _card('r'),
          ['مكالمة', 'التقدم'].contains(term) ? findsNothing : findsOneWidget,
        );
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'Neither third parties nor siblings complete a dialogue; lost ancestors hide both cards',
    (t) async {
      final api = await _open(t, const Size(1050, 2000));
      expect(_card('r'), findsOneWidget);
      expect(_card('z'), findsOneWidget);
      for (final id in ['outside', 'sibling', 'later']) {
        expect(_card(id), findsNothing);
      }
      api.blocked.add('peer');
      await _press(t, 'live-refresh');
      expect(_card('r'), findsNothing);
      expect(_card('z'), findsNothing);
      expect(find.text(_ask), findsNothing);
      api.blocked.clear();
      api.rows.removeWhere((e) => e['id'] == 'r');
      await _press(t, 'live-refresh');
      expect(_card('later'), findsOneWidget);
      expect(_card('z'), findsNothing);
      api.row('later')['reply_target_unavailable'] = true;
      await _press(t, 'live-refresh');
      expect(_card('later'), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'Invalid self pair, cross-topic or reversed chronology are never previewed',
    (t) async {
      final api = await _open(t, const Size(1050, 2000));
      api.row('r')['topic'] = 'money';
      api.row('later')['created_at'] = _at(1);
      await _press(t, 'live-refresh');
      expect(_card('later'), findsNothing);
      expect(_card('r'), findsNothing);
      expect(_card('z'), findsNothing);
      api.row('q')['author_id'] = 'host';
      api.row('later')['created_at'] = _at(6);
      await _press(t, 'live-refresh');
      expect(_card('later'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  test(
    'A private thank-you requires the same actor, entry and current reaction',
    () {
      final b = _Board();
      LiveState snapshot(String actor, String? effect) => LiveState.fromJson({
        'signedIn': true,
        'me': _person('me', 'سحاب 672854', 7),
        'members': [
          _person('host', _otherWriter, 4),
          _person('peer', _sourceWriter, 3),
        ],
        'posts': b.rows,
        'my_impacts': {if (effect != null) 'reply:r': effect},
        'activity': [
          {
            'id': 'ack',
            'actor': actor,
            'post': 'r',
            'effect': 'support',
            'kind': 'thanks',
            'created_at': _at(12),
          },
        ],
      });
      expect(snapshot('host', 'support').activity, hasLength(1));
      expect(snapshot('peer', 'support').activity, isEmpty);
      expect(snapshot('host', 'relief').activity, isEmpty);
      expect(snapshot('host', null).activity, isEmpty);
    },
  );
}
