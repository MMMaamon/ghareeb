import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

Matcher _error(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

List<Json> _messages(Json result) => (result['messages'] as List).cast<Json>();

Future<void> _tap(WidgetTester t, String id) async {
  final target = key(id);
  expect(target, findsOneWidget, reason: id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .5);
    await t.pumpAndSettle();
  }
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  late LocalWorld w;
  late String a, b, c, channel;
  setUp(() {
    w = LocalWorld.seeded()..clock = DateTime.utc(2030, 1, 1);
    a = w.examples[0];
    b = w.examples[1];
    c = w.examples[2];
    w.publicKeys.addAll({a: 'pub1', b: 'pub2', c: 'pub3'});
    w.useExample(a);
    channel = w.direct(b)['channel'] as String;
  });

  Json read(String actor, String peer) {
    w.useExample(actor);
    return w.direct(peer);
  }

  void write(String actor, String peer, String op, Json request) {
    w.useExample(actor);
    w.direct(
      peer,
      write: {
        'viewer': actor,
        'member': peer,
        'op': op,
        'channel': channel,
        ...request,
      },
    );
  }

  String send(String actor, String peer, {String? reply, String? id}) {
    final msg = id ?? w.uuid();
    write(actor, peer, 'send', {
      'id': msg,
      'box': 'a4' * 64,
      if (reply != null) 'replyTo': reply,
    });
    return msg;
  }

  test(
    'Private reply uses a visible exact reference, not a copy, after restore and withdrawal',
    () {
      final first = send(a, b);
      final second = send(b, a, reply: first);
      send(b, a, reply: first, id: second);
      expect(w.messages, hasLength(2));
      expect(() => send(b, a, id: second), _error('gh_invalid'));
      expect(w.messages.last['replyTo'], first);
      expect(w.messages.last.containsKey('body'), isFalse);
      w = LocalWorld.decode(w.encode());
      final linked = _messages(read(a, b)).first['reply'] as Json;
      expect(linked['id'], first);
      expect(linked['mine'], isTrue);
      expect(linked.containsKey('box'), isFalse);
      expect(
        _messages(w.direct(b, before: linked['before'] as int)).first['id'],
        first,
      );
      write(a, b, 'withdraw', {'id': first});
      expect(_messages(read(b, a)).single.containsKey('reply'), isFalse);
      expect(() => send(b, a, reply: first), _error('gh_missing'));
    },
  );

  test(
    'Care is private, recipient-only, removable, and scoped to the current pair',
    () {
      final id = send(a, b);
      void react(String actor, String peer, String? value) =>
          write(actor, peer, 'care', {'id': id, 'care': value});
      expect(() => react(a, b, 'withYou'), _error('gh_missing'));
      expect(() => react(b, a, 'free text'), _error('gh_invalid'));
      react(b, a, 'withYou');
      react(b, a, 'withYou');
      expect(_messages(read(a, b)).single['care'], 'withYou');
      expect(jsonEncode(w.direct(null)), isNot(contains('withYou')));
      expect(jsonEncode(w.feed()), isNot(contains('withYou')));
      react(b, a, 'heard');
      expect(_messages(read(a, b)).single['care'], 'heard');
      react(b, a, null);
      expect(_messages(read(a, b)).single.containsKey('care'), isFalse);
      write(b, a, 'report', {'id': id, 'reason': 'spam'});
      expect(() => react(b, a, 'withYou'), _error('gh_missing'));
      expect(() => send(b, a, reply: id), _error('gh_missing'));
      expect(_messages(read(a, b)), hasLength(1));
    },
  );

  test(
    'Pause is effective in both directions, expires, and cannot be cancelled by the other viewer',
    () {
      final id = send(a, b);
      write(a, b, 'pause', {'enabled': true});
      write(b, a, 'pause', {'enabled': false});
      w.clock = w.clock!.add(const Duration(minutes: 59));
      write(a, b, 'pause', {'enabled': true});
      expect(read(b, a)['pausedByMe'], isFalse);
      expect(read(b, a)['paused'], isTrue);
      expect(() => send(a, b), _error('gh_dm_pause'));
      expect(() => send(b, a), _error('gh_dm_pause'));
      expect(
        () => write(b, a, 'care', {'id': id, 'care': 'heard'}),
        _error('gh_dm_pause'),
      );
      w.clock = w.clock!.add(const Duration(minutes: 2));
      expect(read(b, a)['paused'], isFalse);
      send(b, a);
      expect(w.messages, hasLength(2));
    },
  );

  test(
    'Reading privately clears unread without a retroactive receipt or metadata in feed',
    () {
      final id = send(a, b);
      write(b, a, 'receipts', {'enabled': false});
      write(b, a, 'seen', {'id': id});
      expect(w.hasUnread(b), isFalse);
      expect(_messages(read(a, b)).single['seen'], isFalse);
      expect(jsonEncode(w.feed()), isNot(contains('privateReads')));
      w = LocalWorld.decode(w.encode());
      expect(read(b, a)['receipts'], isFalse);
      write(b, a, 'receipts', {'enabled': true});
      expect(_messages(read(a, b)).single['seen'], isFalse);
      final next = send(a, b);
      write(b, a, 'seen', {'id': next});
      expect(_messages(read(a, b)).first['seen'], isTrue);
    },
  );

  test(
    'A third contact or a new channel cannot reference previous messages',
    () {
      final id = send(a, b);
      void follow(String from, String to, bool enabled) {
        w.useExample(from);
        w.socialAction({'op': 'follow', 'member': to, 'enabled': enabled});
      }

      follow(a, c, true);
      follow(c, a, true);
      final next = read(a, c)['channel'] as String;
      expect(
        () => write(c, a, 'send', {
          'id': w.uuid(),
          'box': 'bb' * 62,
          'replyTo': id,
          'channel': next,
        }),
        _error('gh_missing'),
      );
      follow(a, b, false);
      follow(a, b, true);
      expect(
        () => write(a, b, 'pause', {'enabled': true}),
        _error('gh_forbidden'),
      );
      expect(
        () => write(b, a, 'care', {'id': id, 'care': 'heard'}),
        _error('gh_forbidden'),
      );
      expect(read(a, b)['paused'], isFalse);
      channel = read(a, b)['channel'] as String;
      expect(() => send(b, a, reply: id), _error('gh_missing'));
    },
  );

  testWidgets(
    'Mobile private conversation reacts, replies, hides receipts and resumes after a break',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final id = send(b, a);
      w.useExample(a);
      w.exampleSessions.addAll({a: 'local1', b: 'local2'});
      const message = 'بحب أسمعك للآخر.';
      const response = 'شكرًا إنك اديتني وقت.';
      await t.pumpWidget(
        LocalPlayground(
          temporary: true,
          world: w,
          vault: (data) async => switch (data['op']) {
            'open' => {'body': data['id'] == id ? message : response},
            'seal' => {'box': '9a' * 64},
            _ => throw StateError('unexpected fixture operation'),
          },
        ),
      );
      await t.pumpAndSettle();
      await _tap(t, 'live-tab-3');
      expect(key('chat-groups'), findsOneWidget);
      await _tap(t, 'live-direct-$b');
      await _tap(t, 'chat-react-$id');
      await _tap(t, 'chat-feel-withYou');
      expect(key('chat-reaction-$id'), findsOneWidget);
      await _tap(t, 'chat-reply-$id');
      expect(key('chat-replying'), findsOneWidget);
      await t.enterText(key('live-chat-body'), response);
      await _tap(t, 'live-chat-send');
      expect(w.messages.last['replyTo'], id);
      expect(key('chat-reference-$id'), findsOneWidget);
      expect(w.encode(), isNot(contains(response)));
      expect(w.encode(), isNot(contains(message)));
      await _tap(t, 'chat-privacy');
      await _tap(t, 'chat-receipts');
      expect(w.direct(b)['receipts'], isFalse);
      await _tap(t, 'chat-privacy');
      await _tap(t, 'chat-pause');
      expect(key('live-chat-body'), findsNothing);
      await _tap(t, 'chat-privacy');
      await _tap(t, 'chat-pause');
      expect(key('live-chat-body'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
