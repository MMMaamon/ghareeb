// The server's own rules are checked against its database in
// tool/meet88_test.cjs. This site keeps just enough to follow the pages.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/identity/fog.dart';
import 'package:ghareeb/identity/look.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart' show placeRounds69;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

const _base = 'https://ghareeb-test.momomaabosh-a81.workers.dev/';
const _today = 'd6a7a6f2-8d7e-4a4e-9a51-3c0a5c6d1a01';
const _guest = 'd6a7a6f2-8d7e-4a4e-9a51-3c0a5c6d1a03';
const _at = '2026-04-08T16:20:00Z', _later = '2026-04-08T17:20:00Z';

final _look = const Look(figure: 2, sky: 4, scene: 2, item: 3).code;

Json _face(String id, String name, int avatar) => {
  'id': id,
  'name': name,
  'avatar': avatar,
  'created_at': '2026-03-01T07:00:00Z',
  'points': 0,
};
final _host = _face('host', 'أفق 690206', _look);
final _visitor = _face('visitor', 'موج 498982', 5);

const _scenes = ['work', 'friend', 'trust'];
const _truth = [1, 0, 2];
const _why = ['يمكن عنده سبب.', null, 'اللي في الصورة أهم.'];

class _Site {
  _Site({this.ready = true, this.signed = true});
  bool ready, signed;
  final asked = <Json>[], accounts = <String>[];
  String? refuse;
  bool broken = false;
  Json news = {};
  bool open = false;
  int met = 0, earlier = 0;
  final picks = <Json>[];
  Json mirror = {'people': 0, 'of': 0, 'hits': 0, 'scenes': <Json>[]};

  // Today's meeting.
  bool started = false;
  int? own;
  final mine = <int>[], guess = <int>[];
  Json? hello;

  // Somebody who met this member, and wrote.
  Json came = {'at': _at, 'body': 'عجبني سببك في موقف الشغل.'};

  // Who a private conversation is open with, and why.
  final mutual = <String>[], talks = <String>[], left = <String>[];
  bool fresh = false;
  final posts = <Json>[];

  Iterable<Json> did(String op) => asked.where((q) => q['op'] == op);

  Json get card => {'open': open, 'met': met, 'picks': picks};

  Json meet() {
    final step = guess.length, done = step == 3;
    int same(List<int> list) => [
      for (final (i, v) in list.indexed)
        if (v == _truth[i]) v,
    ].length;
    return {
      'id': _today,
      'side': 'guest',
      'step': step,
      'of': 3,
      'at': '2026-04-08T16:20:00Z',
      'rounds': [
        for (var i = 0; i < step; i++)
          {
            'scene': _scenes[i],
            'truth': _truth[i],
            'mine': mine[i],
            'guess': guess[i],
            if (_why[i] case final why?) 'why': why,
          },
      ],
      if (done) ...{
        'done': true,
        'person': _host,
      } else ...{
        'scene': _scenes[step],
        'look': {
          if (step > 0) 'sky': 4,
          if (step > 1) ...{'figure': 2, 'scene': 2},
        },
        if (own != null && step == 0) 'own': own,
      },
      'hits': same(guess),
      'same': same(mine),
      'hello': ?hello,
      if (talks.contains('host')) 'talk': true,
    };
  }

  Json visit() => {
    'id': _guest,
    'side': 'host',
    'step': 3,
    'of': 3,
    'at': '2026-04-08T16:20:00Z',
    'rounds': [
      for (var i = 0; i < 3; i++)
        {
          'scene': _scenes[i],
          'truth': _truth[i],
          'mine': 0,
          'guess': 1,
          if (_why[i] case final why?) 'why': why,
        },
    ],
    'done': true,
    'person': _visitor,
    'hits': 1,
    'same': 1,
    'hello': came,
    if (talks.contains('visitor')) 'talk': true,
  };

  Json row(Json meet, {bool fresh = false}) => {
    'id': meet['id'],
    'person': meet['person'],
    'at': meet['at'],
    'of': 3,
    'hits': meet['hits'],
    'same': meet['same'],
    if (meet['hello'] case final Json hello)
      if (hello['answered'] != null)
        'answered': true
      else ...{
        'asked': true,
        if (hello['passed'] == true) 'passed': true,
      },
    if (fresh) 'fresh': true,
  };

  Json meets(Json q) {
    switch (q['op']) {
      case 'home':
        expect(q['offset'], isA<int>());
        return {
          'card': card,
          'next': DateTime.now()
              .add(const Duration(hours: 9))
              .toUtc()
              .toIso8601String(),
          if (started) 'meet': meet() else 'ready': ready,
        };
      case 'start':
        started = true;
        return {'meet': meet()};
      case 'play':
        expect(q['meet'], _today);
        expect(q['round'], guess.length);
        mine.add(q['mine'] as int);
        guess.add(q['guess'] as int);
        picks.add({'scene': _scenes[guess.length - 1], 'vote': q['mine']});
        return {'meet': meet(), 'card': card};
      case 'hello':
        hello = q['body'] == null ? null : {'at': _at, 'body': q['body']};
        return {'meet': meet()};
      case 'pass':
        came = {...came, 'passed': true};
        news = {};
        return {'meet': visit()};
      case 'leave':
        talks.remove(q['member']);
        left.add(q['member'] as String);
        return {};
      case 'one':
        fresh = false;
        return {'meet': q['meet'] == _guest ? visit() : meet()};
      case 'reply':
        came = {...came, 'answer': q['body'], 'answered': _later}
          ..remove('passed');
        talks.add('visitor');
        news = {};
        return {'meet': visit()};
      case 'list':
        return {
          'next': null,
          'people': [
            if (q['who'] == 'came')
              row(visit(), fresh: true)
            else if (guess.length == 3)
              row(meet()),
          ],
        };
      case 'pick':
        picks.removeWhere((p) => p['scene'] == q['scene']);
        if (q['vote'] != null) {
          picks.insert(0, {
            'scene': q['scene'],
            'vote': q['vote'],
            if (q['why'] != null) 'why': q['why'],
          });
        }
        if (picks.length < 3) open = false;
        return {'card': card};
      case 'open':
        open = q['enabled'] as bool;
        return {'card': card};
      case 'report':
        return {};
      case 'mirror':
        return {'mirror': mirror};
      case 'earlier':
        return {'earlier': earlier};
      case 'bring':
        for (var i = 0; i < earlier; i++) {
          picks.add({'scene': 'official00${i + 1}', 'vote': 0});
        }
        earlier = 0;
        return {'card': card};
    }
    throw StateError('Unexpected ${q['op']}');
  }

  http.Response direct(
    http.Request request,
    http.Response Function(Object, [int]) json,
  ) {
    final peer = request.headers['X-Ghareeb-Peer'];
    if (request.method == 'POST') return json({'ok': true});
    if (peer == null) {
      return json({
        'viewer': 'reader',
        'conversations': [
          for (final id in {...mutual, ...talks})
            {'member': id, 'lastAt': _later, 'unread': fresh},
        ],
      });
    }
    if (!talks.contains(peer) && !mutual.contains(peer)) {
      return json({'error': 'gh_forbidden'}, 403);
    }
    final guest = peer == 'host', words = guest ? hello : came;
    return json({
      'viewer': 'reader',
      'member': peer,
      'channel': _today,
      'pub': 'test',
      'receipts': true,
      'paused': false,
      'pausedByMe': false,
      'sharePresence': false,
      'active': false,
      'typing': false,
      'before': null,
      'messages': <Object>[],
      if (talks.contains(peer))
        'opening': {
          'meet': guest ? _today : _guest,
          if (fresh) 'fresh': true,
          'lines': [
            {'part': 'hello', 'mine': guest, 'body': words!['body'], 'at': _at},
            {
              'part': 'answer',
              'mine': !guest,
              'body': words['answer'],
              'at': _later,
            },
          ],
        },
    });
  }

  Future<http.Response> handle(http.Request request) async {
    http.Response json(Object value, [int status = 200]) =>
        http.Response.bytes(utf8.encode(jsonEncode(value)), status);
    if (request.url.path == '/api/account') {
      final q = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      accounts.add(q['op'] as String);
      return json({
        'ok': true,
        'token': 'a' * 64,
        'vault': {'pub': 'test', 'wrapped': 'test'},
      });
    }
    if (request.url.path == '/api/meet') {
      final q = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      expect(q['viewer'], 'reader');
      asked.add(q);
      if (broken) return json({'error': 'missing'}, 404);
      if (refuse case final code?) {
        refuse = null;
        return json({'error': code}, 409);
      }
      return json({'ok': true, ...meets(q)});
    }
    if (request.url.path == '/api/direct') {
      return direct(request, json);
    }
    if (request.method == 'POST') {
      final q = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      if (q['op'] == 'join') signed = true;
      return json({'ok': true});
    }
    if (!signed) return json({'signedIn': accounts.isNotEmpty});
    return json({
      'signedIn': true,
      'post_intents': true,
      'extended72': true,
      'me': _face('reader', 'ورق 150832', 1),
      'members': [_host, _visitor],
      'following': ['host'],
      'mutual': mutual,
      if (talks.isNotEmpty) 'talks': talks,
      'hasUnreadDirect': false,
      'posts': posts,
      if (news.isNotEmpty) 'meets': news,
    });
  }
}

Future<void> _start(
  WidgetTester t,
  _Site site, {
  Size size = const Size(390, 844),
  double scale = 1,
  String link = _base,
}) async {
  t.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  // The fog would drift for ever.
  t.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final client = MockClient(site.handle);
  addTearDown(client.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(prefs),
        liveHttpProvider.overrideWithValue(client),
        liveLocationProvider.overrideWithValue(Uri.parse(link)),
        liveVaultProvider.overrideWithValue(
          (input) async => {
            'password': '1' * 64,
            'vault': {'pub': 'test', 'wrapped': 'test'},
            'local': 'test',
            'code': 'abcde-12345-abcde-12345-abcde-12345-abcde-12345',
          },
        ),
      ],
      child: const LiveNetwork(),
    ),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

/// Looks down the page, then back up it.
Future<void> _see(WidgetTester t, Finder f) async {
  for (final step in const [-120.0, 120.0]) {
    for (var i = 0; i < 40 && f.hitTestable().evaluate().isEmpty; i++) {
      final page = find.byType(Scrollable).hitTestable().evaluate();
      if (page.isEmpty) return;
      // On a wide screen the page stands between two narrower columns.
      final area = page
          .map((e) => t.getRect(find.byWidget(e.widget)))
          .reduce((a, b) => b.width > a.width ? b : a);
      await t.dragFrom(Offset(area.left + 5, area.center.dy), Offset(0, step));
      await t.pumpAndSettle();
    }
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await _see(t, f);
  await t.tap(f.hitTestable().first);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

/// Explore keeps every question behind one door.
Future<void> _questions(WidgetTester t) async {
  await _tap(t, key('nav-discover67'));
  await _tap(t, key('questions91-door'));
}

String _choice(int round, int vote) =>
    placeRounds69[_scenes[round]]!.choices[vote];

/// Answers for oneself, then guesses.
Future<void> _round(WidgetTester t, int mine, int guess) async {
  await _tap(t, key('meet88-option-$mine'));
  await _tap(t, key('meet88-option-$guess'));
}

Glimpse _fog(WidgetTester t) =>
    t.widget<FogScene>(find.byKey(const ValueKey('fog88'))).glimpse;

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

String? _clip;
void _watchClipboard() {
  _clip = null;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      _clip = (call.arguments as Map)['text'] as String;
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}

void main() {
  setUpAll(loadReviewFonts);

  for (final (size, scale) in const [
    (Size(320, 640), 1.0),
    (Size(320, 640), 2.0),
    (Size(390, 844), 1.0),
    (Size(844, 390), 1.0),
    (Size(1280, 860), 1.0),
  ]) {
    testWidgets('A whole meeting fits ${size.width}×${size.height} at $scale', (
      t,
    ) async {
      final site = _Site()
        ..news = {'asked': 1, 'told': 0, 'came': 1, 'hello': _guest};
      await _start(t, site, size: size, scale: scale);
      await _tap(t, key('stranger90-line'));
      expect(key('meet88'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await _round(t, i, 1);
        await _see(t, key('meet88-next'));
        await _tap(t, key('meet88-next'));
      }
      await _see(t, key('meet88-end'));
      expect(find.text('أفق 690206 مبقاش غريب'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await _see(t, key('hello90-start-$i'));
        expect(key('hello90-start-$i'), findsOneWidget);
      }
      await _tap(t, key('hello90-start-2'));
      await _tap(t, key('hello90-send'));
      expect(site.did('hello'), hasLength(1));
      expect(key('hello90-first'), findsOneWidget);
      await _tap(t, key('turn88-open'));
      expect(key('card88'), findsOneWidget);
      await _tap(t, key('card88-add'));
      expect(key('pick88'), findsOneWidget);
      await _tap(t, key('pick88-0'));
      await _tap(t, key('pick88-save'));
      expect(site.picks, hasLength(4));
      Navigator.of(t.element(key('card88'))).pop();
      await t.pumpAndSettle();
      Navigator.of(t.element(key('meet88'))).pop();
      await t.pumpAndSettle();
      // One message waits, so one tap leads to it.
      await _tap(t, key('hello90-note'));
      expect(key('meeting88'), findsOneWidget);
      await _see(t, key('meeting88-face'));
      expect(key('meeting88-face'), findsOneWidget);
      await _see(t, key('hello90-words'));
      expect(key('intro-privacy92'), findsOneWidget);
      expect(
        t.getBottomLeft(key('intro-privacy92')).dy,
        lessThanOrEqualTo(t.getTopLeft(key('hello90-words')).dy),
      );
      await t.enterText(key('hello90-words'), 'أهلًا بيك.');
      await t.pumpAndSettle();
      await _tap(t, key('hello90-send'));
      expect(key('live-chat'), findsOneWidget);
      expect(key('opening90'), findsOneWidget);
      await _finish(t);
    });
  }

  testWidgets('The fog lifts one answer at a time, after each guess', (
    t,
  ) async {
    _watchClipboard();
    final site = _Site();
    await _start(t, site);
    // One quiet line, not a card, and looking at it does not use up the day.
    expect(t.getSize(key('stranger90-line')).height, lessThan(72));
    expect(key('stranger88'), findsNothing);
    expect(site.did('start'), isEmpty);
    await _tap(t, key('stranger90-line'));
    expect(site.did('start'), hasLength(1));
    expect(_fog(t).clear, 0);
    expect(find.text('إنت تعمل إيه؟'), findsOneWidget);
    expect(key('meet88-fair'), findsOneWidget);
    await _tap(t, key('meet88-option-0'));
    // The visitor's own answer can still change. Nothing was sent yet.
    expect(find.text('وتفتكر هو عمل إيه؟'), findsOneWidget);
    expect(site.did('play'), isEmpty);
    await _tap(t, key('meet88-mine'));
    await _tap(t, key('meet88-option-2'));
    await _tap(t, key('meet88-option-1'));
    expect(site.did('play').single, containsPair('mine', 2));
    expect(site.did('play').single, containsPair('guess', 1));
    expect(find.text('عرفته!'), findsOneWidget);
    expect(find.text('توقّعت صح، واختيارك كان مختلف.'), findsOneWidget);
    expect(find.text('يمكن عنده سبب.'), findsOneWidget);
    expect(_fog(t).sky, 4);
    expect(_fog(t).figure, isNull);
    // Nobody chose the first one, so it no longer takes room.
    expect(key('meet88-option-0'), findsNothing);
    await _tap(t, key('meet88-next'));
    await _round(t, 0, 1);
    expect(find.text('فاجئك.'), findsOneWidget);
    expect(
      find.text('اتّفقتوا في التصرّف، رغم إن توقّعك كان مختلف.'),
      findsOneWidget,
    );
    // This answer came without a reason.
    expect(key('why88-1'), findsNothing);
    expect(_fog(t).figure, 2);
    expect(_fog(t).look, isNull);
    await _tap(t, key('meet88-next'));
    await _round(t, 0, 0);
    expect(_fog(t).look, _look);
    expect(find.text('شوف هو مين'), findsOneWidget);
    // The nickname waits for the last page.
    expect(find.textContaining('أفق 690206'), findsNothing);
    await _tap(t, key('meet88-next'));
    expect(find.text('أفق 690206 مبقاش غريب'), findsOneWidget);
    expect(find.text('توقّعت ١ من ٣ · اتفقتوا في ١'), findsOneWidget);
    await _tap(t, key('recap93-turn-1'));
    expect(key('why88-1'), findsNothing);
    await _tap(t, key('recap93-turn-0'));
    expect(key('why88-0'), findsOneWidget);
    // What surprised the visitor is the first thing worth writing about.
    expect(find.text('ليه اخترت «${_choice(1, 0)}»؟'), findsOneWidget);
    // What is sent spoils nothing: no nickname, no situation, no answer.
    await _tap(t, key('meet89-send'));
    expect(_clip, startsWith('غريب النهارده 👻🌫️🌫️\n'));
    expect(Uri.parse(_clip!.split('\n').last).hasFragment, isFalse);
    expect(_clip, isNot(contains('أفق')));
    Navigator.of(t.element(key('meet88'))).pop();
    await t.pumpAndSettle();
    // The line stays until the next step is taken, and then it leaves.
    expect(find.text('ابعتله أول رسالة.'), findsOneWidget);
    await _tap(t, key('stranger90-line'));
    expect(key('meeting88'), findsOneWidget);
    expect(key('intro-privacy92'), findsOneWidget);
    expect(
      t.getBottomLeft(key('intro-privacy92')).dy,
      lessThanOrEqualTo(t.getTopLeft(key('hello90-words')).dy),
    );
    await t.enterText(key('hello90-words'), '  سؤال عن الشغل.  ');
    await t.pumpAndSettle();
    await _tap(t, key('hello90-send'));
    expect(site.did('hello').single['body'], 'سؤال عن الشغل.');
    Navigator.of(t.element(key('meeting88'))).pop();
    await t.pumpAndSettle();
    expect(key('stranger90-line'), findsNothing);
    await _questions(t);
    await _see(t, key('stranger88-known'));
    expect(find.text('رسالتك وصلت. غريب جديد هيستناك بكرة.'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('A meeting left halfway goes on where it stopped', (t) async {
    final site = _Site()
      ..started = true
      ..mine.add(0)
      ..guess.add(0);
    await _start(t, site);
    expect(find.text('فاضل ٢ من ٣ مواقف وتعرفه.'), findsOneWidget);
    await _tap(t, key('stranger90-line'));
    expect(_fog(t).sky, 4);
    expect(find.text(placeRounds69['friend']!.prompt), findsOneWidget);
    await _finish(t);
  });

  testWidgets('An answer given before is not asked for twice', (t) async {
    final site = _Site()..own = 2;
    await _start(t, site);
    await _tap(t, key('stranger90-line'));
    expect(find.text('وتفتكر هو عمل إيه؟'), findsOneWidget);
    expect(key('meet88-mine'), findsNothing);
    expect(key('meet88-fair'), findsOneWidget);
    await _tap(t, key('meet88-option-1'));
    expect(site.did('play').single, containsPair('mine', 2));
    await _finish(t);
  });

  testWidgets('A refusal keeps the choice and says why', (t) async {
    final site = _Site();
    await _start(t, site);
    site.refuse = 'gh_meet_none';
    await _tap(t, key('stranger90-line'));
    expect(key('meet88-error'), findsOneWidget);
    expect(find.text('مفيش غريب متاح دلوقتي. جرّب بعد شوية.'), findsOneWidget);
    await _tap(t, find.text('إعادة المحاولة'));
    expect(key('meet88-prompt'), findsOneWidget);
    await _tap(t, key('meet88-option-0'));
    site.refuse = 'busy';
    await _tap(t, key('meet88-option-1'));
    // Still the same round, with the visitor's own answer in place.
    expect(find.text('وتفتكر هو عمل إيه؟'), findsOneWidget);
    expect(key('meet88-next'), findsNothing);
    await _tap(t, key('meet88-option-1'));
    expect(key('meet88-next'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('A site that cannot answer shows no line at all', (t) async {
    final site = _Site()..broken = true;
    await _start(t, site);
    expect(key('stranger90-line'), findsNothing);
    // Nobody wrote here yet, so there is still something to do.
    expect(key('first91'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('People come first at home, and questions live in Explore', (
    t,
  ) async {
    final site = _Site()
      ..posts.addAll([
        for (var i = 0; i < 5; i++)
          {
            'id': 'post$i',
            'author_id': 'host',
            'topic': 'work',
            'kind': 'story',
            'helpful': 0,
            'voted': false,
            'body': 'موقف رقم $i حصل النهارده.',
            'created_at': '2026-04-08T1$i:20:00Z',
          },
      ]);
    await _start(t, site);
    final write = t.getRect(key('live-create'));
    final line = t.getRect(key('stranger90-line'));
    final post = t.getRect(find.text('موقف رقم 4 حصل النهارده.'));
    expect(write.top, lessThan(line.top));
    expect(line.bottom, lessThan(post.top));
    // The first post is read without scrolling.
    expect(post.bottom, lessThan(500));
    // This is a shortcut, not a forced poll in the feed.
    expect(key('home-place92'), findsOneWidget);
    expect(
      find.descendant(
        of: key('home-place92'),
        matching: find.text('لو كنت مكاني'),
      ),
      findsOneWidget,
    );
    expect(key('home-saved92'), findsOneWidget);
    expect(find.text('الغرباء شايفينك إزاي'), findsNothing);
    await _questions(t);
    await _see(t, key('stranger88-open'));
    expect(key('stranger88-open'), findsOneWidget);
    await _see(t, find.text('لو كنت مكاني'));
    expect(find.text('لو كنت مكاني'), findsOneWidget);
    await _see(t, key('live-daily'));
    expect(key('live-daily'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('With nobody to meet, a drawn example shows the idea', (t) async {
    final site = _Site(ready: false);
    await _start(t, site);
    // Home has nothing to offer here. Explore explains the idea.
    expect(key('stranger90-line'), findsNothing);
    await _questions(t);
    await _tap(t, key('stranger88-open'));
    expect(key('meet88-drawn'), findsOneWidget);
    // It never pretends to be somebody who will see the answers.
    expect(key('meet88-fair'), findsNothing);
    for (var i = 0; i < 3; i++) {
      await _round(t, 0, 1);
      expect(key('why88-$i'), findsOneWidget);
      expect(key('why88-flag-$i'), findsNothing);
      await _tap(t, key('meet88-next'));
    }
    expect(find.text('كده الضباب راح'), findsOneWidget);
    expect(key('hello90'), findsNothing);
    expect(site.did('play'), isEmpty);
    expect(site.did('pick'), isEmpty);
    // The answers reach the card only if the member opens it.
    await _tap(t, key('turn88-open'));
    expect(site.did('pick'), hasLength(3));
    expect(site.open, isTrue);
    expect(key('card88'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('Answering a first message opens the conversation', (t) async {
    final site = _Site()
      ..started = true
      ..news = {'asked': 1, 'told': 0, 'came': 1, 'hello': _guest};
    await _start(t, site);
    expect(find.text('غريب كتبلك'), findsOneWidget);
    // It waits among the messages as well.
    await _tap(t, key('live-tab-3'));
    expect(key('live-direct-visitor'), findsNothing);
    await _tap(t, key('hello90-door'));
    expect(find.text('قابلك وتوقّع ١ من ٣ · اتفقتوا في ١'), findsOneWidget);
    expect(find.text('عجبني سببك في موقف الشغل.'), findsOneWidget);
    // One's own reasons, so there is nothing to report in them.
    expect(find.text('ليه؟ بكلامك'), findsWidgets);
    expect(key('why88-flag-0'), findsNothing);
    expect(t.widget<FilledButton>(key('hello90-send')).onPressed, isNull);
    // Contact details never leave the page.
    await t.enterText(key('hello90-words'), 'كلمني على 01012345678');
    await t.pumpAndSettle();
    await _tap(t, key('hello90-send'));
    expect(site.did('reply'), isEmpty);
    expect(key('hello90-error'), findsOneWidget);
    await t.enterText(key('hello90-words'), '  حصلتلي قبل كده.  ');
    await t.pumpAndSettle();
    await _tap(t, key('hello90-send'));
    expect(site.did('reply').single['body'], 'حصلتلي قبل كده.');
    expect(key('live-chat'), findsOneWidget);
    // The words that began it stay above the rest, the other side's to report.
    expect(find.text('عجبني سببك في موقف الشغل.'), findsOneWidget);
    expect(find.text('حصلتلي قبل كده.'), findsOneWidget);
    expect(key('line90-flag-hello'), findsOneWidget);
    expect(key('line90-flag-answer'), findsNothing);
    // Nobody follows anybody here, so there is another way out.
    await _tap(t, key('chat-privacy'));
    await _tap(t, key('chat-leave90'));
    await _tap(t, find.text('إلغاء'));
    expect(site.left, isEmpty);
    await _tap(t, key('chat-privacy'));
    await _tap(t, key('chat-leave90'));
    await _tap(t, key('live-confirm'));
    expect(site.left, ['visitor']);
    // Back to the page it came from, with nothing left to open.
    expect(key('live-chat'), findsNothing);
    expect(find.text('المحادثة دي اتقفلت.'), findsWidgets);
    await _finish(t);
  });

  testWidgets('A first message can wait without anybody being told', (t) async {
    final site = _Site()
      ..started = true
      ..news = {'asked': 2, 'told': 0, 'came': 2, 'hello': _guest};
    await _start(t, site);
    // More than one, so the list comes first.
    await _tap(t, key('hello90-note'));
    expect(t.widget<ChoiceChip>(key('met88-came')).selected, isTrue);
    expect(find.text('كتبلك ومستني ردّك'), findsOneWidget);
    // What strangers expected belongs to the card, not to this list.
    expect(key('mirror89-door'), findsNothing);
    await _tap(t, key('met88-$_guest'));
    await _tap(t, key('hello90-pass'));
    expect(site.did('pass'), hasLength(1));
    expect(key('hello90-pass'), findsNothing);
    expect(
      find.text('عدّيتها، وهو مش هيعرف. تقدر تردّ في أي وقت.'),
      findsOneWidget,
    );
    expect(key('hello90-words'), findsOneWidget);
    Navigator.of(t.element(key('meeting88'))).pop();
    await t.pumpAndSettle();
    expect(find.text('كتبلك'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('A message is changed or taken back until it is answered', (
    t,
  ) async {
    final site = _Site()
      ..started = true
      ..mine.addAll([0, 0, 0])
      ..guess.addAll([1, 1, 1]);
    await _start(t, site);
    await _tap(t, key('stranger90-line'));
    await _tap(t, key('hello90-start-0'));
    await _tap(t, key('hello90-send'));
    expect(site.did('hello').single['body'], 'ليه اخترت «${_choice(1, 0)}»؟');
    expect(find.text('رسالتك وصلت'), findsOneWidget);
    expect(key('hello90-words'), findsNothing);
    await _tap(t, key('hello90-edit'));
    await t.enterText(key('hello90-words'), 'حصل معاك فعلًا؟');
    await t.pumpAndSettle();
    await _tap(t, key('hello90-send'));
    expect(find.text('حصل معاك فعلًا؟'), findsOneWidget);
    await _tap(t, key('hello90-take'));
    expect(site.did('hello').last['body'], isNull);
    expect(key('hello90-words'), findsOneWidget);
    // Answered meanwhile. The second message has a better place to go.
    await t.enterText(key('hello90-words'), 'رسالة تانية');
    await t.pumpAndSettle();
    site.refuse = 'gh_meet_answered';
    await _tap(t, key('hello90-send'));
    expect(
      find.text('ردّ على رسالتك خلاص. كمّلوا في الرسائل.'),
      findsOneWidget,
    );
    await _finish(t);
  });

  testWidgets('An answer leads straight into the conversation', (t) async {
    final site = _Site()
      ..started = true
      ..mine.addAll([0, 0, 0])
      ..guess.addAll([1, 1, 1])
      ..hello = {
        'at': _at,
        'body': 'ليه كده؟',
        'answer': 'ردّ مؤذي',
        'answered': _later,
      }
      ..talks.add('host')
      ..fresh = true
      ..news = {'asked': 0, 'told': 1, 'came': 0, 'by': 'host'};
    await _start(t, site);
    await _tap(t, key('hello90-note'));
    expect(key('live-chat'), findsOneWidget);
    // Reading it here is enough to settle the mark.
    expect(site.did('one'), hasLength(1));
    expect(find.text('ليه كده؟'), findsOneWidget);
    expect(find.text('ردّ مؤذي'), findsOneWidget);
    await _tap(t, key('line90-flag-answer'));
    await _tap(t, find.text('إلغاء'));
    expect(site.did('report'), isEmpty);
    await _tap(t, key('line90-flag-answer'));
    await _tap(t, key('report88-abuse'));
    expect(site.did('report').single, containsPair('part', 'answer'));
    expect(find.text('ردّ مؤذي'), findsNothing);
    Navigator.of(t.element(key('live-chat'))).pop();
    await t.pumpAndSettle();
    // The conversation is in the inbox, and the meeting leads to it too.
    await _tap(t, key('live-tab-3'));
    expect(key('live-direct-host'), findsOneWidget);
    await _questions(t);
    await _tap(t, key('stranger88-known'));
    expect(find.text('ردّ مؤذي'), findsNothing);
    await _tap(t, key('why88-flag-2'));
    await _tap(t, key('report88-privacy'));
    expect(site.did('report').last, containsPair('part', 2));
    expect(find.text('اللي في الصورة أهم.'), findsNothing);
    expect(find.text('يمكن عنده سبب.'), findsOneWidget);
    await _tap(t, key('hello90-talk'));
    expect(key('live-chat'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('Friends who follow each other close a chat the usual way', (
    t,
  ) async {
    final site = _Site()..mutual.add('host');
    await _start(t, site);
    await _tap(t, key('live-tab-3'));
    await _tap(t, key('live-direct-host'));
    expect(key('opening90'), findsNothing);
    await _tap(t, key('chat-privacy'));
    expect(key('chat-leave90'), findsNothing);
    await _finish(t);
  });

  testWidgets('A card opens with three answers and closes with one switch', (
    t,
  ) async {
    _watchClipboard();
    final site = _Site()
      ..picks.addAll([
        {'scene': 'work', 'vote': 1},
        {'scene': 'friend', 'vote': 0, 'why': 'المقابلة أهم.'},
      ]);
    await _start(t, site);
    await _questions(t);
    await _tap(t, key('met88-door'));
    expect(key('met88-empty'), findsOneWidget);
    await _tap(t, key('card88-door'));
    Switch toggle() => t.widget<Switch>(
      find.descendant(of: key('card88-open'), matching: find.byType(Switch)),
    );
    expect(toggle().onChanged, isNull);
    expect(key('card88-share'), findsNothing);
    await _tap(t, key('card88-add'));
    expect(t.widget<FilledButton>(key('pick88-save')).onPressed, isNull);
    await _tap(t, key('pick88-2'));
    await t.enterText(key('pick88-why'), 'عشان أرتاح.');
    await _tap(t, key('pick88-save'));
    expect(site.did('pick').single['why'], 'عشان أرتاح.');
    expect(site.did('pick').single['scene'], isNot(anyOf('work', 'friend')));
    await _tap(t, key('card88-open'));
    expect(site.open, isTrue);
    // A friend's link carries three answers and the drawing. No nickname, no
    // words, and the part of the address that never reaches a server.
    await _tap(t, key('card88-share'));
    final link = Uri.parse(_clip!.split('\n').last);
    final sent = meetFocus88(link)!;
    expect(sent.look, 1);
    expect(sent.picks, hasLength(3));
    expect(link.query, isEmpty);
    expect(_clip, isNot(contains('ورق')));
    expect(_clip, isNot(contains('المقابلة أهم')));
    // Two answers are too few to be met by.
    await _tap(t, key('card88-remove-work'));
    expect(site.open, isFalse);
    expect(toggle().onChanged, isNull);
    await _finish(t);
  });

  test('A friend’s link says what it holds or nothing at all', () {
    final link = meetLink88(77, [
      (id: 'work', vote: 1),
      (id: 'friend', vote: 0),
      (id: 'trust', vote: 2),
    ]);
    final back = meetFocus88(Uri.parse(link))!;
    expect(back.look, 77);
    expect(back.reply, isFalse);
    final answer = meetLink88(77, [
      (id: 'work', vote: 1),
      (id: 'friend', vote: 0),
      (id: 'trust', vote: 2),
    ], reply: true);
    expect(meetFocus88(Uri.parse(answer))!.reply, isTrue);
    expect(back.picks.map((p) => '${p.id}-${p.vote}'), [
      'work-1',
      'friend-0',
      'trust-2',
    ]);
    for (final wrong in [
      '#meet=1.77.work-1.friend-0',
      '#meet=1.77.work-1.work-0.trust-2',
      '#meet=1.77.work-3.friend-0.trust-2',
      '#meet=1.77.work-1.friend-0.nobody-2',
      '#meet=1.${Look.count}.work-1.friend-0.trust-2',
      '#meet=3.77.work-1.friend-0.trust-2',
      '?person=x#meet=1.77.work-1.friend-0.trust-2',
    ]) {
      expect(meetFocus88(Uri.parse('$_base$wrong')), isNull, reason: wrong);
    }
    expect(() => meetLink88(Look.count, const []), throwsArgumentError);
  });

  for (final (size, scale) in const [
    (Size(320, 640), 1.0),
    (Size(320, 640), 2.0),
    (Size(1280, 860), 1.0),
  ]) {
    testWidgets(
      'A friend’s link is played before joining at ${size.width}×$scale',
      (t) async {
        _watchClipboard();
        final site = _Site(signed: false);
        await _start(
          t,
          site,
          size: size,
          scale: scale,
          link: meetLink88(_look, [
            (id: 'work', vote: 1),
            (id: 'friend', vote: 0),
            (id: 'trust', vote: 2),
          ]),
        );
        // The page's own example makes way for the friend.
        expect(key('shape90'), findsNothing);
        await _tap(t, key('guest88-start'));
        for (var i = 0; i < 3; i++) {
          await _round(t, i, 1);
          await _tap(t, key('meet88-next'));
        }
        expect(find.text('ده صاحبك اللي بعتلك اللينك'), findsOneWidget);
        expect(_fog(t).look, _look);
        // The result goes back with a link made of the answers just given.
        await _tap(t, key('back89-send'));
        final lines = _clip!.split('\n');
        expect(lines.first, 'عرفتك في ١ من ٣ 👻🌫️🌫️');
        final sent = meetFocus88(Uri.parse(lines.last))!;
        expect(sent.reply, isTrue);
        expect(sent.look, lessThan(Look.figures));
        expect(sent.picks.map((p) => '${p.id}-${p.vote}'), [
          'work-0',
          'friend-1',
          'trust-2',
        ]);
        await _tap(t, key('meet88-join'));
        expect(key('meet88'), findsNothing);
        await _see(t, key('guest88-next'));
        expect(key('guest88-next'), findsOneWidget);
        expect(site.asked, isEmpty);
        expect(site.accounts, isEmpty);
        await _finish(t);
      },
    );
  }

  for (final (size, scale) in const [
    (Size(320, 640), 1.0),
    (Size(320, 640), 2.0),
    (Size(390, 844), 1.0),
    (Size(844, 390), 1.0),
    (Size(1280, 860), 1.0),
  ]) {
    testWidgets(
      'The first page shows what is inside at ${size.width}×${size.height} and $scale',
      (t) async {
        final site = _Site(signed: false);
        await _start(t, site, size: size, scale: scale);
        await _see(t, key('shape90'));
        expect(key('shape90'), findsOneWidget);
        await _see(t, key('taste88-open'));
        // Signing in is still on this page, right after it.
        await _see(t, key('live-signin'));
        expect(key('live-signin'), findsOneWidget);
        expect(t.takeException(), isNull);
        await _finish(t);
      },
    );
  }

  testWidgets('A visitor tries the idea, joins, and finds the answers', (
    t,
  ) async {
    final site = _Site(signed: false);
    await _start(t, site);
    expect(key('live-signin'), findsOneWidget);
    // A situation and what people answered, and it says it is an example.
    expect(
      find.descendant(of: key('shape90'), matching: find.text('مثال')),
      findsOneWidget,
    );
    await _tap(t, key('taste88-open'));
    expect(key('meet88-drawn'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await _round(t, 2, 1);
      await _tap(t, key('meet88-next'));
    }
    await _tap(t, key('meet88-join'));
    // Joining comes next, with nothing left to try above it.
    expect(key('shape90'), findsNothing);
    expect(key('guest88-next'), findsOneWidget);
    await _see(t, key('live-username'));
    await t.enterText(key('live-username'), 'first_stranger');
    await t.enterText(key('live-password'), 'ordinaryStrongTest');
    await _tap(t, key('live-adult'));
    await _tap(t, key('live-register'));
    await _tap(t, key('live-reveal-code'));
    await _tap(t, key('live-code-saved'));
    await _tap(t, key('live-code-done'));
    expect(site.did('pick'), hasLength(3));
    expect(site.did('pick').map((q) => q['vote']), everyElement(2));
    // Kept, and still closed until the new member opens it.
    expect(site.did('open'), isEmpty);
    expect(key('card88'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('A link that comes back is not answered with a third', (t) async {
    _watchClipboard();
    final site = _Site()
      ..open = true
      ..picks.addAll([
        {'scene': 'work', 'vote': 2, 'why': 'سبب مكتوب'},
        {'scene': 'friend', 'vote': 0},
        {'scene': 'trust', 'vote': 1},
      ]);
    await _start(
      t,
      site,
      link: meetLink88(_look, [
        (id: 'work', vote: 1),
        (id: 'friend', vote: 0),
        (id: 'trust', vote: 2),
      ], reply: true),
    );
    expect(key('meet88'), findsOneWidget);
    // This member's own answers are on their card, so only guesses are asked.
    for (var i = 0; i < 3; i++) {
      expect(find.text('وتفتكر هو عمل إيه؟'), findsOneWidget);
      expect(key('meet88-mine'), findsNothing);
      await _tap(t, key('meet88-option-1'));
      await _tap(t, key('meet88-next'));
    }
    await _tap(t, key('back89-send'));
    expect(_clip, startsWith('عرفتك في ١ من ٣ 👻🌫️🌫️\n'));
    expect(_clip, isNot(contains('#meet')));
    expect(site.did('play'), isEmpty);
    expect(site.did('pick'), isEmpty);
    await _finish(t);
  });

  for (final (size, scale) in const [
    (Size(320, 640), 1.0),
    (Size(320, 640), 2.0),
    (Size(844, 390), 1.0),
    (Size(1280, 860), 1.0),
  ]) {
    testWidgets(
      'What strangers expected fits ${size.width}×${size.height} at $scale',
      (t) async {
        final site = _Site()
          ..open = true
          ..met = 5
          ..news = {'asked': 1, 'told': 0, 'came': 1}
          ..picks.addAll([
            {'scene': 'work', 'vote': 1},
            {'scene': 'friend', 'vote': 0},
            {'scene': 'trust', 'vote': 2},
          ])
          ..mirror = {
            'people': 5,
            'of': 15,
            'hits': 7,
            'scenes': [
              {
                'scene': 'work',
                'vote': 1,
                'people': 5,
                'guess': [4, 1, 0],
                'alike': 0,
              },
              {
                'scene': 'friend',
                'vote': 0,
                'people': 5,
                'guess': [5, 0, 0],
                'alike': 3,
              },
              // Too few to call it a surprise.
              {
                'scene': 'trust',
                'vote': 2,
                'people': 1,
                'guess': [0, 1, 0],
                'alike': 1,
              },
            ],
          };
        await _start(t, site, size: size, scale: scale);
        // It belongs to the card, and nowhere else.
        await _questions(t);
        await _tap(t, key('met88-door'));
        await _tap(t, key('card88-door'));
        await _tap(t, key('mirror89-door'));
        expect(key('mirror89'), findsOneWidget);
        await _see(t, find.text('توقّعوك صح ٧ من ١٥'));
        // The member's own drawing, only as clear as the guesses were right.
        final fog = t.widget<FogScene>(find.byType(FogScene).last).glimpse;
        expect(fog.look, isNull);
        await _see(t, key('mirror89-surprise'));
        final work = placeRounds69['work']!, friend = placeRounds69['friend']!;
        expect(
          find.text(
            '٤ من ٥ افتكروك هتختار «${work.choices[0]}». إنت اخترت «${work.choices[1]}».',
          ),
          findsOneWidget,
        );
        await _see(t, key('mirror89-plain'));
        expect(
          find.text('٥ من ٥ عرفوا إنك هتختار «${friend.choices[0]}».'),
          findsOneWidget,
        );
        await _see(t, key('mirror89-trust'));
        expect(key('mirror89-trust'), findsOneWidget);
        expect(t.takeException(), isNull);
        await _finish(t);
      },
    );
  }

  testWidgets('Too few people say nothing about anyone yet', (t) async {
    final site = _Site()
      ..open = true
      ..met = 2
      ..picks.addAll([
        for (final id in _scenes) {'scene': id, 'vote': 1},
      ]);
    await _start(t, site);
    await _questions(t);
    await _tap(t, key('met88-door'));
    await _tap(t, key('card88-door'));
    await _see(t, key('mirror89-door'));
    expect(find.text('هتظهر بعد ما ٣ يقابلوك. قابلك ٢.'), findsOneWidget);
    expect(t.widget<ListTile>(key('mirror89-door')).onTap, isNull);
    expect(site.did('mirror'), isEmpty);
    await _finish(t);
  });

  testWidgets('Older choices join the card in one tap, and only then', (
    t,
  ) async {
    final site = _Site()..earlier = 3;
    await _start(t, site);
    await _questions(t);
    await _tap(t, key('met88-door'));
    await _tap(t, key('card88-door'));
    await _see(t, key('earlier89'));
    expect(find.text('إجاباتك القديمة في «لو كنت مكاني»: ٣'), findsOneWidget);
    expect(site.did('bring'), isEmpty);
    await _tap(t, key('earlier89-bring'));
    expect(key('earlier89'), findsNothing);
    expect(site.picks, hasLength(3));
    // Still closed. Opening it is a separate choice.
    expect(site.open, isFalse);
    await _tap(t, key('card88-open'));
    expect(site.open, isTrue);
    await _finish(t);
  });

  testWidgets('Clearing a written reason says so to the server', (t) async {
    final site = _Site()
      ..picks.addAll([
        {'scene': 'work', 'vote': 1, 'why': 'سبب قديم'},
        {'scene': 'friend', 'vote': 0},
      ]);
    await _start(t, site);
    await _questions(t);
    await _tap(t, key('met88-door'));
    await _tap(t, key('card88-door'));
    await _tap(t, key('card88-pick-work'));
    await t.enterText(key('pick88-why'), '');
    await _tap(t, key('pick88-save'));
    // Leaving the field out would keep the old words.
    expect(site.did('pick').single, containsPair('why', null));
    await _finish(t);
  });
}
