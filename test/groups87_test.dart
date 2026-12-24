// The server's own rules are checked against its database in
// tool/groups87_test.cjs. This site keeps just enough to follow the pages.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

const _work = 'c8680551-52ca-4855-aaeb-f8425cb75501';
const _books = '3fd0e9f6-2e06-47ac-a04f-e5efb85190bb';
const _money = '5b1f2a30-94c5-4c1b-8d0e-7c0b7f7b6a11';
const _base = 'https://ghareeb-test.momomaabosh-a81.workers.dev/';

const _names = {
  'reader': 'ورق 150832',
  'writer': 'وتر 580741',
  'helper': 'أفق 690206',
  'waiter': 'موج 498982',
};

Json _face(String id) => {
  'id': id,
  'name': _names[id],
  'avatar': _names.keys.toList().indexOf(id) + 1,
  'created_at': '2026-03-01T07:00:00Z',
  'points': 0,
};

class _Room {
  _Room(this.id, this.name, this.about, {this.entry = 'open', this.rules});
  final String id;
  String name, about, entry;
  String? rules;
  bool stopped = false, muted = false, fresh = false;
  int version = 1, clock = 0;
  final roles = <String, String>{};
  final spoke = <String>{};
  final lines = <Json>[];
}

class _Site {
  final rooms = <_Room>[
    _Room(_work, 'أول شهر في شغل جديد', 'نحكي عن الأيام الأولى في الشغل.')
      ..roles.addAll({
        'writer': 'owner',
        'reader': 'member',
        'helper': 'helper',
      })
      ..fresh = true,
    _Room(
      _books,
      'كتاب أو فيلم',
      'ترشيحات وكلام عن اللي عجبنا.',
      rules: 'من غير حرق الأحداث.',
    )..roles.addAll({'writer': 'owner', 'helper': 'member'}),
    _Room(_money, 'مصاريف الشهر', 'أفكار بسيطة للتوفير.', entry: 'ask')
      ..roles.addAll({'writer': 'owner'}),
  ];
  final asked = <Json>[];
  String? refuse;
  Json news = {'fresh': 1, 'asked': 0};

  _Site() {
    say(_work, 'writer', 'أهلًا بيكم. أول يوم فضلت ساعة أدوّر على الباسورد.');
  }

  _Room room(String id) => rooms.firstWhere((r) => r.id == id);

  Json say(String id, String who, String body, [String? to, String? line]) {
    final r = room(id);
    r
      ..version += 1
      ..clock += 1;
    final said = {
      'id': line ?? 'line-${r.lines.length + 1}',
      'actor': who,
      'body': body,
      'at': DateTime.utc(2026, 4, 8, 16, r.clock).toIso8601String(),
      'order': r.clock,
      if (r.spoke.add(who)) 'opening': true,
      if (to != null)
        'reply': {
          for (final l in r.lines)
            if (l['id'] == to) ...{'actor': l['actor'], 'body': l['body']},
        },
    };
    r.lines.add(said);
    return said;
  }

  Json card(_Room r) {
    final role = r.roles['reader'];
    final inside = const {'owner', 'helper', 'member'};
    final waits = r.roles.values.where((v) => v == 'asked').length;
    return {
      'id': r.id,
      'name': r.name,
      'about': r.about,
      if (r.rules != null) 'rules': r.rules,
      'topic': 'life',
      'mark': 1,
      'entry': r.entry,
      'people': r.roles.values.where(inside.contains).length,
      'most': 200,
      'at': '2026-04-08T16:20:00Z',
      'quiet': r.lines.isEmpty,
      'owner': _face(r.roles.entries.firstWhere((e) => e.value == 'owner').key),
      if (role != null) 'role': role,
      if (r.stopped) 'stopped': true,
      if (r.fresh && inside.contains(role)) 'fresh': true,
      if (r.muted) 'muted': true,
      if (inside.contains(role) && !r.spoke.contains('reader'))
        'newcomer': true,
      if (role == 'owner' && waits > 0) 'asked': waits,
    };
  }

  List<Json> people(_Room r) => [
    for (final e in r.roles.entries) {..._face(e.key), 'role': e.value},
  ];

  Json groups(Json q) {
    final r = q['room'] == null || q['op'] == 'create'
        ? null
        : room(q['room'] as String);
    Json shown() => {'group': card(r!)};
    switch (q['op']) {
      case 'home' || 'find':
        final words = q['text'] as String?;
        return {
          if (q['op'] == 'home')
            'mine': [
              for (final x in rooms)
                if (x.roles.containsKey('reader')) card(x),
            ],
          'found': [
            for (final x in rooms)
              if (!x.roles.containsKey('reader') &&
                  (q['topic'] ?? 'life') == 'life' &&
                  (words == null || x.name.contains(words)))
                card(x),
          ],
          'next': null,
        };
      case 'card':
        return shown();
      case 'create':
        final made = _Room(
          q['room'] as String,
          q['name'] as String,
          q['about'] as String,
          entry: q['entry'] as String,
          rules: q['rules'] as String?,
        )..roles['reader'] = 'owner';
        rooms.add(made);
        return {'group': card(made)};
      case 'edit':
        r!
          ..name = q['name'] as String
          ..about = q['about'] as String
          ..rules = q['rules'] as String?;
        return shown();
      case 'join':
        r!.roles['reader'] = r.entry == 'open' ? 'member' : 'asked';
        return shown();
      case 'leave' || 'end':
        r!.roles.remove('reader');
        if (q['op'] == 'end') rooms.remove(r);
        return {};
      case 'send':
        r!;
        say(
          r.id,
          'reader',
          q['body'] as String,
          q['reply'] as String?,
          q['id'] as String,
        );
        return {};
      case 'remove' || 'report':
        r!.lines.removeWhere(
          (l) => l['id'] == (q['id'] == null ? '' : q['line'] ?? q['id']),
        );
        r.version += 1;
        return {};
      case 'read':
        r!.fresh = false;
        final since = q['since'] as int?;
        if (since == r.version) return {'same': true};
        final after = q['after'] as int? ?? 0;
        final lines = [
          for (final l in r.lines)
            if (since == null || (l['order'] as int) > after) l,
        ];
        return {
          ...shown(),
          'version': r.version,
          'until': r.clock,
          'lines': lines,
          'faces': [for (final id in r.roles.keys) _face(id)],
          if (since != null) 'added': true else 'before': null,
        };
      case 'people':
        return {...shown(), 'people': people(r!)};
      case 'person':
        final who = q['member'] as String;
        switch (q['act']) {
          case 'accept' || 'member':
            r!.roles[who] = 'member';
          case 'refuse' || 'return':
            r!.roles.remove(who);
          case 'owner':
            r!.roles
              ..['reader'] = 'helper'
              ..[who] = 'owner';
          case final String next:
            r!.roles[who] = next;
        }
        return {...shown(), 'people': people(r!)};
      case 'quiet':
        r!.muted = q['enabled'] as bool;
        return shown();
    }
    throw StateError('Unexpected ${q['op']}');
  }

  Iterable<Json> did(String op) => asked.where((q) => q['op'] == op);

  Future<http.Response> handle(http.Request request) async {
    http.Response json(Object value, [int status = 200]) =>
        http.Response.bytes(utf8.encode(jsonEncode(value)), status);
    if (request.url.path == '/api/groups') {
      final q = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      expect(q['viewer'], 'reader');
      asked.add(q);
      if (refuse case final code?) {
        refuse = null;
        return json({'error': code}, 409);
      }
      return json({'ok': true, ...groups(q)});
    }
    if (request.url.path == '/api/direct') {
      return json({'viewer': 'reader', 'conversations': <Object>[]});
    }
    if (request.method == 'POST') return json({'ok': true});
    return json({
      'signedIn': true,
      'post_intents': true,
      'extended72': true,
      'me': _face('reader'),
      'members': [_face('writer')],
      'following': ['writer'],
      'mutual': ['writer'],
      'hasUnreadDirect': false,
      'posts': <Object>[],
      'rooms': news,
      'ties67': {
        'rooms': [
          {
            'id': 'sealed-1',
            'kind': 'room',
            'actor': 'reader',
            'text': 'أصحاب الجامعة',
            'mode': 'group',
            'members': ['reader', 'writer'],
            'created_at': '2026-04-08T16:00:00Z',
          },
        ],
      },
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
      ],
      child: const LiveNetwork(),
    ),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

/// Looks down the page, then back up it.
Future<void> _see(WidgetTester t, Finder f) async {
  final page = find.byType(Scrollable).hitTestable();
  for (final step in const [-120.0, 120.0]) {
    for (var i = 0; i < 40 && f.hitTestable().evaluate().isEmpty; i++) {
      // The margin holds nothing else that could take the gesture.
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

Future<void> _groups(WidgetTester t) async {
  await _tap(t, key('live-tab-3'));
  await _tap(t, key('groups87-door'));
  expect(key('groups87'), findsOneWidget);
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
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
    testWidgets(
      'Every group page fits ${size.width}×${size.height} at $scale',
      (t) async {
        final site = _Site()
          ..room(_work).roles.addAll({
            'reader': 'owner',
            'writer': 'member',
            'waiter': 'asked',
          });
        await _start(t, site, size: size, scale: scale);
        await _groups(t);
        // Both kinds stand in one list, and only the sealed one says so.
        await _tap(t, key('group87-$_books'));
        expect(key('group-join87'), findsOneWidget);
        expect(find.text('من غير حرق الأحداث.'), findsOneWidget);
        Navigator.of(t.element(key('group-join87'))).pop();
        await t.pumpAndSettle();
        await _tap(t, key('groups87-new'));
        expect(key('form87'), findsOneWidget);
        await _tap(t, key('form87-save'));
        Navigator.of(t.element(key('form87'))).pop();
        await t.pumpAndSettle();
        await _see(t, key('group87-mine-$_work'));
        await _tap(t, key('group87-mine-$_work'));
        expect(key('room87'), findsOneWidget);
        expect(key('write87').hitTestable(), findsOneWidget);
        await _tap(t, key('room-info87'));
        expect(key('info87'), findsOneWidget);
        await _tap(t, key('accept87-waiter'));
        expect(site.room(_work).roles['waiter'], 'member');
        await _tap(t, key('info87-leave'));
        expect(key('leave87-sure').hitTestable(), findsOneWidget);
        await _finish(t);
      },
    );
  }

  testWidgets('A member makes a group and starts talking in it', (t) async {
    final site = _Site();
    await _start(t, site);
    await _groups(t);
    await _tap(t, key('groups87-new'));
    // Nothing is sent without a name and a line that says what it is for.
    await _tap(t, key('form87-save'));
    expect(site.did('create'), isEmpty);
    await _see(t, key('form87-name'));
    expect(find.text('اكتب اسم من ٣ حروف أو أكتر.'), findsOneWidget);
    await _tap(t, key('form87-ask'));
    await t.enterText(key('form87-name'), 'مشاوير آخر الأسبوع');
    await t.enterText(key('form87-about'), 'أفكار لمشاوير قريبة ورخيصة.');
    await _tap(t, key('form87-topic-relations'));
    await _tap(t, key('form87-save'));
    final made = site.did('create').single;
    expect(made['name'], 'مشاوير آخر الأسبوع');
    expect(made['entry'], 'ask');
    expect(made['topic'], 'relations');
    // The empty group opens at once, with somewhere to write.
    expect(key('room87'), findsOneWidget);
    expect(
      find.text('اكتب أول رسالة، عشان اللي يدخل يلاقي كلام.'),
      findsOneWidget,
    );
    await t.enterText(key('write87'), 'أهلًا بأول واحد يدخل.');
    await _tap(t, key('send87'));
    expect(site.did('send').single['body'], 'أهلًا بأول واحد يدخل.');
    expect(find.text('أهلًا بأول واحد يدخل.'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('An idea fills the form and stays editable', (t) async {
    final site = _Site();
    await _start(t, site);
    await _groups(t);
    await _tap(t, key('groups87-new'));
    await _tap(t, key('form87-idea-0'));
    expect(
      t.widget<TextField>(key('form87-name')).controller!.text,
      'أول شهر في شغل جديد',
    );
    await t.enterText(key('form87-name'), 'شغل من البيت');
    // A refused request keeps every word and says why.
    site.refuse = 'gh_room_limit';
    await _tap(t, key('form87-save'));
    expect(key('form87'), findsOneWidget);
    expect(site.did('create'), hasLength(1));
    await _tap(t, key('form87-save'));
    final [first, second] = site.did('create').toList();
    expect(second['name'], 'شغل من البيت');
    // The second attempt is the same group, not another one.
    expect(second['room'], first['room']);
    await _finish(t);
  });

  testWidgets('Any member finds a group, reads its rules and joins', (t) async {
    final site = _Site();
    await _start(t, site);
    await _groups(t);
    await _see(t, key('groups87-search'));
    await t.enterText(key('groups87-search'), 'فيلم');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(site.did('find').last['text'], 'فيلم');
    expect(key('group87-$_money'), findsNothing);
    await _tap(t, key('group87-$_books'));
    expect(key('rules87'), findsOneWidget);
    expect(find.text('اختلف مع الفكرة، مش مع الشخص.'), findsOneWidget);
    // Nobody joins by looking.
    expect(site.did('join'), isEmpty);
    await _tap(t, key('group-join87'));
    expect(site.did('join').single['room'], _books);
    expect(key('room87'), findsOneWidget);
    // The rules stay above the first message, and leave with it.
    expect(key('rules-line87'), findsOneWidget);
    await t.enterText(key('write87'), 'شفت فيلم حلو امبارح.');
    await _tap(t, key('send87'));
    expect(key('rules-line87'), findsNothing);
    await _finish(t);
  });

  testWidgets('A group with approval waits, and the request can be undone', (
    t,
  ) async {
    final site = _Site();
    await _start(t, site);
    await _groups(t);
    await _tap(t, key('group87-$_money'));
    expect(find.text('اطلب الدخول'), findsOneWidget);
    await _tap(t, key('group-join87'));
    expect(site.room(_money).roles['reader'], 'asked');
    expect(key('room87'), findsNothing);
    expect(key('group-waits87'), findsOneWidget);
    await _tap(t, key('group-cancel87'));
    expect(site.did('leave').single['room'], _money);
    expect(site.room(_money).roles.containsKey('reader'), isFalse);
    await _finish(t);
  });

  testWidgets('Answers, new words, removal and reports in a group', (t) async {
    final site = _Site();
    for (var i = 0; i < 16; i++) {
      site.say(_work, i.isEven ? 'writer' : 'helper', 'سطر رقم $i من الكلام.');
    }
    await _start(t, site);
    await _groups(t);
    await _tap(t, key('group87-mine-$_work'));
    // The first words of a member are marked, so somebody answers them.
    await _see(t, find.text('أول رسالة هنا'));
    await t.pumpAndSettle();
    // Reading above, new words wait below instead of moving the page.
    site.say(_work, 'writer', 'رسالة وصلت وإنت بتقرا فوق.');
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(find.text('رسالة وصلت وإنت بتقرا فوق.'), findsNothing);
    await _tap(t, key('new87'));
    expect(find.text('رسالة وصلت وإنت بتقرا فوق.'), findsOneWidget);
    // Words typed before choosing an answer stay in the field.
    await t.enterText(key('write87'), 'وأنا كمان حصل لي كده.');
    await _tap(t, key('answer87-line-18'));
    expect(
      t.widget<TextField>(key('write87')).controller!.text,
      'وأنا كمان حصل لي كده.',
    );
    await _tap(t, key('send87'));
    final sent = site.did('send').single;
    expect(sent['reply'], 'line-18');
    // Own words can be taken back.
    await _tap(t, key('more87-${sent['id']}'));
    expect(key('flag87-${sent['id']}'), findsNothing);
    await _tap(t, key('remove87-${sent['id']}'));
    await _tap(t, find.text('حذف').last);
    expect(site.did('remove').single['id'], sent['id']);
    // Another member's words can only be reported by a plain member.
    await _tap(t, key('more87-line-18'));
    expect(key('remove87-line-18'), findsNothing);
    await _tap(t, key('flag87-line-18'));
    expect(site.did('report'), isEmpty);
    await _tap(t, key('report87-abuse'));
    final report = site.did('report').single;
    expect(report['line'], 'line-18');
    // Only the number is sent. The server reads its own copy of the words.
    expect(jsonEncode(report), isNot(contains('رسالة وصلت')));
    expect(find.text('رسالة وصلت وإنت بتقرا فوق.'), findsNothing);
    await _finish(t);
  });

  testWidgets('A refused message keeps its words and its number', (t) async {
    final site = _Site();
    await _start(t, site);
    await _groups(t);
    await _tap(t, key('group87-mine-$_work'));
    await t.enterText(key('write87'), 'كلام مهم ما يضيعش.');
    site.refuse = 'gh_unavailable';
    await _tap(t, key('send87'));
    expect(find.text('كلام مهم ما يضيعش.'), findsOneWidget);
    expect(site.room(_work).lines, hasLength(1));
    // The reason stands above the field, so sending again is one press.
    expect(key('trouble87'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await _tap(t, key('send87'));
    final [first, second] = site.did('send').toList();
    expect(second['id'], first['id']);
    expect(site.room(_work).lines, hasLength(2));
    expect(key('trouble87'), findsNothing);
    await _finish(t);
  });

  testWidgets('The owner accepts, picks a helper, removes and hands over', (
    t,
  ) async {
    final site = _Site()
      ..room(_work).roles.clear()
      ..room(
        _work,
      ).roles.addAll({'reader': 'owner', 'writer': 'member', 'waiter': 'asked'})
      ..news = {'fresh': 0, 'asked': 1};
    await _start(t, site);
    await _tap(t, key('live-tab-3'));
    expect(find.textContaining('طلبات دخول مستنياك'), findsOneWidget);
    await _tap(t, key('groups87-door'));
    await _tap(t, key('group87-mine-$_work'));
    await _tap(t, key('room-asked87'));
    await _tap(t, key('accept87-waiter'));
    expect(key('accept87-waiter'), findsNothing);
    await _tap(t, key('steps87-writer'));
    await _tap(t, key('step87-helper'));
    expect(site.room(_work).roles['writer'], 'helper');
    await _tap(t, key('steps87-waiter'));
    await _tap(t, key('step87-out'));
    // Removing somebody is asked about first.
    expect(site.room(_work).roles['waiter'], 'member');
    await _tap(t, find.text('إخراج').last);
    expect(site.room(_work).roles['waiter'], 'out');
    await _see(t, key('info87-quiet'));
    await _tap(t, key('info87-quiet'));
    expect(site.room(_work).muted, isTrue);
    await _tap(t, key('info87-leave'));
    expect(
      find.text('المجموعة هتكمل، وهيديرها مساعد أو أقدم عضو فيها.'),
      findsOneWidget,
    );
    await _tap(t, key('leave87-wipe'));
    await _tap(t, key('leave87-sure'));
    expect(site.did('leave').single['wipe'], isTrue);
    // Leaving closes the conversation too.
    expect(key('room87'), findsNothing);
    expect(key('groups87'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('A plain member sees no tools, and a stopped group is closed', (
    t,
  ) async {
    final site = _Site()..room(_work).stopped = true;
    await _start(t, site);
    await _groups(t);
    expect(find.text('متوقفة من إدارة غريب'), findsOneWidget);
    await _tap(t, key('group87-mine-$_work'));
    expect(key('room-stopped87'), findsOneWidget);
    expect(key('write87'), findsNothing);
    expect(key('answer87-line-1'), findsNothing);
    await _tap(t, key('room-info87'));
    for (final hidden in [
      'info87-edit',
      'info87-end',
      'steps87-helper',
      'steps87-writer',
    ]) {
      expect(key(hidden), findsNothing, reason: hidden);
    }
    await _finish(t);
  });

  testWidgets('A shared link opens the group to join, and only a group', (
    t,
  ) async {
    expect(groupFocus87(Uri.parse('$_base?group=$_books')), _books);
    for (final link in [
      _base,
      '$_base?group=books',
      '$_base?group=$_books&group=$_money',
      '$_base?group=$_books&post=$_money',
      '$_base?group=$_books#guess=abc',
    ]) {
      expect(groupFocus87(Uri.parse(link)), isNull, reason: link);
    }
    final site = _Site();
    await _start(t, site, link: '$_base?group=$_books');
    expect(site.did('card').single['room'], _books);
    expect(key('group-join87'), findsOneWidget);
    expect(site.did('join'), isEmpty);
    await _finish(t);
  });

  testWidgets('A link to a group already joined opens its words', (t) async {
    final site = _Site();
    await _start(t, site, link: '$_base?group=$_work');
    expect(key('room87'), findsOneWidget);
    expect(find.textContaining('أول يوم فضلت ساعة'), findsOneWidget);
    await _finish(t);
  });
}
