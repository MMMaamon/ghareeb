import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/impact/impact.dart';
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
const _words = 'بقيت أستنى زميلي يكمّل كلامه قبل ما أعرض رأيي.';
const _other = 'بعد ما قريت كلامك حسّيت إني مش لوحدي.';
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
  bool menu = false,
  Json? reactions,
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
            'posts': posts ?? [_root, _reply],
            'my_impacts':
                reactions ??
                {'reply:reply': 'laughter', 'post:meeting': 'support'},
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
  if (menu) {
    await _tap(t, 'live-menu-$target');
    await _tap(t, 'live-menu-effect-$target');
  } else {
    await _tap(t, 'live-impact-$target');
    await _tap(t, 'live-public-effect-$target');
  }
  expect(key('live-effect-editor'), findsOneWidget);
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
  final field = key('live-effect-input');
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
      'Public reply starts blank despite a private reaction at $variant',
      (t) async {
        final writes = await _open(t, size, scale, dark);
        expect(find.textContaining('مدار 102032'), findsNothing);
        expect(t.widget<Text>(key('live-effect-origin')).data, _source);
        for (final kind in ImpactKind.values) {
          expect(
            t.widget<ChoiceChip>(key('live-effect-kind-${kind.name}')).selected,
            isFalse,
          );
        }
        expect(
          t.widget<TextField>(key('live-effect-input')).controller!.text,
          isEmpty,
        );
        await _tap(t, 'live-effect-kind-perspective');
        await _type(t, _words);
        await Scrollable.ensureVisible(
          t.element(key('live-effect-input')),
          alignment: .54,
        );
        await t.pumpAndSettle();
        await saveReview(t, 'live-effect-write-$variant');
        await _tap(t, 'live-effect-review');
        expect(t.widget<Text>(key('live-effect-preview')).data, _words);
        expect(writes, isEmpty);
        await _refresh(t);
        await _tap(t, 'live-effect-publish');
        final sent = writes.single;
        expect(sent['op'], 'publish');
        expect(sent['topic'], 'work');
        expect(sent['kind'], 'reply');
        expect(sent['parent'], 'meeting');
        expect(sent['replyTo'], 'reply');
        expect(sent['body'], _words);
        expect(sent['viewer'], 'writer');
        expect(sent['intent'], 'effectPerspective');
        expect(jsonEncode(sent), isNot(contains('laughter')));
        expect(sent.containsKey('quoteId'), isFalse);
        expect(jsonEncode(sent), isNot(contains(_source)));
        expect(key('live-effect-editor'), findsNothing);
        expect(key('live-thread'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final (kind, intent) in const [
    (ImpactKind.understood, 'effectUnderstood'),
    (ImpactKind.perspective, 'effectPerspective'),
    (ImpactKind.laughter, 'effectLaughter'),
    (ImpactKind.support, 'effectSupport'),
    (ImpactKind.relief, 'effectRelief'),
  ]) {
    testWidgets('Menu publishes $intent independently of private state', (
      t,
    ) async {
      final private = <String, dynamic>{};
      final writes = await _open(
        t,
        _phone,
        1,
        false,
        menu: true,
        reactions: private,
      );
      await _type(t, '  $_words\u200b  ');
      await _tap(t, 'live-effect-review');
      expect(key('live-effect-error'), findsOneWidget);
      expect(key('live-effect-publish'), findsNothing);
      await _tap(t, 'live-effect-kind-${kind.name}');
      expect(
        t.widget<ChoiceChip>(key('live-effect-kind-${kind.name}')).selected,
        isTrue,
      );
      await _tap(t, 'live-effect-review');
      private['reply:reply'] = 'support';
      await _refresh(t);
      expect(t.widget<Text>(key('live-effect-preview')).data, _words);
      expect(writes, isEmpty);
      await _tap(t, 'live-effect-publish');
      expect(writes.single['intent'], intent);
      expect(writes.single['replyTo'], 'reply');
      expect(writes.single['body'], _words);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'A public effect on a post rejects copied, unsafe or oversized text',
    (t) async {
      final writes = await _open(t, _phone, 1, false, target: 'meeting');
      await _tap(t, 'live-effect-kind-understood');
      final valid = '${List.filled(599, 'ب').join()}🍃';
      for (final invalid in [
        '',
        'فهمتك',
        _root['body'] as String,
        'تواصل معايا @sample',
        '$valid🍃',
      ]) {
        await _type(t, invalid);
        await _tap(t, 'live-effect-review');
        expect(key('live-effect-error'), findsOneWidget);
        expect(key('live-effect-publish'), findsNothing);
      }
      await _type(t, 'فهمتني');
      await _tap(t, 'live-effect-review');
      expect(t.widget<Text>(key('live-effect-preview')).data, 'فهمتني');
      await _tap(t, 'live-effect-edit');
      await _type(t, valid);
      await _tap(t, 'live-effect-review');
      expect(writes, isEmpty);
      await _tap(t, 'live-effect-publish');
      expect(writes.single['body'], valid);
      expect(writes.single['parent'], 'meeting');
      expect(writes.single.containsKey('replyTo'), isFalse);
      expect(writes.single['intent'], 'effectUnderstood');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A changed choice becomes a new request while identical retries do not',
    (t) async {
      final writes = await _open(t, _phone, 1, false, failPosts: 2);
      await _tap(t, 'live-effect-kind-perspective');
      await _type(t, _words);
      await _tap(t, 'live-effect-review');
      for (var i = 0; i < 2; i++) {
        await _tap(t, 'live-effect-publish');
        expect(key('live-effect-error'), findsOneWidget);
        expect(key('live-effect-editor'), findsOneWidget);
        await _tap(t, 'live-effect-edit');
        expect(
          t.widget<TextField>(key('live-effect-input')).controller!.text,
          _words,
        );
        if (i == 1) {
          await _tap(t, 'live-effect-kind-understood');
        }
        await _tap(t, 'live-effect-review');
      }
      await _tap(t, 'live-effect-publish');
      expect(writes, hasLength(3));
      expect(writes.first['id'], isNotEmpty);
      expect(writes.first, writes[1]);
      expect(writes.last['id'], isNot(writes.first['id']));
      expect(writes.last['intent'], 'effectUnderstood');
      expect(writes.last['body'], _words);
      expect(writes.last['replyTo'], 'reply');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('A duplicate effect in another session stops the local submit', (
    t,
  ) async {
    final writes = await _open(
      t,
      _phone,
      1,
      false,
      failPosts: 1,
      failure: 'gh_duplicate',
    );
    await _tap(t, 'live-effect-kind-perspective');
    await _type(t, _words);
    await _tap(t, 'live-effect-review');
    await _tap(t, 'live-effect-publish');
    expect(writes, hasLength(1));
    expect(key('live-effect-revoked'), findsOneWidget);
    expect(key('live-effect-publish'), findsNothing);
    expect(find.text(_words), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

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
      expect(t.widget<Text>(key('live-effect-origin')).maxLines, 3);
      await _tap(t, 'live-effect-expand-origin');
      expect(t.widget<Text>(key('live-effect-origin')).maxLines, isNull);
      await _tap(t, 'live-effect-expand-origin');
      await _tap(t, 'live-effect-kind-perspective');
      await _type(t, _words);
      await _tap(t, 'live-effect-review');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('live-effect-input')).controller!.text,
        _words,
      );
      await _tap(t, 'live-effect-editor-close');
      await _tap(t, 'live-confirm');
      expect(key('live-effect-editor'), findsNothing);
      expect(key('live-thread'), findsOneWidget);
      expect(writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final reason in [
    'withdrawal',
    'block',
    'original',
    'wording',
    'root',
    'viewer',
    'answered',
  ]) {
    testWidgets('A change to $reason revokes a public effect in progress', (
      t,
    ) async {
      final posts = [_root, _reply];
      var viewer = 'writer';
      final blocked = <String>{};
      final writes = await _open(
        t,
        _phone,
        1,
        false,
        posts: posts,
        viewer: () => viewer,
        blocked: blocked,
      );
      await _tap(t, 'live-effect-kind-support');
      await _type(t, _other);
      await _tap(t, 'live-effect-review');
      expect(key('live-effect-publish'), findsOneWidget);
      switch (reason) {
        case 'withdrawal':
          posts.removeLast();
        case 'block':
          blocked.add('peer');
        case 'original':
          posts[1] = {..._reply, 'author_id': 'third'};
        case 'wording':
          posts[1] = {...posts[1], 'body': 'كنت بفكّر في حاجة تانية.'};
        case 'root':
          posts[0] = {..._root, 'body': 'كان يهمّك وقت الكلام؟'};
        case 'viewer':
          viewer = 'someone';
        case 'answered':
          posts.add({
            ..._reply,
            'id': 'answer',
            'author_id': 'writer',
            'reply_to': 'reply',
            'intent': 'effectPerspective',
            'body': _words,
            'created_at': '2026-06-01T12:00:00Z',
          });
      }
      await _refresh(t);
      expect(key('live-effect-publish'), findsNothing);
      expect(key('live-effect-origin'), findsNothing);
      expect(find.text(_other), findsNothing);
      if (reason == 'withdrawal') {
        posts.add(_reply);
        await _refresh(t);
        expect(key('live-effect-revoked'), findsOneWidget);
      }
      expect(writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
