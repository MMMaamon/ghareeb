import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

Map<String, Object> _member(String id, String alias, int avatar) => {
  'id': id,
  'name': alias,
  'avatar': avatar,
  'created_at': '2026-03-01T07:00:00Z',
  'points': 0,
};

const _story = 'كلمت صاحبي بعد الخلاف. المرة دي سمعته للآخر.';
const _reply = 'إيه اللي اتغيّر لما سيبته يكمّل؟';
const _last = 'فهمت إنه كان محتاج اعتذار. اعتذرت له واتصالحنا.';
const _draft = 'جميل إنك رجعت له وسألته.';
const _peer = 'وتر 580741';

Map<String, Object> _message(
  String id,
  String body,
  int minute, {
  bool mine = false,
  bool unread = false,
  bool? seen,
}) => {
  'id': id,
  'mine': mine,
  'body': body,
  'createdAt': DateTime.utc(2026, 4, 8, 16, minute).toIso8601String(),
  'unread': unread,
  if (seen != null) 'seen': seen,
};

// This fixture runs only under flutter_test. The public endpoint knows the
// relationship but never receives conversation text or read acknowledgements.
class _DirectApi {
  final writes = <Map<String, dynamic>>[];
  final messages = [
    _message('apology', _last, 8, unread: true),
    _message('question', _reply, 5, mine: true, seen: true),
    _message('story', _story, 2),
  ];
  final paths = <String>[];
  bool mutual = true;
  bool empty = false;
  bool retry = false;
  Completer<void>? hold;
  bool wrongRecipient = false;
  int publicWrites = 0;

  http.Response json(Map<String, Object?> value, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(value)), status);

  Future<http.Response> handle(http.Request request) async {
    paths.add(request.url.path);
    if (request.url.path == '/api/community') {
      if (request.method != 'GET') publicWrites++;
      return json({
        'signedIn': true,
        'post_intents': true,
        'me': _member('reader', 'ورق 150832', 1),
        'members': [
          _member('writer', _peer, 6),
          _member('friend', 'أفق 248295', 2),
          _member('new', 'سحاب 630315', 7),
          _member('stranger', 'مدار 270381', 0),
        ],
        'following': ['writer', 'friend', 'new', 'stranger'],
        'mutual': empty ? <String>[] : [if (mutual) 'writer', 'friend', 'new'],
        'hasUnreadDirect':
            !empty && mutual && messages.any((m) => m['unread'] == true),
        'posts': <Object>[],
      });
    }
    if (request.url.path != '/api/direct' ||
        request.headers['X-Ghareeb'] != '1' ||
        request.headers['X-Ghareeb-Viewer'] != 'reader') {
      return json({'error': 'gh_session'}, 403);
    }
    final peer = request.headers['X-Ghareeb-Peer'];
    if (request.method == 'GET' && peer == null) {
      return json({
        'viewer': 'reader',
        'conversations': [
          // A cached inbox may lag behind an unfollow in the public response.
          {
            'member': 'writer',
            'lastAt': '2026-04-08T16:08:00Z',
            'unread': messages.any((m) => m['unread'] == true),
          },
          {
            'member': 'friend',
            'lastAt': '2026-04-04T14:00:00Z',
            'unread': false,
          },
          {'member': 'new', 'lastAt': null, 'unread': false},
          {'member': 'stranger', 'lastAt': null, 'unread': true},
        ],
      });
    }
    if (peer != 'writer' || !mutual) {
      return json({'error': 'gh_forbidden'}, 403);
    }
    if (request.method == 'GET') {
      return json({
        'viewer': 'reader',
        'member': wrongRecipient ? 'stranger' : peer,
        'channel': 'channel',
        'pub': 'peer',
        'messages': [
          for (final m in messages)
            {...m, 'box': base64Encode(utf8.encode(m['body'] as String))}
              ..remove('body'),
        ],
        'before': null,
      });
    }
    final body =
        jsonDecode(utf8.decode(request.bodyBytes)) as Map<String, dynamic>;
    writes.add(body);
    if (body['viewer'] != 'reader' || body['member'] != peer) {
      return json({'error': 'gh_session'}, 403);
    }
    final id = body['id'] as String;
    switch (body['op']) {
      case 'seen':
        for (final m in messages) {
          m['unread'] = false;
        }
      case 'send':
        await hold?.future;
        if (retry) {
          retry = false;
          return json({'error': 'gh_store'}, 503);
        }
        for (final m in messages) {
          m.remove('seen');
        }
        messages.insert(
          0,
          _message(
            id,
            utf8.decode(base64Decode(body['box'] as String)),
            12,
            mine: true,
            seen: false,
          ),
        );
      case 'report':
      case 'withdraw':
        messages.removeWhere((m) => m['id'] == id);
      default:
        return json({'error': 'gh_invalid'}, 400);
    }
    return json({'ok': true});
  }
}

Future<_DirectApi> _launch(
  WidgetTester t, {
  Size size = const Size(850, 1900),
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
      for (var index = 0; index < 8; index++) {
        if (!context.mounted) return;
        await precacheImage(
          AssetImage(PersonaAvatar.characterAsset(index)),
          context,
        );
      }
    });
  }

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = _DirectApi();
  final httpClient = MockClient(api.handle);
  addTearDown(httpClient.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(prefs),
        liveHttpProvider.overrideWithValue(httpClient),
        // Widget test transport only. Real WebCrypto is exercised in the
        // browser and in Node using the production vault implementation.
        liveVaultProvider.overrideWithValue(
          (input) async => switch (input['op']) {
            'seal' => {
              'box': base64Encode(utf8.encode(input['body'] as String)),
            },
            'open' => {
              'body': utf8.decode(base64Decode(input['box'] as String)),
            },
            'fingerprint' => {'fingerprint': 'TEST CODE'},
            _ => throw StateError('Unexpected command'),
          },
        ),
      ],
      child: const RepaintBoundary(
        key: ValueKey('review-screen'),
        child: LiveNetwork(),
      ),
    ),
  );
  await t.pumpAndSettle();
  await _press(t, 'live-tab-3');
  expect(key('live-inbox'), findsOneWidget);
  return api;
}

Future<void> _press(WidgetTester t, String id) async {
  expect(key(id).hitTestable(), findsOneWidget, reason: id);
  await t.tap(key(id));
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  testWidgets('Words typed while a message is on its way are kept', (t) async {
    final api = await _launch(t, size: const Size(390, 844));
    await _press(t, 'live-direct-writer');
    await t.enterText(key('live-chat-body'), _draft);
    await t.pump();
    api.hold = Completer<void>();
    await t.tap(key('live-chat-send'));
    await t.pump();
    // The field never turns read-only, and one message is sent.
    expect(t.widget<TextField>(key('live-chat-body')).readOnly, isFalse);
    await t.enterText(key('live-chat-body'), '$_draft وبعدين؟');
    await t.pump();
    api.hold!.complete();
    await t.pumpAndSettle();
    expect(api.writes.where((w) => w['op'] == 'send'), hasLength(1));
    expect(
      t.widget<TextField>(key('live-chat-body')).controller!.text,
      'وبعدين؟',
    );
    expect(find.text(_draft), findsOneWidget);
  });

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Mutual inbox, private exchange and read receipt at $variant', (
      t,
    ) async {
      final api = await _launch(t, size: size, scale: scale, dark: dark);
      expect(api.paths, containsAll(['/api/community', '/api/direct']));
      expect(find.text(_peer), findsOneWidget);
      expect(key('live-direct-stranger'), findsNothing);
      expect(find.text(_last), findsNothing);
      expect(api.writes, isEmpty);
      await saveReview(t, 'live-inbox-$variant');

      final previousReads = api.paths
          .where((p) => p == '/api/community')
          .length;
      await _press(t, 'live-direct-writer');
      expect(key('live-chat'), findsOneWidget);
      expect(find.text(_last), findsOneWidget);
      expect(find.text(_reply), findsOneWidget);
      expect(api.writes.single, {
        'viewer': 'reader',
        'member': 'writer',
        'op': 'seen',
        'id': 'apology',
      });
      expect(
        api.paths.where((p) => p == '/api/community').length,
        greaterThan(previousReads),
      );
      expect(key('live-receipt-question'), findsOneWidget);
      await saveReview(t, 'live-messages-$variant');
      await t.enterText(key('live-chat-body'), _draft);
      await _press(t, 'live-chat-send');
      final send = api.writes.last;
      expect(send['op'], 'send');
      expect(send['member'], 'writer');
      expect(send['viewer'], 'reader');
      expect(send.containsKey('body'), isFalse);
      expect(utf8.decode(base64Decode(send['box'] as String)), _draft);
      expect(send['id'], isA<String>());
      expect(key('live-message-${send['id']}'), findsOneWidget);
      expect(key('live-receipt-question'), findsNothing);
      final receipt = key('live-receipt-${send['id']}');
      final sent = t.widget<Text>(receipt).data;
      api.messages.first['seen'] = true;
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(t.widget<Text>(receipt).data, isNot(sent));
      expect(
        t.widget<TextField>(key('live-chat-body')).controller!.text,
        isEmpty,
      );
      expect(api.publicWrites, 0);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('live-inbox'), findsOneWidget);
      expect(find.text(_draft), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'Rejected contact details stay local and a failed send reuses its ID',
    (t) async {
      final api = await _launch(t);
      await _press(t, 'live-direct-writer');
      await t.enterText(key('live-chat-body'), 'https://example.org');
      await _press(t, 'live-chat-send');
      expect(api.writes.map((w) => w['op']), ['seen']);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      api.retry = true;
      await t.enterText(key('live-chat-body'), _draft);
      await _press(t, 'live-chat-send');
      expect(
        t.widget<TextField>(key('live-chat-body')).controller!.text,
        _draft,
      );
      expect(api.writes.last['op'], 'send');
      final id = api.writes.last['id'];
      expect(key('live-message-$id'), findsNothing);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await _press(t, 'live-chat-send');
      expect(api.writes.last['id'], id);
      expect(key('live-message-$id'), findsOneWidget);
      expect(api.publicWrites, 0);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Polling receives a reply, then drops text and draft on loss of mutual follow',
    (t) async {
      final api = await _launch(t);
      await _press(t, 'live-direct-writer');
      api.messages.insert(
        0,
        _message('followup', 'شكرًا إنك سألت.', 11, unread: true),
      );
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(key('live-message-followup'), findsOneWidget);
      expect(api.writes.last['id'], 'followup');
      await t.enterText(key('live-chat-body'), _draft);
      api.mutual = false;
      await t.pump(const Duration(seconds: 13));
      await t.pumpAndSettle();
      expect(find.text(_draft), findsNothing);
      expect(find.text(_last), findsNothing);
      expect(key('live-chat-body'), findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('live-direct-writer'), findsNothing);
      expect(key('live-direct-friend'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Responses for another conversation never reach the message view',
    (t) async {
      final api = await _launch(t);
      api.wrongRecipient = true;
      await _press(t, 'live-direct-writer');
      expect(key('live-chat'), findsOneWidget);
      expect(find.text(_last), findsNothing);
      expect(key('live-chat-body'), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('An empty inbox offers a profile link and hides stale contacts', (
    t,
  ) async {
    final api = await _launch(t);
    api.empty = true;
    await _press(t, 'live-refresh');
    expect(key('live-inbox-share').hitTestable(), findsOneWidget);
    expect(key('live-direct-writer'), findsNothing);
    expect(key('live-direct-friend'), findsNothing);
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'No receipt during hidden app state or when a dialog covers chat',
    (t) async {
      final api = await _launch(t);
      await _press(t, 'live-direct-writer');
      expect(api.writes.single['id'], 'apology');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await t.pump();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      api.messages.insert(
        0,
        _message('hidden', 'محتاج رأيك.', 14, unread: true),
      );
      await t.pump(const Duration(seconds: 7));
      expect(api.writes, hasLength(1));
      expect(key('live-chat-body'), findsNothing);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(api.writes.last['id'], 'hidden');
      await t.tap(find.byIcon(Icons.flag_outlined).first);
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      api.messages.insert(
        0,
        _message('dialog', 'ينفع نتكلم؟', 15, unread: true),
      );
      await t.pump(const Duration(seconds: 7));
      expect(api.writes, hasLength(2));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(api.writes.last['id'], 'dialog');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Scrolling older turns leaves a new message unread until visible',
    (t) async {
      final api = await _launch(t, size: const Size(390, 844));
      for (var i = 0; i < 20; i++) {
        api.messages.add(_message('older-$i', 'رسالة سابقة', -i));
      }
      await _press(t, 'live-direct-writer');
      final history = find.descendant(
        of: key('live-chat'),
        matching: find.byType(ListView),
      );
      final list = t.widget<ListView>(history).controller!;
      list.jumpTo(800);
      await t.pumpAndSettle();
      api.messages.insert(
        0,
        _message('waiting', 'كنت عايز أشكرك.', 18, unread: true),
      );
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(api.writes.single['id'], 'apology');
      list.jumpTo(0);
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(api.writes.last['id'], 'waiting');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
