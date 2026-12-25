import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

const _host = 'وتر 580741';
const _writer = 'سحاب 630315';
const _other = 'مدار 270381';
const _prompt = 'صاحبي بيحكيلي عن يومه الصعب، وكل حل بقترحه بيضايقه أكتر.';
const _answer = 'جربت تسأله لو محتاج مساعدة؟';
const _feedback = 'سألته، قال لي إنه محتاج حد يسمعه بس.';
const _return = 'يبقى نسيب الحلول دلوقتي. ممكن تقوله «أنا معاك، كمّل».';
const _parallel = 'أنا بحب أتمشى مع صحابي.';

Map<String, Object> _member(String id, String alias, int avatar) => {
  'id': id,
  'name': alias,
  'avatar': avatar,
  'created_at': '2026-03-01T07:00:00Z',
  'points': 0,
};

Map<String, Object> _post(
  String id,
  String author,
  int minute,
  String text, {
  String? to,
}) => {
  'id': id,
  'author_id': author,
  'kind': id == 'opening' ? 'story' : 'reply',
  'topic': 'relations',
  'body': text,
  'created_at': '2026-04-08T17:0$minute:00Z',
  if (id == 'opening') 'intent': 'advice' else 'parent_id': 'opening',
  if (to != null) 'reply_to': to,
  'helpful': 0,
  'voted': false,
};

/// The unrelated comment arrives between two linked turns. Neither the
/// portrait nor a focused exchange may treat it as the author's feedback.
class _DiscussionApi {
  String viewer = 'reader';
  bool blocked = false;
  bool withdrawn = false;
  bool watched = false;
  final writes = <Map<String, dynamic>>[];

  Future<http.Response> handle(http.Request request) async {
    if (request.url.path != '/api/community') return http.Response('', 404);
    if (request.method == 'POST') {
      final body =
          jsonDecode(utf8.decode(request.bodyBytes)) as Map<String, dynamic>;
      writes.add(body);
      if (body['op'] == 'block' && body['member'] == 'writer') {
        blocked = body['enabled'] == true;
      } else if (body['op'] == 'watch' && body['post'] == 'opening') {
        watched = body['enabled'] == true;
      } else {
        return http.Response('', 400);
      }
      return http.Response('{"ok":true}', 200);
    }
    final speaker = _member('writer', _writer, 7);
    final data = {
      'signedIn': true,
      'post_intents': true,
      'watched': [if (watched) 'opening'],
      'me': _member(viewer, 'ورق 150832', 1),
      'members': [
        _member('host', _host, 6),
        if (!blocked) speaker,
        _member('other', _other, 0),
      ],
      'blocked': [if (blocked) speaker],
      'posts': [
        // Deliberately out of order, like a newest-first feed.
        if (!blocked) _post('return', 'writer', 5, _return, to: 'feedback'),
        if (!withdrawn) _post('feedback', 'host', 4, _feedback, to: 'answer'),
        _post('other', 'other', 3, _parallel),
        if (!blocked) _post('answer', 'writer', 2, _answer),
        _post('opening', 'host', 1, _prompt),
      ],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<_DiscussionApi> _launch(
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

  SharedPreferences.setMockInitialValues(nameless91);
  final prefs = await SharedPreferences.getInstance();
  final api = _DiscussionApi();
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
  expect(key('live-thread'), findsOneWidget);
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
    await t.ensureVisible(target);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
}

void _masked() {
  for (final alias in [_writer, _host, _other]) {
    expect(find.textContaining(alias), findsNothing);
  }
  expect(find.byType(PersonaAvatar), findsNothing);
}

String _speaker(WidgetTester t, String id) {
  final texts = find.descendant(
    of: key('live-thread-speaker-$id'),
    matching: find.byType(Text),
  );
  return t.widget<Text>(texts.first).data!;
}

Future<void> _poll(WidgetTester t) async {
  // Exercise the client's periodic refresh with the reader still on screen.
  await t.pump(const Duration(seconds: 13));
  await t.pumpAndSettle();
}

List<String> _clipboard(WidgetTester t) {
  final copies = <String>[];
  final channel = t.binding.defaultBinaryMessenger;
  channel.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      final data = call.arguments as Map<dynamic, dynamic>;
      copies.add(data['text'] as String);
    }
    return null;
  });
  addTearDown(
    () => channel.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copies;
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
      'A masked thread leads to the same speaker’s return at $variant',
      (t) async {
        await _launch(t, size: size, scale: scale, dark: dark);
        expect(key('live-thread-body-opening'), findsOneWidget);
        expect(find.text(_prompt), findsOneWidget);
        _masked();
        await saveReview(t, 'live-discussion-$variant');

        await _press(t, 'live-thread-speaker-answer');
        expect(key('live-profile'), findsOneWidget);
        _masked();
        await saveReview(t, 'live-persona-$variant');
        await _press(t, 'live-profile-read-answer');
        _masked();
        // The portrait opened the actual reply and quoted its source.
        expect(key('live-thread-speaker-answer').hitTestable(), findsOneWidget);
        expect(key('live-thread-top'), findsOneWidget);
        expect(key('live-thread-quote-answer'), findsOneWidget);
        await _press(t, 'live-thread-mask');
        expect(find.text(_writer), findsWidgets);
        await _press(t, 'live-thread-mask');
        _masked();
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('Only linked turns are shown in the exchange and portrait', (
    t,
  ) async {
    await _launch(t);
    final first = _speaker(t, 'answer');
    expect(_speaker(t, 'return'), first);
    expect(_speaker(t, 'other'), isNot(first));
    expect(_speaker(t, 'feedback'), _speaker(t, 'opening'));
    expect(find.text(_parallel), findsOneWidget);

    await _press(t, 'live-thread-dialogue-answer');
    expect(key('live-thread-all'), findsOneWidget);
    expect(find.text(_parallel), findsNothing);
    expect(_speaker(t, 'return'), first);
    expect(
      find.descendant(
        of: key('live-thread-quote-feedback'),
        matching: find.text(_answer),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: key('live-thread-quote-return'),
        matching: find.text(_feedback),
      ),
      findsOneWidget,
    );
    await _press(t, 'live-thread-quote-return');
    expect(key('live-thread-speaker-feedback').hitTestable(), findsOneWidget);
    await _press(t, 'live-thread-all');
    expect(find.text(_parallel), findsOneWidget);
    await _press(t, 'live-thread-speaker-answer');

    for (final (id, body) in const [
      ('opening', _prompt),
      ('answer', _answer),
      ('feedback', _feedback),
      ('return', _return),
    ]) {
      expect(t.widget<Text>(key('live-profile-line-$id')).data, body);
    }
    expect(find.text(_parallel), findsNothing);
    expect(key('live-reply-return'), findsOneWidget);
    _masked();
    await _press(t, 'live-profile-reveal');
    expect(find.text(_writer), findsOneWidget);
    expect(key('live-follow-writer'), findsOneWidget);
    await _press(t, 'live-profile-read-answer');
    expect(find.text(_writer), findsWidgets);
    await _press(t, 'live-thread-mask');
    _masked();
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Watching while reading a reply subscribes to its whole discussion',
    (t) async {
      final api = await _launch(t);
      await _press(t, 'live-thread-dialogue-answer');
      expect(find.text('تابع النقاش'), findsOneWidget);
      await _press(t, 'live-thread-watch');
      expect(api.writes.single, {
        'op': 'watch',
        'post': 'opening',
        'enabled': true,
        'viewer': 'reader',
      });
      expect(find.text('إلغاء متابعة النقاش'), findsOneWidget);
      await _poll(t);
      expect(find.text('إلغاء متابعة النقاش'), findsOneWidget);
      expect(key('live-thread-speaker-answer').hitTestable(), findsOneWidget);
      expect(find.text(_parallel), findsNothing);
      _masked();
      await _press(t, 'live-thread-all');
      await _press(t, 'live-thread-watch');
      expect(api.writes, hasLength(2));
      expect(api.writes.last, {
        'op': 'watch',
        'post': 'opening',
        'enabled': false,
        'viewer': 'reader',
      });
      expect(find.text('تابع النقاش'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Copying a discussion or a selected turn only shares its link', (
    t,
  ) async {
    const base = 'https://ghareeb-community.lastinglapis1.chatgpt.site/?post=';
    final api = await _launch(t);
    final copies = _clipboard(t);
    expect(key('live-thread-share-reply'), findsNothing);
    await _press(t, 'live-thread-share');
    await _press(t, 'live-thread-dialogue-answer');
    await _press(t, 'live-thread-share-reply');
    await _press(t, 'live-thread-quote-return');
    await _press(t, 'live-thread-share-reply');
    await _press(t, 'live-thread-share');
    expect(copies, [
      '${base}opening',
      '${base}answer',
      '${base}feedback',
      '${base}opening',
    ]);
    expect(api.writes, isEmpty);
    _masked();
    api.withdrawn = true;
    await _poll(t);
    expect(key('live-thread-share-reply'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Watch and copy remain reachable on a 320 px phone at 200%', (
    t,
  ) async {
    await _launch(t, size: const Size(320, 640), scale: 2, dark: true);
    final copies = _clipboard(t);
    for (final id in ['live-thread-watch', 'live-thread-share']) {
      expect(t.getSize(key(id)).shortestSide, greaterThanOrEqualTo(48));
      expect(key(id).hitTestable(), findsOneWidget);
    }
    await _press(t, 'live-thread-watch');
    expect(find.text('إلغاء متابعة النقاش'), findsOneWidget);
    await _press(t, 'live-thread-share');
    expect(Uri.parse(copies.single).queryParameters, {'post': 'opening'});
    await _press(t, 'live-thread-watch');
    expect(find.text('تابع النقاش'), findsOneWidget);
    await _poll(t);
    await _press(t, 'live-thread-dialogue-answer');
    await _press(t, 'live-thread-share-reply');
    expect(Uri.parse(copies.last).queryParameters, {'post': 'answer'});
    _masked();
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Withdrawing feedback removes its quote and the link to it', (
    t,
  ) async {
    final api = await _launch(t);
    expect(key('live-thread-quote-return'), findsOneWidget);
    api.withdrawn = true;
    await _poll(t);
    expect(find.text(_feedback), findsNothing);
    expect(key('live-thread-quote-return'), findsNothing);
    expect(key('live-thread-body-return'), findsOneWidget);
    expect(key('live-thread-dialogue-answer'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Block revokes an open portrait and its underlying focused reply',
    (t) async {
      final api = await _launch(t);
      await _press(t, 'live-thread-speaker-answer');
      await _press(t, 'live-profile-read-answer');
      await _press(t, 'live-thread-speaker-answer');
      await t.tap(find.byIcon(Icons.block_rounded));
      await t.pumpAndSettle();
      await _press(t, 'live-confirm');
      expect(api.writes.single, {
        'op': 'block',
        'member': 'writer',
        'enabled': true,
        'viewer': 'reader',
      });
      expect(key('live-profile-reveal'), findsNothing);
      expect(find.text(_answer), findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('live-thread-unavailable'), findsOneWidget);
      expect(key('live-thread-watch'), findsNothing);
      expect(key('live-thread-share'), findsNothing);
      expect(key('live-thread-share-reply'), findsNothing);
      expect(find.text(_answer), findsNothing);
      api.blocked = false;
      await _poll(t);
      expect(key('live-thread-unavailable'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Changing the signed-in account discards all open reader routes',
    (t) async {
      final api = await _launch(t);
      await _press(t, 'live-thread-speaker-answer');
      await _press(t, 'live-profile-reveal');
      expect(find.text(_writer), findsOneWidget);
      api.viewer = 'another-reader';
      await _poll(t);
      for (final id in ['live-thread', 'live-profile']) {
        expect(find.byKey(ValueKey(id), skipOffstage: false), findsNothing);
      }
      expect(key('live-open-opening'), findsWidgets);
      expect(find.text(_writer), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
