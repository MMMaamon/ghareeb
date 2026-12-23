import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

const _viewer = '00000000-0000-4000-8000-000000000001';
const _author = '00000000-0000-4000-8000-000000000002';
const _speaker = '00000000-0000-4000-8000-000000000003';
const _root = '00000000-0000-4000-8000-000000000004';
const _target = '00000000-0000-4000-8000-000000000005';
const _question = 'زميلي قاطعني في الاجتماع. أفتح معاه الموضوع إزاي؟';
const _suggestion = 'ينفع تبدأ بأنك تسأله لو عنده وقت تتكلموا؟';
const _aliases = ['مدار 100001', 'ورق 100002', 'أفق 100003'];
final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

Json _member(String id, int index) => {
  'id': id,
  'name': _aliases[index],
  'avatar': index,
  'created_at': '2026-01-01T07:00:00Z',
  'points': 0,
};

Json _entry(String id, String author, String body, {String? parent}) => {
  'id': id,
  'author_id': author,
  'kind': parent == null ? 'ask' : 'reply',
  'topic': 'work',
  'body': body,
  'parent_id': parent,
  'created_at': parent == null
      ? '2026-06-02T11:00:00Z'
      : '2026-06-02T12:00:00Z',
  'helpful': 0,
  'voted': false,
};

http.Response _response(Json data) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Exercise the real controller, HTTP encoding and refresh boundary. A dropped
/// response can arrive after a successful insert and a subsequent retry.
class _CommunityApi {
  final posts = <String, Json>{
    _root: _entry(_root, _author, _question),
    _target: _entry(_target, _speaker, _suggestion, parent: _root),
  };
  final writes = <Json>[];
  final headers = <Map<String, String>>[];
  final paths = <String>[];
  bool signedIn = true;
  Completer<http.Response>? firstReceipt;

  Future<http.Response> handle(http.Request request) async {
    paths.add(request.url.path);
    if (request.method == 'GET') {
      return _response({
        'signedIn': signedIn,
        if (signedIn) ...{
          'me': _member(_viewer, 0),
          'members': [_member(_author, 1), _member(_speaker, 2)],
          'post_intents': true,
          'posts': posts.values.toList(),
        },
      });
    }
    final data = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
    writes.add(data);
    headers.add(request.headers);
    if (data['op'] == 'publish') {
      final id = data['id'] as String;
      posts.putIfAbsent(
        id,
        () => {
          ..._entry(id, _viewer, data['body'] as String),
          'topic': data['topic'],
          'kind': data['kind'],
          'parent_id': data['parent'],
          'reply_to': data['replyTo'],
          'intent': data['intent'],
          'created_at': '2026-06-02T13:00:00Z',
        },
      );
      if (writes.length == 1 && firstReceipt != null) {
        return firstReceipt!.future;
      }
    }
    return _response({'ok': true});
  }
}

Future<_CommunityApi> _mount(
  WidgetTester t, {
  Size size = const Size(390, 844),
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
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = _CommunityApi();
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
  expect(api.paths, contains('/api/community'));
  return api;
}

Future<void> _tap(WidgetTester t, String id) async {
  final control = key(id);
  // A lazy feed can leave the first conversation below the daily prompt.
  if (control.evaluate().isEmpty) {
    final vertical = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    await t.scrollUntilVisible(
      control,
      240,
      scrollable: vertical.first,
      maxScrolls: 12,
    );
    await t.pumpAndSettle();
  }
  if (control.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(control), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(control.hitTestable(), findsOneWidget, reason: id);
  await t.tap(control);
  await t.pumpAndSettle();
}

Future<void> _write(WidgetTester t, String field, String text) async {
  final input = key(field);
  await t.ensureVisible(input);
  await t.pumpAndSettle();
  await t.enterText(input, text);
  await t.pumpAndSettle();
}

void _expectNoNames() {
  final dialog = key('live-composer');
  expect(dialog, findsOneWidget);
  for (final token in [..._aliases, _viewer, _speaker, _author]) {
    expect(
      find.descendant(of: dialog, matching: find.textContaining(token)),
      findsNothing,
    );
  }
  expect(
    find.descendant(of: dialog, matching: find.byType(PersonaAvatar)),
    findsNothing,
  );
}

Future<void> _finish(WidgetTester t) async {
  expect(t.takeException(), isNull);
  await t.pumpWidget(const SizedBox.shrink());
  await t.pumpAndSettle();
  expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  for (final (size, scale, dark) in const [
    (Size(320, 640), 2.0, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('review the complete exchange before publishing at $variant', (
      t,
    ) async {
      final api = await _mount(t, size: size, scale: scale, dark: dark);
      await _tap(t, 'live-create');
      await _tap(t, 'live-story');
      const story = {
        'live-situation': 'قاطعت زميلي وهو بيتكلم.',
        'live-action': 'اعتذرت وسألته كان عايز يقول إيه.',
        'live-feedback': 'قال لي إنه محتاج يكمّل من غير مقاطعة.',
        'live-next': 'سمعته للآخر وبعدين سألته لو فهمته صح.',
      };
      for (final field in story.entries) {
        await _write(t, field.key, field.value);
      }
      await _tap(t, 'live-topic');
      await _tap(t, 'live-topic-work');
      await _tap(t, 'live-intent');
      await _tap(t, 'live-intent-listen');
      await _tap(t, 'live-review');
      _expectNoNames();
      final words = story.values.join('\n\n');
      final preview = t.widget<Text>(key('live-preview-text'));
      expect(preview.data, words);
      expect(preview.textDirection, TextDirection.rtl);
      expect(api.writes, isEmpty);
      await saveReview(t, 'live-writing-$variant');
      await _tap(t, 'live-publish');
      expect(key('live-composer'), findsNothing);
      final sent = api.writes.single;
      expect(sent['id'], matches(_uuid));
      expect(sent, {
        'op': 'publish',
        'viewer': _viewer,
        'id': sent['id'],
        'topic': 'work',
        'kind': 'story',
        'intent': 'listen',
        'body': words,
      });
      expect(api.headers.single['X-Ghareeb'], '1');
      expect(api.paths, everyElement('/api/community'));
      await _finish(t);
    });
  }

  testWidgets(
    'invalid text, cancelling and discarding never publish or persist',
    (t) async {
      final api = await _mount(t);
      await _tap(t, 'live-create');
      await _tap(t, 'live-review');
      expect(find.text('اكتب مشاركتك الأول.'), findsOneWidget);
      await _write(t, 'live-body', 'اكتب لي على test@example.com');
      await _tap(t, 'live-review');
      expect(
        find.text(errorText(const CommunityError('gh_contact'))),
        findsOneWidget,
      );
      expect(key('live-publish'), findsNothing);
      const draft = 'هل أسمع الأول ولا أقول رأيي؟';
      await _write(t, 'live-body', draft);
      await _tap(t, 'live-review');
      await _tap(t, 'live-edit');
      await _tap(t, 'live-compose-close');
      expect(key('live-discard'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(t.widget<TextField>(key('live-body')).controller!.text, draft);
      await _tap(t, 'live-compose-close');
      await _tap(t, 'live-discard');
      expect(key('live-composer'), findsNothing);
      await _tap(t, 'live-create');
      expect(t.widget<TextField>(key('live-body')).controller!.text, isEmpty);
      await _tap(t, 'live-compose-close');
      expect(api.writes, isEmpty);
      await _finish(t);
    },
  );

  testWidgets('a lost receipt retries the reviewed text under the same id', (
    t,
  ) async {
    final api = await _mount(t);
    final receipt = Completer<http.Response>();
    api.firstReceipt = receipt;
    const words = 'I asked before offering advice.';
    await _tap(t, 'live-create');
    await _write(t, 'live-body', words);
    await _tap(t, 'live-review');
    expect(
      t.widget<Text>(key('live-preview-text')).textDirection,
      TextDirection.ltr,
    );
    await t.ensureVisible(key('live-publish'));
    await t.pumpAndSettle();
    await t.tap(key('live-publish'));
    await t.pump();
    expect(api.writes, hasLength(1));
    expect(t.widget<FilledButton>(key('live-publish')).onPressed, isNull);
    await t.pump(const Duration(seconds: 15));
    await t.pumpAndSettle();
    expect(key('live-publish'), findsOneWidget);
    expect(api.writes, hasLength(1));
    await _tap(t, 'live-edit');
    await _tap(t, 'live-review');
    await _tap(t, 'live-publish');
    receipt.complete(_response({'ok': true}));
    await t.pumpAndSettle();
    expect(api.writes, hasLength(2));
    expect(api.writes.first['id'], matches(_uuid));
    expect(api.writes.first['kind'], 'ask');
    expect(api.writes.first['body'], words);
    expect(api.writes.last, api.writes.first);
    expect(
      api.posts.values.where((e) => e['author_id'] == _viewer),
      hasLength(1),
    );
    expect(key('live-composer'), findsNothing);
    await _finish(t);
  });

  for (final directed in [false, true]) {
    testWidgets(
      'reply links the right target and sends no quoted text (directed $directed)',
      (t) async {
        final api = await _mount(t);
        if (directed) await _tap(t, 'live-open-$_root');
        await _tap(t, 'live-reply-${directed ? _target : _root}');
        _expectNoNames();
        expect(
          find.descendant(
            of: key('live-composer'),
            matching: find.text(directed ? _suggestion : _question),
          ),
          findsOneWidget,
        );
        expect(key('live-topic'), findsNothing);
        const words = 'ممكن أسيب له فرصة يختار إمتى نتكلم.';
        await _write(t, 'live-body', words);
        await _tap(t, 'live-review');
        _expectNoNames();
        expect(api.writes, isEmpty);
        await _tap(t, 'live-publish');
        final sent = api.writes.single;
        expect(sent['id'], matches(_uuid));
        expect(sent, {
          'op': 'publish',
          'viewer': _viewer,
          'id': sent['id'],
          'kind': 'reply',
          'topic': 'work',
          'body': words,
          'parent': _root,
          if (directed) 'replyTo': _target,
        });
        expect(key('live-composer'), findsNothing);
        await _finish(t);
      },
    );
  }

  testWidgets(
    'a daily answer includes its visible question in the reviewed submission',
    (t) async {
      final api = await _mount(t);
      await _tap(t, 'live-daily');
      expect(key('live-story'), findsNothing);
      const words = 'هسأل الأول لو محتاج حد يسمعه.';
      await _write(t, 'live-body', words);
      await _tap(t, 'live-review');
      final body = t.widget<Text>(key('live-preview-text')).data!;
      expect(body, endsWith('\n\n$words'));
      expect(body.split('\n\n').first.trim(), isNotEmpty);
      expect(api.writes, isEmpty);
      await _tap(t, 'live-publish');
      expect(api.writes.single['body'], body);
      expect(api.writes.single['kind'], 'story');
      await _finish(t);
    },
  );

  testWidgets('a withdrawn reply cannot become an unintended root reply', (
    t,
  ) async {
    final api = await _mount(t);
    await _tap(t, 'live-open-$_root');
    await _tap(t, 'live-reply-$_target');
    await _write(t, 'live-body', 'بفكر في اقتراحك.');
    await _tap(t, 'live-review');
    api.posts.remove(_target);
    await t.pump(const Duration(seconds: 13));
    await t.pumpAndSettle();
    expect(key('live-publish'), findsNothing);
    expect(find.text(_suggestion), findsNothing);
    expect(api.writes, isEmpty);
    await _finish(t);
  });

  testWidgets('a session ending while writing destroys the draft', (t) async {
    final api = await _mount(t);
    await _tap(t, 'live-create');
    const words = 'كلام خاص لسه بكتبه.';
    await _write(t, 'live-body', words);
    api.signedIn = false;
    await t.pump(const Duration(seconds: 13));
    await t.pumpAndSettle();
    expect(key('live-signin'), findsOneWidget);
    expect(key('live-composer'), findsNothing);
    expect(find.text(words), findsNothing);
    expect(api.writes, isEmpty);
    await _finish(t);
  });
}
