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

const _writer = 'ورق 947826';
const _sourceWriter = 'موج 781245';
const _otherWriter = 'وتر 423561';

const _guest = 'نهر 106045';

const _root = 'زميلي نسي جزء من عرضه والكل بصّ لي. لو مكاني، تبدأ بإيه؟';
const _initial = 'هكمّل الجملة مكانه عشان ما يتوترش.';
const _help = 'هعرض أفتح له الملاحظات، وأسيبه هو يقرّر.';
const _hear = 'هسأله بهدوء لو محتاجني، يمكن يفضّل يكمّل بنفسه.';
const _different = 'هسمع منه لحد ما أفهم وقف ليه قبل ما أتدخّل.';
const _aside = 'المشروع كان عن الطاقة الشمسية.';
const _target = 'لو الموقف اتكرر مع حد جديد في الفريق هتعمل إيه؟';
const _answer = 'هستنى لحد الاستراحة وأطمن عليه لوحدنا.';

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
    _row('p', 'host', 1, _root, intent: 'invite'),
    _row('first', 'peer', 2, _initial, parent: 'p', intent: 'moveTalk'),
    _row('help', 'author', 3, _help, parent: 'p', intent: 'moveHelp'),
    _row('aside', 'host', 4, _aside, parent: 'p'),
    _row('guest', 'guest', 5, _different, parent: 'p', intent: 'moveHear'),
    _row('now', 'peer', 6, _hear, parent: 'p', intent: 'moveHear'),
  ];
  final blocked = <String>{};
  final writes = <Json>[];
  final events = <Json>[];
  final impacts = <String, String>{};
  final saved = <String>{};
  Json row(String id) => rows.singleWhere((item) => item['id'] == id);
  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final body = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      writes.add(body);
      if (body['op'] == 'impact') {
        impacts['reply:${body['post']}'] = body['kind'] as String;
      }
      if (body['op'] == 'save' && body['enabled'] == true) {
        saved.add(body['post'] as String);
      }

      return http.Response('{"ok":true}', 200);
    }
    final members = [
      _person('host', _otherWriter, 4),
      _person('peer', _sourceWriter, 3),
      _person('author', _writer, 1),
      _person('guest', _guest, 5),
    ];
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'signedIn': true,
          'me': _person('me', 'سحاب 672854', 7),
          'members': members,
          'blocked': members.where((m) => blocked.contains(m['id'])).toList(),
          'post_intents': true,
          'my_impacts': impacts,
          'activity': events,
          'saved': saved.toList(),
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
  bool viaMenu = false,
  _Board? scenario,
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
  final api = scenario ?? _Board();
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
  if (viaMenu) {
    await _press(t, 'live-feed-options');
    await _press(t, 'live-select-moves');
  } else {
    await _press(t, 'live-feed-moves');
  }
  return api;
}

Finder _card(String id) => key('live-move-card-$id');
Finder _choice(String id) => key('live-move-answer-$id');
Finder _inside(Finder container, String text) =>
    find.descendant(of: container, matching: find.text(text));

void _expectJump(String id) {
  expect(
    find.descendant(
      of: key('live-thread-entry-$id'),
      matching: key('live-thread-share-reply'),
    ),
    findsOneWidget,
  );
}

Future<void> _poll(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 13));
  await tester.pumpAndSettle();
}

void _addBranch(_Board api) {
  api.rows.addAll([
    _row('q', 'peer', 7, _target, parent: 'p', reply: 'aside', intent: 'ask'),
    _row('wait', 'me', 8, _answer, parent: 'p', reply: 'q', intent: 'moveWait'),
  ]);
}

void _expectAnonymous() {
  for (final alias in [_writer, _sourceWriter, _otherWriter, _guest]) {
    expect(find.textContaining(alias), findsNothing);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  testWidgets('Activity distinguishes a move on my reply from one on my post', (
    t,
  ) async {
    final b = _Board();
    b.rows.clear();
    b.rows.addAll([
      _row('p', 'me', 1, _root, intent: 'invite'),
      _row('myReply', 'me', 2, _target, parent: 'p'),
      _row('regular', 'peer', 3, _aside, parent: 'p'),
      _row('first', 'peer', 4, _hear, parent: 'p', intent: 'moveHear'),
      _row(
        'second',
        'peer',
        5,
        _help,
        parent: 'p',
        reply: 'myReply',
        intent: 'moveHelp',
      ),
    ]);
    for (final id in ['second', 'first', 'regular']) {
      b.events.add({
        'id': id,
        'kind': 'reply',
        'actor': 'peer',
        'post': id,
        'created_at': b.row(id)['created_at'],
      });
    }
    await _open(t, const Size(1280, 900), scenario: b);
    await _press(t, 'live-tab-2');
    await _press(t, 'live-activity-moves');
    expect(find.textContaining('شارك بخطوته على ردّك'), findsOneWidget);
    expect(find.textContaining('شارك بخطوته على موقفك'), findsOneWidget);
    expect(find.textContaining('هعرض مساعدة'), findsOneWidget);
    expect(find.textContaining('هسمع الأول'), findsOneWidget);
    expect(find.textContaining(_aside), findsNothing);
    await t.tap(find.textContaining(_help));
    await t.pumpAndSettle();
    _expectJump('second');
    await t.pumpWidget(const SizedBox.shrink());
  });
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';

    testWidgets(
      'Compare different first actions without naming speakers at $variant',
      (t) async {
        final api = await _open(t, size, scale: scale, dark: dark);
        expect(_inside(_card('p'), _root), findsOneWidget);
        expect(_inside(_choice('now'), _hear), findsOneWidget);
        expect(_inside(_choice('help'), _help), findsOneWidget);
        expect(_inside(_choice('now'), 'هسمع الأول'), findsOneWidget);
        expect(_inside(_choice('help'), 'هعرض مساعدة'), findsOneWidget);
        expect(find.text(_initial), findsNothing);
        expect(_choice('first'), findsNothing);
        expect(_choice('guest'), findsNothing);
        expect(find.text(_aside), findsNothing);
        expect(key('live-move-write-p'), findsOneWidget);
        _expectAnonymous();
        await saveReview(t, 'live-moves-$variant');
        await _press(t, 'live-move-compare-p');
        final compare = key('live-move-comparison-p');
        expect(_inside(compare, _root), findsOneWidget);
        expect(_inside(_choice('now'), _hear), findsOneWidget);
        expect(_choice('first'), findsNothing);
        _expectAnonymous();
        await saveReview(t, 'live-move-compare-$variant');
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Comparison keeps one current reason per person and a prior change in context',
    (t) async {
      final api = await _open(t, const Size(1080, 2200), viaMenu: true);
      expect(key('live-create-invite'), findsOneWidget);
      await _press(t, 'live-move-compare-p');
      final compare = key('live-move-comparison-p');
      for (final (id, reason) in [
        ('now', _hear),
        ('guest', _different),
        ('help', _help),
      ]) {
        expect(_inside(_choice(id), reason), findsOneWidget);
      }
      expect(_inside(_choice('now'), _initial), findsOneWidget);
      expect(_choice('first'), findsNothing);
      expect(_inside(compare, _aside), findsNothing);
      expect(
        t.getTopLeft(_choice('now')).dy,
        lessThan(t.getTopLeft(_choice('guest')).dy),
      );
      expect(
        t.getTopLeft(_choice('guest')).dy,
        lessThan(t.getTopLeft(_choice('help')).dy),
      );
      _expectAnonymous();
      await _press(t, 'live-move-read-guest');
      _expectJump('guest');
      _expectAnonymous();
      await _press(t, 'live-thread-back');
      expect(compare, findsOneWidget);
      await _press(t, 'live-move-back');
      await _press(t, 'live-move-read-target-p');
      expect(key('live-thread-body-p'), findsOneWidget);
      expect(key('live-thread-share-reply'), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A reaction on a sample follows the same reply into comparison and saving targets only that reply',
    (t) async {
      final api = await _open(t, const Size(1080, 2200));
      await _press(t, 'live-impact-now');
      await _press(t, 'live-effect-perspective');
      expect(api.writes.single, {
        'op': 'impact',
        'post': 'now',
        'kind': 'perspective',
        'viewer': 'me',
      });
      await _press(t, 'live-move-compare-p');
      expect(
        _inside(key('live-impact-now'), ImpactKind.perspective.label),
        findsOneWidget,
      );
      expect(
        _inside(key('live-impact-guest'), ImpactKind.perspective.label),
        findsNothing,
      );
      expect(key('live-impact-first'), findsNothing);
      expect(key('live-reply-now'), findsOneWidget);
      await _press(t, 'live-save-now');
      expect(api.saved, {'now'});
      await _press(t, 'live-move-back');
      await _poll(t);
      expect(
        find.descendant(
          of: key('live-save-now'),
          matching: find.byIcon(Icons.bookmark_rounded),
        ),
        findsOneWidget,
      );
      expect(api.writes, hasLength(2));
      _expectAnonymous();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('A nested question and its answer lead to two distinct replies', (
    t,
  ) async {
    final api = await _open(t, const Size(1080, 2200));
    _addBranch(api);
    await _press(t, 'live-refresh');
    expect(_inside(_card('q'), _target), findsOneWidget);
    expect(_inside(_card('q'), _answer), findsOneWidget);
    expect(_inside(_card('p'), _answer), findsNothing);
    expect(t.getTopLeft(_card('q')).dy, lessThan(t.getTopLeft(_card('p')).dy));
    await _press(t, 'live-move-read-target-q');
    _expectJump('q');
    await _press(t, 'live-thread-back');
    await _press(t, 'live-move-read-wait');
    _expectJump('wait');
    _expectAnonymous();
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Feed scopes distinguish different actions, a change of mind, and my participation',
    (t) async {
      final api = await _open(t, const Size(1080, 2200));
      _addBranch(api);
      await _press(t, 'live-refresh');
      await _press(t, 'live-moves-mine');
      expect(_card('q'), findsOneWidget);
      expect(_card('p'), findsNothing);
      await _press(t, 'live-moves-varied');
      expect(_card('q'), findsNothing);
      expect(_card('p'), findsOneWidget);
      await _press(t, 'live-moves-changed');
      expect(_card('q'), findsNothing);
      expect(_card('p'), findsOneWidget);
      // A new reason for the same move isn't a different first action.
      api.row('first')['intent'] = 'moveHear';
      await _press(t, 'live-refresh');
      expect(_card('p'), findsNothing);
      await _press(t, 'live-moves-varied');
      expect(_card('p'), findsOneWidget);
      api.rows.removeWhere((e) => e['id'] == 'help');
      await _press(t, 'live-refresh');
      expect(_card('p'), findsNothing);
      await _press(t, 'live-moves-all');
      expect(_card('p'), findsOneWidget);
      expect(_card('q'), findsOneWidget);
      expect(_choice('guest'), findsOneWidget);
      expect(_choice('now'), findsOneWidget);
      expect(_choice('first'), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Search surfaces the matching current answer, never a sibling or past choice',
    (t) async {
      final api = await _open(t, const Size(1080, 2200));
      _addBranch(api);
      await _press(t, 'live-refresh');
      await _press(t, 'live-search-button');
      for (final (query, id) in [
        ('زميلي', 'p'),
        ('وقف ليه', 'p'),
        ('في الفريق', 'q'),
        ('الاستراحة', 'q'),
        ('الطاقة الشمسية', ''),
        ('الجملة مكانه', ''),
      ]) {
        await t.enterText(key('live-search'), query);
        await t.pumpAndSettle();
        for (final target in ['p', 'q']) {
          expect(
            _card(target),
            target == id ? findsOneWidget : findsNothing,
            reason: query,
          );
        }
        if (query == 'وقف ليه') {
          expect(_inside(_choice('guest'), _different), findsOneWidget);
        }
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A live comparison drops blocked authors and withdrawn entries during polling',
    (t) async {
      final api = await _open(t, const Size(1080, 2200));
      await _press(t, 'live-move-compare-p');
      expect(_choice('now'), findsOneWidget);
      api.rows.removeWhere((e) => e['id'] == 'first');
      await _poll(t);
      expect(find.text(_initial), findsNothing);
      expect(_inside(_choice('now'), _hear), findsOneWidget);
      api.rows.add(
        _row(
          'later',
          'peer',
          7,
          'مش هتكلم بالنيابة عنه.',
          parent: 'p',
          intent: 'moveBoundary',
        ),
      );
      await _poll(t);
      expect(_choice('now'), findsNothing);
      expect(_inside(_choice('later'), _hear), findsOneWidget);
      expect(_inside(_choice('later'), 'هحطّ حدود'), findsOneWidget);
      api.blocked.add('peer');
      await _poll(t);
      expect(_choice('later'), findsNothing);
      expect(find.text(_hear), findsNothing);
      expect(find.text(_initial), findsNothing);
      expect(_choice('guest'), findsOneWidget);
      api.rows.removeWhere((e) => e['id'] == 'help');
      await _poll(t);
      expect(find.text(_help), findsNothing);
      expect(_choice('guest'), findsOneWidget);
      api.rows.removeWhere((e) => e['id'] == 'p');
      await _poll(t);
      expect(find.text(_root), findsNothing);
      expect(find.text(_different), findsNothing);
      expect(key('live-move-write-p'), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Invites can be empty, self answers are excluded, and ordinary posts need a real choice',
    (t) async {
      final api = await _open(t, const Size(1080, 2200));
      api.rows
        ..clear()
        ..addAll([
          _row('mine', 'me', 1, _target, intent: 'invite'),
          _row('open', 'host', 2, _root, intent: 'invite'),
          _row('self', 'host', 3, _help, parent: 'open', intent: 'moveHelp'),
          _row('story', 'peer', 4, _aside),
        ]);
      await _press(t, 'live-refresh');
      expect(_card('mine'), findsOneWidget);
      expect(key('live-move-write-mine'), findsNothing);
      expect(_card('open'), findsOneWidget);
      expect(key('live-move-write-open'), findsOneWidget);
      expect(_choice('self'), findsNothing);
      expect(_card('story'), findsNothing);
      api.rows.add(
        _row('new', 'author', 5, _answer, parent: 'story', intent: 'moveOther'),
      );
      await _press(t, 'live-refresh');
      expect(_inside(_card('story'), _answer), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Invalid reply edges disappear without attaching choices to the root',
    (t) async {
      final api = await _open(t, const Size(1080, 2200));
      api.rows.removeWhere(
        (e) => ['first', 'help', 'guest', 'now'].contains(e['id']),
      );
      api.row('p').remove('intent');
      _addBranch(api);
      await _press(t, 'live-refresh');
      expect(_card('q'), findsOneWidget);
      expect(_card('p'), findsNothing);
      for (final (id, field, value) in <(String, String, Object)>[
        ('wait', 'author_id', 'peer'),
        ('wait', 'topic', 'money'),
        ('wait', 'created_at', _at(6)),
        ('wait', 'reply_target_unavailable', true),
        ('q', 'reply_target_unavailable', true),
        ('q', 'reply_to', 'missing'),
      ]) {
        final before = api.row(id)[field];
        api.row(id)[field] = value;
        await _press(t, 'live-refresh');
        expect(_card('q'), findsNothing, reason: '$id / $field');
        expect(_card('p'), findsNothing, reason: '$id / $field');
        expect(find.text(_answer), findsNothing);
        api.row(id)[field] = before;
      }
      api.rows.removeWhere((e) => e['id'] == 'aside');
      await _press(t, 'live-refresh');
      expect(_card('q'), findsNothing);
      expect(_card('p'), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
