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

final _look = const Look(figure: 2, sky: 4, scene: 2, item: 3).code;

Json _face(String id, String name, int avatar) => {
  'id': id,
  'name': name,
  'avatar': avatar,
  'created_at': '2026-03-01T07:00:00Z',
  'points': 0,
};
final _host = _face('host', 'أفق 690206', _look);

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
  Json? ask;

  // Somebody who met this member, and asked.
  Json came = {'round': 1, 'kind': 0, 'at': '2026-04-08T16:20:00Z'};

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
      if (ask != null) 'ask': ask,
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
    'person': _face('visitor', 'موج 498982', 5),
    'hits': 1,
    'same': 1,
    'ask': came,
  };

  Json row(Json meet, {bool fresh = false}) => {
    'id': meet['id'],
    'person': meet['person'],
    'at': meet['at'],
    'of': 3,
    'hits': meet['hits'],
    'same': meet['same'],
    if (meet['ask'] case final Json ask) ...{
      'asked': true,
      if (ask['answer'] != null) 'answered': true,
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
      case 'ask':
        ask = {
          'round': q['round'],
          'kind': q['kind'],
          'at': '2026-04-08T16:20:00Z',
        };
        return {'meet': meet()};
      case 'one':
        return {'meet': q['meet'] == _guest ? visit() : meet()};
      case 'reply':
        came = {
          ...came,
          'answer': q['body'],
          if (q['body'] != null) 'answered': '2026-04-08T17:20:00Z',
        }..removeWhere((_, v) => v == null);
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
      return json({'viewer': 'reader', 'conversations': <Object>[]});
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
      'members': [_host],
      'following': ['host'],
      'mutual': <Object>[],
      'hasUnreadDirect': false,
      'posts': <Object>[],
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
      final page = find.byType(Scrollable).hitTestable();
      if (page.evaluate().isEmpty) return;
      final area = t.getRect(page.first);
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
      final site = _Site()..news = {'asked': 1, 'told': 0, 'came': 1};
      await _start(t, site, size: size, scale: scale);
      await _tap(t, key('stranger88-open'));
      expect(key('meet88'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await _round(t, i, 1);
        await _see(t, key('meet88-next'));
        await _tap(t, key('meet88-next'));
      }
      await _see(t, key('meet88-end'));
      expect(find.text('أفق 690206 مبقاش غريب'), findsOneWidget);
      await _tap(t, key('ask88-kind-0'));
      expect(site.did('ask'), hasLength(1));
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
      await _tap(t, key('meet88-note'));
      expect(key('met88'), findsOneWidget);
      await _tap(t, key('met88-$_guest'));
      expect(key('meeting88'), findsOneWidget);
      await _see(t, key('meeting88-face'));
      expect(key('meeting88-face'), findsOneWidget);
      await _finish(t);
    });
  }

  testWidgets('The fog lifts one answer at a time, after each guess', (
    t,
  ) async {
    _watchClipboard();
    final site = _Site();
    await _start(t, site);
    expect(key('stranger88'), findsOneWidget);
    // Looking at the home page does not use up the day.
    expect(site.did('start'), isEmpty);
    await _tap(t, key('stranger88-open'));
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
    expect(find.text('يمكن عنده سبب.'), findsOneWidget);
    expect(_fog(t).sky, 4);
    expect(_fog(t).figure, isNull);
    // Nobody chose the first one, so it no longer takes room.
    expect(key('meet88-option-0'), findsNothing);
    await _tap(t, key('meet88-next'));
    await _round(t, 0, 1);
    expect(find.text('فاجئك.'), findsOneWidget);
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
    // The first surprise is the one offered to ask about.
    expect(t.widget<ChoiceChip>(key('ask88-round-0')).selected, isTrue);
    // What is sent spoils nothing: no nickname, no situation, no answer.
    await _tap(t, key('meet89-send'));
    expect(_clip, startsWith('غريب النهارده 👻🌫️🌫️\n'));
    expect(Uri.parse(_clip!.split('\n').last).hasFragment, isFalse);
    expect(_clip, isNot(contains('أفق')));
    await _tap(t, key('ask88-round-2'));
    await _tap(t, key('ask88-kind-0'));
    expect(site.did('ask').single, containsPair('round', 2));
    expect(key('ask88-sent'), findsOneWidget);
    Navigator.of(t.element(key('meet88'))).pop();
    await t.pumpAndSettle();
    expect(key('stranger88-known'), findsOneWidget);
    expect(key('stranger88'), findsNothing);
    await _tap(t, key('stranger88-known'));
    expect(key('meeting88'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('A meeting left halfway goes on where it stopped', (t) async {
    final site = _Site()
      ..started = true
      ..mine.add(0)
      ..guess.add(0);
    await _start(t, site);
    expect(
      find.text('الضباب بدأ يخفّ. فاضل ٢ من ٣ مواقف وتعرفه.'),
      findsOneWidget,
    );
    await _tap(t, key('stranger88-open'));
    expect(_fog(t).sky, 4);
    expect(find.text(placeRounds69['friend']!.prompt), findsOneWidget);
    await _finish(t);
  });

  testWidgets('An answer given before is not asked for twice', (t) async {
    final site = _Site()..own = 2;
    await _start(t, site);
    await _tap(t, key('stranger88-open'));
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
    await _tap(t, key('stranger88-open'));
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

  testWidgets('A site that cannot answer keeps its older home page', (t) async {
    final site = _Site()..broken = true;
    await _start(t, site);
    expect(key('stranger88'), findsNothing);
    expect(key('daily75-first'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('With nobody to meet, a drawn example shows the idea', (t) async {
    final site = _Site(ready: false);
    await _start(t, site);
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
    expect(key('ask88'), findsNothing);
    expect(site.did('play'), isEmpty);
    expect(site.did('pick'), isEmpty);
    // The answers reach the card only if the member opens it.
    await _tap(t, key('turn88-open'));
    expect(site.did('pick'), hasLength(3));
    expect(site.open, isTrue);
    expect(key('card88'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('A stranger’s question is answered once and can be taken back', (
    t,
  ) async {
    final site = _Site()
      ..started = true
      ..news = {'asked': 1, 'told': 0, 'came': 1};
    await _start(t, site);
    expect(find.text('فيه غريب سألك سؤال ومستني ردّك'), findsOneWidget);
    await _tap(t, key('meet88-note'));
    expect(t.widget<ChoiceChip>(key('met88-came')).selected, isTrue);
    expect(find.text('سألك ومستني ردّك'), findsOneWidget);
    await _tap(t, key('met88-$_guest'));
    expect(find.text('قابلك وتوقّع ١ من ٣ · اتفقتوا في ١'), findsOneWidget);
    // One's own words, so there is nothing to report.
    expect(find.text('ليه؟ بكلامك'), findsWidgets);
    expect(key('why88-flag-0'), findsNothing);
    expect(t.widget<FilledButton>(key('asked88-send')).onPressed, isNull);
    await t.enterText(key('asked88-words'), '  حصلتلي قبل كده.  ');
    await t.pumpAndSettle();
    await _tap(t, key('asked88-send'));
    expect(site.did('reply').single['body'], 'حصلتلي قبل كده.');
    expect(key('answer88'), findsOneWidget);
    await _tap(t, key('asked88-edit'));
    await t.enterText(key('asked88-words'), 'حصلتلي مرتين.');
    await t.pumpAndSettle();
    await _tap(t, key('asked88-send'));
    expect(find.text('حصلتلي مرتين.'), findsOneWidget);
    await _tap(t, key('asked88-remove'));
    expect(site.did('reply').last['body'], isNull);
    expect(key('asked88-words'), findsOneWidget);
    // Contact details never leave the page.
    site.asked.clear();
    await t.enterText(key('asked88-words'), 'كلمني على 01012345678');
    await t.pumpAndSettle();
    await _tap(t, key('asked88-send'));
    expect(site.did('reply'), isEmpty);
    expect(key('asked88-words'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('Reported words go away for the reporter at once', (t) async {
    final site = _Site()
      ..started = true
      ..mine.addAll([0, 0, 0])
      ..guess.addAll([1, 1, 1])
      ..ask = {
        'round': 0,
        'kind': 0,
        'at': '2026-04-08T16:20:00Z',
        'answer': 'ردّ مؤذي',
        'answered': '2026-04-08T17:20:00Z',
      }
      ..news = {'asked': 0, 'told': 1, 'came': 0};
    await _start(t, site);
    expect(find.text('الغريب اللي سألته ردّ عليك'), findsOneWidget);
    await _tap(t, key('stranger88-known'));
    expect(find.text('ردّ مؤذي'), findsOneWidget);
    await _tap(t, key('answer88-flag'));
    await _tap(t, find.text('إلغاء'));
    expect(site.did('report'), isEmpty);
    await _tap(t, key('answer88-flag'));
    await _tap(t, key('report88-abuse'));
    expect(site.did('report').single, containsPair('part', 'answer'));
    expect(find.text('ردّ مؤذي'), findsNothing);
    await _tap(t, key('why88-flag-2'));
    await _tap(t, key('report88-privacy'));
    expect(site.did('report').last, containsPair('part', 2));
    expect(find.text('اللي في الصورة أهم.'), findsNothing);
    expect(find.text('يمكن عنده سبب.'), findsOneWidget);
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
    await _tap(t, key('nav-discover67'));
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
        expect(key('taste88'), findsNothing);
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

  testWidgets('A visitor tries the idea, joins, and finds the answers', (
    t,
  ) async {
    final site = _Site(signed: false);
    await _start(t, site);
    expect(key('live-signin'), findsOneWidget);
    await _tap(t, key('taste88-open'));
    expect(key('meet88-drawn'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await _round(t, 2, 1);
      await _tap(t, key('meet88-next'));
    }
    await _tap(t, key('meet88-join'));
    // Joining comes next, with nothing left to try above it.
    expect(key('taste88'), findsNothing);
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
        // Beside the people who came, as well as on the card.
        await _tap(t, key('meet88-note'));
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
    await _tap(t, key('nav-discover67'));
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
    await _tap(t, key('nav-discover67'));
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
    await _tap(t, key('nav-discover67'));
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
