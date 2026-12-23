import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

const _root = <String, dynamic>{
  'id': 'meeting',
  'author_id': 'owner',
  'kind': 'ask',
  'intent': 'advice',
  'body':
      'اتفقت مع زميلي أتكلم مكانه في الاجتماع. كان المفروض أشجّعه يتكلم بنفسه؟',
  'topic': 'work',
  'created_at': '2026-06-01T09:00:00Z',
  'voted': false,
  'helpful': 0,
};
final _suggestion = <String, dynamic>{
  ..._root,
  'id': 'suggestion',
  'parent_id': 'meeting',
  'author_id': 'peer',
  'kind': 'reply',
  'intent': 'ask',
  'body': 'ممكن تسأله عايز يتكلم بنفسه ولا محتاج مساعدة؟',
  'created_at': '2026-06-01T12:00:00Z',
};
const _words =
    'حصل معايا في عرض مشروعنا. سألت زميلي لو حابب يبدأ، فاختار يشرح فكرته بنفسه وأنا جاوبت على الأسئلة.';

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
  int failedWrites = 0,
  List<Json>? posts,
  String source = 'meeting',
  Set<String>? blocked,
  String Function()? viewer,
  bool launch = true,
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
            'posts': posts ?? [_root, _suggestion],
            'post_intents': true,
          }),
        ),
        200,
      );
    }
    writes.add(jsonDecode(utf8.decode(request.bodyBytes)) as Json);
    if (writes.length <= failedWrites) {
      return http.Response('{"error":"gh_network"}', 503);
    }
    return http.Response('{"ok":true}', 200);
  });
  addTearDown(client.close);
  SharedPreferences.setMockInitialValues({});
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
  if (source != 'meeting') await _tap(t, 'live-open-meeting');
  if (launch) {
    await _tap(t, 'live-quote-$source');
  }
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

Future<void> _type(WidgetTester t, [String words = _words]) async {
  final field = key('live-body');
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

  testWidgets(
    'The compact menu explains how to write a linked story on a phone',
    (t) async {
      final writes = await _open(
        t,
        const Size(390, 844),
        1,
        false,
        launch: false,
      );
      await _tap(t, 'live-menu-meeting');
      await _tap(t, 'live-menu-quote-meeting');
      expect(key('live-quote-notice'), findsOneWidget);
      expect(
        find.descendant(
          of: key('live-composer'),
          matching: find.text(_root['body'] as String),
        ),
        findsOneWidget,
      );
      expect(writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('A masked reply starts a separate story at $variant', (
      t,
    ) async {
      final writes = await _open(t, size, scale, dark, source: 'suggestion');
      final dialog = key('live-composer');
      expect(key('live-quote-notice'), findsOneWidget);
      expect(t.widget<TextField>(key('live-body')).controller!.text, isEmpty);
      expect(
        find.descendant(of: dialog, matching: find.textContaining('مدار')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: dialog,
          matching: find.text(_suggestion['body'] as String),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: dialog,
          matching: find.text(_root['body'] as String),
        ),
        findsNothing,
      );
      expect(key('live-reply-style-ask'), findsNothing);
      expect(key('live-plain'), findsNothing);
      await _type(t);
      await _tap(t, 'live-review');
      expect(t.widget<Text>(key('live-preview-text')).data, _words);
      expect(key('live-quote-notice'), findsOneWidget);
      expect(
        find.descendant(
          of: dialog,
          matching: find.text(_suggestion['body'] as String),
        ),
        findsOneWidget,
      );
      expect(writes, isEmpty);
      await saveReview(t, 'live-bridge-write-$variant');
      await _tap(t, 'live-publish');
      expect(writes.single['id'], isA<String>());
      expect(writes.single, {
        'id': writes.single['id'],
        'op': 'publish',
        'viewer': 'writer',
        'kind': 'story',
        'topic': 'work',
        'quoteId': 'suggestion',
        'body': _words,
      });
      expect(key('live-composer'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'Quoting an original post requires new words, and topic can change',
    (t) async {
      final writes = await _open(t, const Size(320, 640), 2, false);
      await _tap(t, 'live-review');
      expect(key('live-publish'), findsNothing);
      await _type(t, '   ${_root['body']}    ');
      await _tap(t, 'live-review');
      expect(key('live-publish'), findsNothing);
      expect(find.textContaining('من غير ما تنقل النص الأصلي'), findsOneWidget);
      await _type(t);
      await _tap(t, 'live-topic');
      await _tap(t, 'live-topic-life');
      await _tap(t, 'live-review');
      await _tap(t, 'live-edit');
      expect(t.widget<TextField>(key('live-body')).controller!.text, _words);
      await _tap(t, 'live-review');
      await _tap(t, 'live-publish');
      expect(writes.single['topic'], 'life');
      expect(writes.single['quoteId'], 'meeting');
      expect(writes.single['body'], _words);
      expect(writes.single.containsKey('intent'), isFalse);
      expect(writes.single.containsKey('parent'), isFalse);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('An update can inspire a story without nesting linked posts', (
    t,
  ) async {
    final writes = await _open(
      t,
      const Size(390, 844),
      1,
      false,
      source: 'suggestion',
      launch: false,
      posts: [
        {..._root, 'kind': 'story', 'quote_unavailable': true},
        {..._suggestion, 'author_id': 'owner', 'intent': 'tried'},
      ],
    );
    expect(key('live-quote-meeting'), findsNothing);
    await _tap(t, 'live-quote-suggestion');
    await _type(t);
    await _tap(t, 'live-review');
    await _tap(t, 'live-publish');
    expect(writes.single['quoteId'], 'suggestion');
    expect(writes.single['kind'], 'story');
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'A linked post, a redacted reply and own words have no quote action',
    (t) async {
      await _open(
        t,
        const Size(1080, 1800),
        1,
        false,
        source: 'suggestion',
        launch: false,
        posts: [
          {
            ..._root,
            'id': 'original',
            'author_id': 'third',
            'created_at': '2026-06-01T08:00:00Z',
          },
          {..._root, 'kind': 'story', 'quote_id': 'original'},
          {..._suggestion, 'reply_target_unavailable': true},
          {..._suggestion, 'id': 'mine', 'author_id': 'writer'},
          {..._suggestion, 'id': 'second', 'author_id': 'third'},
        ],
      );
      for (final id in ['meeting', 'suggestion', 'mine']) {
        expect(key('live-quote-$id'), findsNothing);
      }
      expect(key('live-quote-second'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('The submission ID is stable on retry and renewed when edited', (
    t,
  ) async {
    final writes = await _open(
      t,
      const Size(390, 844),
      1,
      false,
      failedWrites: 2,
    );
    await _type(t);
    await _tap(t, 'live-review');
    await _tap(t, 'live-publish');
    await _tap(t, 'live-publish');
    expect(writes, hasLength(2));
    expect(writes[0], writes[1]);
    await _tap(t, 'live-edit');
    await _type(t, 'كان من حقّه يقرّر، فاستأذنته قبل الاجتماع.');
    await _tap(t, 'live-review');
    await _tap(t, 'live-publish');
    expect(writes.last['quoteId'], 'meeting');
    expect(writes.last['id'], isNot(writes.first['id']));
    expect(jsonEncode(writes), isNot(contains(_root['body'])));
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final reason in [
    'removed',
    'blocked',
    'newAuthor',
    'newRootAuthor',
    'newViewer',
  ]) {
    testWidgets(
      'A $reason context permanently revokes a linked story preview',
      (t) async {
        final blocked = <String>{};
        var viewer = 'writer';
        final posts = <Json>[_root, _suggestion];
        final writes = await _open(
          t,
          const Size(390, 844),
          1,
          false,
          source: 'suggestion',
          posts: posts,
          blocked: blocked,
          viewer: () => viewer,
        );
        await _type(t);
        await _tap(t, 'live-review');
        expect(key('live-publish'), findsOneWidget);
        switch (reason) {
          case 'removed':
            posts.removeLast();
          case 'blocked':
            blocked.add('peer');
          case 'newAuthor':
            posts[1] = {..._suggestion, 'author_id': 'third'};
          case 'newRootAuthor':
            posts[0] = {..._root, 'author_id': 'third'};
          case 'newViewer':
            viewer = 'someone';
        }
        await _refresh(t);
        expect(key('live-publish'), findsNothing);
        expect(key('live-preview-text'), findsNothing);
        expect(key('live-quote-notice'), findsNothing);
        if (reason == 'removed' || reason == 'blocked') {
          expect(find.text(_suggestion['body'] as String), findsNothing);
        }
        posts
          ..clear()
          ..addAll([_root, _suggestion]);
        viewer = 'writer';
        blocked.clear();
        await _refresh(t);
        expect(key('live-publish'), findsNothing);
        expect(writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
