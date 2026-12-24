// Transport and vault stand-ins only. The production vault and server check the
// same keys in tool/reported84_test.cjs and in the two-member browser journey.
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

const _ticket = 'ab82fe99-10a8-4b86-9983-7ba279ebf5b3';

Json _person(String id, String name) => {
  'id': id,
  'name': name,
  'avatar': 1,
  'created_at': '2026-03-01T07:00:00Z',
  'points': 0,
};

class _Site {
  _Site({this.count = 12, this.reviewer = false, this.what});
  final int count;
  final bool reviewer;

  /// 'line' or 'group' when the open report came from an open group.
  final String? what;
  final reports = <Json>[];
  final revealed = <String>[];
  int open = 1;

  late final messages = [
    for (var i = count - 1; i >= 0; i--)
      {
        'id': 'm$i',
        'mine': i.isEven,
        'createdAt': DateTime.utc(2026, 4, 8, 16, i).toIso8601String(),
        'unread': false,
        'box': base64Encode(utf8.encode('كلام رقم $i')),
      },
  ];

  http.Response json(Object value) =>
      http.Response.bytes(utf8.encode(jsonEncode(value)), 200);

  String get _scope => switch (what) {
    null => 'direct',
    'why' || 'answer' => 'meet',
    _ => 'room',
  };

  Future<http.Response> handle(http.Request request) async {
    if (request.url.path == '/api/direct') {
      if (request.method == 'POST') return json({'ok': true});
      if (request.headers['X-Ghareeb-Peer'] == null) {
        return json({
          'viewer': 'reader',
          'conversations': [
            {
              'member': 'writer',
              'lastAt': '2026-04-08T16:08:00Z',
              'unread': false,
            },
          ],
        });
      }
      return json({
        'viewer': 'reader',
        'member': 'writer',
        'channel': 'channel',
        'pub': 'peer',
        'messages': messages,
        'before': null,
      });
    }
    if (request.method == 'POST') {
      final data = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      switch (data['task']) {
        case 'list':
          return json({
            'ok': true,
            'staffed': true,
            'items': [
              if (reviewer && open > 0)
                {
                  'id': _ticket,
                  'scope': _scope,
                  'reason': 'abuse',
                  'closed': false,
                  'at': '2026-04-08T16:20:00Z',
                },
            ],
          });
        case 'read':
          return json({
            'ok': true,
            'scope': _scope,
            if (what != null) 'what': what,
            if (_scope == 'room') 'room': 'كتاب أو فيلم',
            'reason': 'abuse',
            'closed': false,
            'thread': [
              for (final (who, text) in [
                ('reporter', 'لو سمحت كفاية'),
                ('reported', null),
                (1, 'اهدوا يا جماعة'),
                ('reported', 'مش هسيبك'),
              ])
                {
                  'who': who,
                  'at': '2026-04-08T16:20:00Z',
                  if (text == null) 'missing': true else 'text': text,
                  if (text == 'مش هسيبك') 'hit': true,
                },
            ],
          });
        case 'create':
          reports.add(data);
        case 'resolve':
          reports.add(data);
          open = 0;
      }
      return json({'ok': true, 'staffed': true});
    }
    return json({
      'signedIn': true,
      'post_intents': true,
      'extended72': true,
      'me': _person('reader', 'ورق 150832'),
      'members': [_person('writer', 'وتر 580741')],
      'following': ['writer'],
      'mutual': ['writer'],
      'hasUnreadDirect': false,
      'posts': <Object>[],
      'safety67': {
        'admin': reviewer,
        if (reviewer) 'help84': open,
        'cases': <Json>[],
        'queue': <Json>[],
      },
    });
  }

  Future<Json> vault(Json input) async {
    switch (input['op']) {
      case 'open':
        return {'body': utf8.decode(base64Decode(input['box'] as String))};
      case 'reveal':
        final id = input['id'] as String;
        final mine = int.parse(id.substring(1)).isEven;
        // A key belongs to one direction of one message.
        expect(input['sender'], mine ? 'reader' : 'writer');
        expect(input['recipient'], mine ? 'writer' : 'reader');
        expect(input['channel'], 'channel');
        revealed.add(id);
        return {'key': 'key-$id'};
    }
    throw StateError('Unexpected command');
  }
}

Future<void> _start(
  WidgetTester t,
  _Site site,
  Size size, [
  double scale = 1,
]) async {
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
        liveVaultProvider.overrideWithValue(site.vault),
      ],
      child: const LiveNetwork(),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, Finder f) async {
  if (f.hitTestable().evaluate().isEmpty) {
    await t.scrollUntilVisible(
      f,
      140,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await t.pumpAndSettle();
  }
  await t.tap(f);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> _report(WidgetTester t, String message) async {
  await t.tap(key('live-tab-3'));
  await t.pumpAndSettle();
  await _tap(t, key('live-direct-writer'));
  final flag = find.descendant(
    of: key('live-message-$message'),
    matching: find.byTooltip('إبلاغ عن الرسالة'),
  );
  await t.ensureVisible(flag);
  await t.pumpAndSettle();
  await t.tap(flag);
  await t.pumpAndSettle();
  expect(key('help75'), findsOneWidget);
  expect(t.takeException(), isNull);
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(loadReviewFonts);

  for (final (size, scale) in const [
    (Size(320, 640), 1.35),
    (Size(390, 844), 1.0),
    (Size(1280, 900), 1.0),
  ]) {
    testWidgets('A reporter sees exactly what is shared at ${size.width}', (
      t,
    ) async {
      final site = _Site();
      await _start(t, site, size, scale);
      await _report(t, 'm11');
      // The words are on the page before anything is sent or unlocked.
      await t.scrollUntilVisible(
        key('transcript84-5'),
        140,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      expect(key('transcript84-5'), findsOneWidget);
      expect(key('transcript84-6'), findsNothing);
      expect(find.text('الرسالة المُبلّغ عنها'), findsOneWidget);
      expect(site.revealed, isEmpty);
      await _tap(t, key('help75-send'));
      final sent = site.reports.single;
      expect(sent['message'], 'm11');
      expect(sent['disclose'], isTrue);
      expect((sent['thread'] as List).cast<Json>(), [
        for (var i = 6; i <= 11; i++) {'id': 'm$i', 'key': 'key-m$i'},
      ]);
      expect(jsonEncode(sent), isNot(contains('كلام رقم')));
      await _finish(t);
    });
  }

  testWidgets('Fewer, more or no messages follow the choice', (t) async {
    final site = _Site();
    await _start(t, site, const Size(390, 844));
    await _report(t, 'm9');
    await _tap(t, key('help84-share-10'));
    // Later messages are never offered.
    expect(find.text('كلام رقم 0'), findsWidgets);
    expect(
      find.descendant(
        of: key('transcript84'),
        matching: find.text('كلام رقم 10'),
      ),
      findsNothing,
    );
    await t.ensureVisible(key('help84-share-1'));
    await _tap(t, key('help84-share-1'));
    expect(key('transcript84-1'), findsNothing);
    await _tap(t, key('help84-share-0'));
    expect(key('transcript84'), findsNothing);
    await _tap(t, key('help75-send'));
    expect(site.reports.single.containsKey('thread'), isFalse);
    expect(site.reports.single.containsKey('disclose'), isFalse);
    expect(site.revealed, isEmpty);
    await _finish(t);
  });

  testWidgets('The first message of a conversation offers no context', (
    t,
  ) async {
    final site = _Site(count: 2);
    await _start(t, site, const Size(390, 844));
    await _report(t, 'm1');
    expect(key('help84-share-2'), findsOneWidget);
    expect(key('help84-share-1'), findsOneWidget);
    expect(key('help84-share-0'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(7));
    await _finish(t);
  });

  testWidgets('A reviewer is marked, reads the conversation and closes it', (
    t,
  ) async {
    final site = _Site(reviewer: true);
    await _start(t, site, const Size(390, 844));
    await t.tap(key('live-tab-4'));
    await t.pumpAndSettle();
    await _tap(t, key('account-safety67'));
    expect(
      find.descendant(of: key('manage75-help'), matching: find.text('1')),
      findsOneWidget,
    );
    await _tap(t, key('manage75-help'));
    await _tap(t, key('help75-queue-true'));
    await _tap(t, key('help75-item-$_ticket'));
    for (final text in [
      'صاحب البلاغ',
      'عضو تاني 1',
      'مش هسيبك',
      'رسالة صاحب البلاغ ما شاركهاش.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // Only the reporter can take the words back.
    expect(key('help84-revoke'), findsNothing);
    await t.scrollUntilVisible(
      key('help75-text'),
      140,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await t.enterText(key('help75-text'), 'اتراجع البلاغ. شكرًا.');
    await t.pumpAndSettle();
    await _tap(t, find.text('ردّ واقفل البلاغ'));
    expect(site.reports.single['answer'], 'اتراجع البلاغ. شكرًا.');
    // Nobody is stopped unless the reviewer says so.
    expect(site.reports.single.containsKey('suspend'), isFalse);
    expect(find.text('مش هسيبك'), findsNothing);
    await _finish(t);
  });

  testWidgets('A reviewer stops the reported account for a chosen time', (
    t,
  ) async {
    final site = _Site(reviewer: true);
    await _start(t, site, const Size(390, 844));
    await t.tap(key('live-tab-4'));
    await t.pumpAndSettle();
    await _tap(t, key('account-safety67'));
    await _tap(t, key('manage75-help'));
    await _tap(t, key('help75-queue-true'));
    await _tap(t, key('help75-item-$_ticket'));
    await t.scrollUntilVisible(
      key('help75-text'),
      140,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await t.enterText(key('help75-text'), 'شكرًا، وقفنا الحساب.');
    await t.pumpAndSettle();
    await _tap(t, key('suspend86-168'));
    expect(find.textContaining('مش هيقدر ينشر'), findsOneWidget);
    await _tap(t, find.text('ردّ واقفل البلاغ'));
    expect(site.reports.single['suspend'], 168);
    await _finish(t);
  });

  for (final (what, from) in const [
    ('line', 'بلاغ من مجموعة مفتوحة'),
    ('group', 'بلاغ من مجموعة مفتوحة'),
    ('why', 'بلاغ من لقاء غريب'),
    ('answer', 'بلاغ من لقاء غريب'),
  ]) {
    testWidgets('A reported $what is removed only if the reviewer says so', (
      t,
    ) async {
      final site = _Site(reviewer: true, what: what);
      await _start(t, site, const Size(390, 844));
      await t.tap(key('live-tab-4'));
      await t.pumpAndSettle();
      await _tap(t, key('account-safety67'));
      await _tap(t, key('manage75-help'));
      await _tap(t, key('help75-queue-true'));
      expect(find.textContaining(from), findsOneWidget);
      await _tap(t, key('help75-item-$_ticket'));
      expect(
        find.text('المجموعة: كتاب أو فيلم'),
        site._scope == 'room' ? findsOneWidget : findsNothing,
      );
      await t.scrollUntilVisible(
        key('help75-text'),
        140,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      await t.enterText(key('help75-text'), 'شكرًا، اتراجع البلاغ.');
      await t.pumpAndSettle();
      // Nothing is removed unless the reviewer chooses it.
      expect(t.widget<CheckboxListTile>(key('help87-remove')).value, isFalse);
      await _tap(t, key('help87-remove'));
      await _tap(t, find.text('ردّ واقفل البلاغ'));
      expect(site.reports.single['remove'], isTrue);
      await _finish(t);
    });
  }
}
