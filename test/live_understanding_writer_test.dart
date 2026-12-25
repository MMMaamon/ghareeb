import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/understanding.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

const _root = <String, dynamic>{
  'id': 'meeting',
  'author_id': 'owner',
  'kind': 'story',
  'intent': 'listen',
  'body': 'زميلي كان بيكمّل كلامي في الاجتماع. سكتّ وبعدين كلّمته على انفراد.',
  'topic': 'work',
  'created_at': '2026-06-01T09:00:00Z',
  'voted': false,
  'helpful': 0,
};
const _source = 'كنت محتاج وقت أرتّب كلامي قبل ما حد يردّ عليّ.';
const _question = 'اللي فهمته إنك كنت محتاج تكمل فكرتك من غير مقاطعة، صح؟';
const _clarification = 'المقاطعة ضايقتني، بس اللي كنت محتاجه فعلًا فرصة أفكّر.';
const _confirmation = 'بالضبط، كان مهمّ عندي أوصّل الفكرة بنفسي.';
final _reply = <String, dynamic>{
  ..._root,
  'id': 'reply',
  'parent_id': 'meeting',
  'author_id': 'peer',
  'kind': 'reply',
  'intent': 'relate',
  'body': _source,
  'created_at': '2026-06-01T10:00:00Z',
};
final _check = <String, dynamic>{
  ..._reply,
  'id': 'question',
  'reply_to': 'reply',
  'intent': 'echoCheck',
  'body': _question,
  'created_at': '2026-06-01T11:00:00Z',
};
List<Json> _askingMe() => [
  _root,
  {..._reply, 'author_id': 'writer'},
  _check,
];

const _phone = Size(390, 844);

Json _member(String id, int avatar) => {
  'id': id,
  'name': 'مدار 10203$avatar',
  'avatar': avatar,
  'created_at': '2026-05-22T12:00:00Z',
  'points': 0,
};

Future<List<Json>> _open(
  WidgetTester t,
  Size size,
  double scale,
  bool dark, {
  List<Json>? posts,
  Understanding mode = Understanding.check,
  String target = 'reply',
  int failPosts = 0,
  String failure = 'gh_network',
  Set<String>? blocked,
  String Function()? viewer,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  t.platformDispatcher.platformBrightnessTestValue = dark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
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
  final writes = <Json>[];
  final client = MockClient((request) async {
    if (request.method == 'GET') {
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'signedIn': true,
            'me': _member(viewer?.call() ?? 'writer', 1),
            'members': [
              _member('peer', 2),
              _member('owner', 3),
              _member('third', 4),
            ],
            'blocked': [
              for (final id in blocked ?? const <String>{}) _member(id, 2),
            ],
            'posts': posts ?? (mode.isAnswer ? _askingMe() : [_root, _reply]),
            'post_intents': true,
          }),
        ),
        200,
      );
    }
    writes.add(jsonDecode(utf8.decode(request.bodyBytes)) as Json);
    if (writes.length <= failPosts) {
      return http.Response(
        jsonEncode({'error': failure}),
        failure == 'gh_network' ? 503 : 409,
      );
    }
    return http.Response('{"ok":true}', 200);
  });
  addTearDown(client.close);
  SharedPreferences.setMockInitialValues(nameless91);
  final prefs = await SharedPreferences.getInstance();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(prefs),
        liveHttpProvider.overrideWithValue(client),
      ],
      child: const RepaintBoundary(
        key: ValueKey('review-screen'),
        child: LiveNetwork(),
      ),
    ),
  );
  await t.pumpAndSettle();
  if (target != 'meeting') await _tap(t, 'live-open-meeting');
  if (mode.isAnswer) {
    await _tap(t, 'live-understanding-${mode.name}-question');
  } else {
    await _tap(t, 'live-menu-$target');
    await _tap(t, 'live-menu-understand-$target');
  }
  expect(key('live-understanding-editor'), findsOneWidget);
  return writes;
}

Future<void> _tap(WidgetTester t, String name) async {
  final target = key(name);
  if (target.evaluate().isEmpty) {
    final vertical = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await t.scrollUntilVisible(target, 200, scrollable: vertical.first);
    await t.pumpAndSettle();
  }
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: name);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String words) async {
  final field = key('live-understanding-input');
  await t.ensureVisible(field);
  await t.pumpAndSettle();
  await t.enterText(field, words);
  await t.pumpAndSettle();
}

Future<void> _refresh(WidgetTester t) async {
  await ProviderScope.containerOf(
    t.element(find.byType(LiveNetwork)),
    listen: false,
  ).read(liveProvider.notifier).refresh();
  await t.pumpAndSettle();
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
      'Reflect the exact reply in your own words with hidden names at $variant',
      (t) async {
        final writes = await _open(t, size, scale, dark);
        expect(find.textContaining('مدار 102032'), findsNothing);
        expect(t.widget<Text>(key('live-understanding-origin')).data, _source);
        expect(key('live-understanding-question'), findsNothing);
        expect(find.text(Understanding.check.hint), findsOneWidget);
        expect(
          t.widget<TextField>(key('live-understanding-input')).controller!.text,
          isEmpty,
        );
        await _type(t, _question);
        await Scrollable.ensureVisible(
          t.element(key('live-understanding-input')),
          alignment: .54,
        );
        await t.pumpAndSettle();
        await saveReview(t, 'live-understanding-write-$variant');
        await _tap(t, 'live-understanding-review');
        expect(
          t.widget<Text>(key('live-understanding-preview')).data,
          _question,
        );
        expect(writes, isEmpty);
        await _refresh(t);
        await _tap(t, 'live-understanding-publish');
        final sent = writes.single;
        expect(sent['op'], 'publish');
        expect(sent['topic'], 'work');
        expect(sent['kind'], 'reply');
        expect(sent['parent'], 'meeting');
        expect(sent['replyTo'], 'reply');
        expect(sent['body'], _question);
        expect(sent['viewer'], 'writer');
        expect(sent['intent'], 'echoCheck');
        expect(sent.containsKey('quoteId'), isFalse);
        expect(jsonEncode(sent), isNot(contains(_source)));
        expect(key('live-understanding-editor'), findsNothing);
        expect(key('live-thread'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final mode in [Understanding.confirm, Understanding.clarify]) {
    testWidgets(
      'An exact answer can be ${mode.wire} without copying either participant',
      (t) async {
        final writes = await _open(
          t,
          const Size(320, 640),
          1.35,
          false,
          mode: mode,
        );
        expect(find.textContaining('مدار 102032'), findsNothing);
        expect(t.widget<Text>(key('live-understanding-origin')).data, _source);
        expect(
          t.widget<Text>(key('live-understanding-question')).data,
          _question,
        );
        expect(
          t
              .widget<ChoiceChip>(key('live-understanding-choice-${mode.name}'))
              .selected,
          isTrue,
        );
        expect(
          t.widget<TextField>(key('live-understanding-input')).controller!.text,
          isEmpty,
        );
        expect(find.text(mode.hint), findsOneWidget);
        for (final invalid in [_source, _question]) {
          await _type(t, invalid);
          await _tap(t, 'live-understanding-review');
          expect(key('live-understanding-error'), findsOneWidget);
          expect(key('live-understanding-publish'), findsNothing);
        }
        final words = mode == Understanding.confirm
            ? _confirmation
            : _clarification;
        await _type(t, '  $words\u200b  ');
        await _tap(t, 'live-understanding-review');
        expect(writes, isEmpty);
        expect(t.widget<Text>(key('live-understanding-preview')).data, words);
        await _tap(t, 'live-understanding-publish');
        final sent = writes.single;
        expect(sent['parent'], 'meeting');
        expect(sent['replyTo'], 'question');
        expect(sent['intent'], mode.wire);
        expect(sent['body'], words);
        expect(jsonEncode(sent), isNot(contains(_source)));
        expect(jsonEncode(sent), isNot(contains(_question)));
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Listening requests allow a reflection but no copied, unsafe or oversized text',
    (t) async {
      final writes = await _open(t, _phone, 1, false, target: 'meeting');
      final valid = '${List.filled(599, 'ب').join()}🍃';
      for (final invalid in [
        '',
        'أيوه',
        _root['body'] as String,
        'تواصل معايا @sample',
        '$valid🍃',
      ]) {
        await _type(t, invalid);
        await _tap(t, 'live-understanding-review');
        expect(key('live-understanding-error'), findsOneWidget);
        expect(key('live-understanding-publish'), findsNothing);
      }
      await _type(t, valid);
      await _tap(t, 'live-understanding-review');
      expect(writes, isEmpty);
      await _tap(t, 'live-understanding-publish');
      expect(writes.single['body'], valid);
      expect(writes.single['parent'], 'meeting');
      expect(writes.single.containsKey('replyTo'), isFalse);
      expect(writes.single['intent'], 'echoCheck');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A changed confirmation becomes a new request while identical retries do not',
    (t) async {
      final writes = await _open(
        t,
        _phone,
        1,
        false,
        mode: Understanding.confirm,
        failPosts: 2,
      );
      await _type(t, _confirmation);
      await _tap(t, 'live-understanding-review');
      for (var i = 0; i < 2; i++) {
        await _tap(t, 'live-understanding-publish');
        expect(key('live-understanding-error'), findsOneWidget);
        expect(key('live-understanding-editor'), findsOneWidget);
        await _tap(t, 'live-understanding-edit');
        expect(
          t.widget<TextField>(key('live-understanding-input')).controller!.text,
          _confirmation,
        );
        if (i == 1) {
          await _tap(t, 'live-understanding-choice-clarify');
          await _type(t, _clarification);
        }
        await _tap(t, 'live-understanding-review');
      }
      await _tap(t, 'live-understanding-publish');
      expect(writes, hasLength(3));
      expect(writes.first['id'], isNotEmpty);
      expect(writes.first, writes[1]);
      expect(writes.last['id'], isNot(writes.first['id']));
      expect(writes.last['intent'], 'echoClarify');
      expect(writes.last['body'], _clarification);
      expect(writes.last['replyTo'], 'question');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A simultaneous check in another session stops the local submit',
    (t) async {
      final writes = await _open(
        t,
        _phone,
        1,
        false,
        failPosts: 1,
        failure: 'gh_duplicate',
      );
      await _type(t, _question);
      await _tap(t, 'live-understanding-review');
      await _tap(t, 'live-understanding-publish');
      expect(writes, hasLength(1));
      expect(key('live-understanding-revoked'), findsOneWidget);
      expect(key('live-understanding-publish'), findsNothing);
      expect(find.text(_question), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Long original expands and preview back retains text until explicit discard',
    (t) async {
      final writes = await _open(
        t,
        _phone,
        1,
        false,
        posts: [
          _root,
          {..._reply, 'body': List.filled(10, _source).join(' ')},
        ],
      );
      expect(t.widget<Text>(key('live-understanding-origin')).maxLines, 3);
      await _tap(t, 'live-understanding-expand-origin');
      expect(t.widget<Text>(key('live-understanding-origin')).maxLines, isNull);
      await _tap(t, 'live-understanding-expand-origin');
      await _type(t, _question);
      await _tap(t, 'live-understanding-review');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('live-understanding-input')).controller!.text,
        _question,
      );
      await _tap(t, 'live-understanding-close');
      await _tap(t, 'live-confirm');
      expect(key('live-understanding-editor'), findsNothing);
      expect(key('live-thread'), findsOneWidget);
      expect(writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final reason in [
    'withdrawal',
    'block',
    'target',
    'original',
    'wording',
    'question',
    'viewer',
    'answered',
  ]) {
    testWidgets('A change to $reason revokes an answer in progress', (t) async {
      final posts = _askingMe();
      var viewer = 'writer';
      final blocked = <String>{};
      final writes = await _open(
        t,
        _phone,
        1,
        false,
        mode: Understanding.clarify,
        posts: posts,
        viewer: () => viewer,
        blocked: blocked,
      );
      await _type(t, _clarification);
      await _tap(t, 'live-understanding-review');
      expect(key('live-understanding-publish'), findsOneWidget);
      switch (reason) {
        case 'withdrawal':
          posts.removeLast();
        case 'block':
          blocked.add('peer');
        case 'target':
          posts[2] = {..._check, 'reply_target_unavailable': true};
        case 'original':
          posts[1] = {..._reply, 'author_id': 'third'};
        case 'wording':
          posts[1] = {...posts[1], 'body': 'كنت بفكّر في حاجة تانية.'};
        case 'question':
          posts[2] = {..._check, 'body': 'كان يهمّك وقت الكلام؟'};
        case 'viewer':
          viewer = 'someone';
        case 'answered':
          posts.add({
            ..._check,
            'id': 'answer',
            'author_id': 'writer',
            'reply_to': 'question',
            'intent': 'echoConfirm',
            'body': _confirmation,
            'created_at': '2026-06-01T12:00:00Z',
          });
      }
      await _refresh(t);
      expect(key('live-understanding-publish'), findsNothing);
      expect(key('live-understanding-origin'), findsNothing);
      expect(find.text(_clarification), findsNothing);
      if (reason == 'withdrawal') {
        posts.add(_check);
        await _refresh(t);
        expect(key('live-understanding-revoked'), findsOneWidget);
      }
      expect(writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
