import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/practice.dart';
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
  'intent': 'moveHear',
  'body': _source,
  'created_at': '2026-06-01T12:00:00Z',
};
const _source = 'هسأله لو عايز يحكي بنفسه قبل ما أتكلم مكانه.';
const _action = 'قعدنا قبل الاجتماع واتّفقنا نعرض الفكرة سوا.';
const _result = 'هو بدأ العرض، وطلب مني أكمّل الجزء التاني.';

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
  int failPosts = 0,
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
            'posts': posts ?? [_root, _suggestion],
            'post_intents': true,
          }),
        ),
        200,
      );
    }
    writes.add(jsonDecode(utf8.decode(request.bodyBytes)) as Json);
    if (writes.length <= failPosts) {
      return http.Response('{"error":"gh_network"}', 503);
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
  await _tap(t, 'live-open-meeting');
  await _tap(t, 'live-practice-write-suggestion');
  expect(key('live-practice-editor'), findsOneWidget);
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

Future<void> _type(WidgetTester t, String name, String words) async {
  final field = key('live-practice-$name');
  await t.ensureVisible(field);
  await t.pumpAndSettle();
  await t.enterText(field, words);
  await t.pumpAndSettle();
}

Future<void> _fill(WidgetTester t) async {
  await _tap(t, 'live-practice-choice-didAdjust');
  await _type(t, 'action', _action);
  await _type(t, 'result', _result);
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
      'A reader shares a first-hand result on one suggestion at $variant',
      (t) async {
        final writes = await _open(t, size, scale, dark);
        expect(find.textContaining('مدار 102032'), findsNothing);
        expect(t.widget<Text>(key('live-practice-origin')).data, _source);
        for (final kind in PracticeKind.values) {
          final choice = key('live-practice-choice-${kind.name}');
          expect(t.widget<ChoiceChip>(choice).selected, isFalse);
        }
        for (final name in ['action', 'result']) {
          final field = t.widget<TextField>(key('live-practice-$name'));
          expect(field.controller!.text, isEmpty);
        }
        await _fill(t);
        expect(find.text(PracticeKind.didAdjust.hint), findsOneWidget);
        await Scrollable.ensureVisible(
          t.element(key('live-practice-choice-didAdjust')),
          alignment: .38,
        );
        await t.pumpAndSettle();
        await saveReview(t, 'live-practice-write-$variant');
        await _tap(t, 'live-practice-review');
        expect(find.text(_action), findsOneWidget);
        expect(find.text(_result), findsOneWidget);
        expect(
          t.widget<Text>(key('live-practice-notice')).data,
          contains('هيوصله إشعار'),
        );
        expect(writes, isEmpty);
        await _refresh(t);
        await _tap(t, 'live-practice-publish');
        final sent = writes.single;
        expect(sent['op'], 'publish');
        expect(sent['viewer'], 'writer');
        expect(sent['intent'], 'didAdjust');
        expect(sent['kind'], 'story');
        expect(sent['quoteId'], 'suggestion');
        expect(sent['topic'], 'work');
        expect(sent['body'], '$_action\n\n$_result');
        expect(sent.containsKey('parent'), isFalse);
        expect(sent.containsKey('replyTo'), isFalse);
        expect(jsonEncode(sent), isNot(contains(_source)));
        expect(key('live-practice-editor'), findsNothing);
        expect(key('live-thread'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'A revised suggestion cannot replace the original self-authored step',
    (t) async {
      final posts = <Json>[
        _root,
        {..._suggestion, 'author_id': 'writer'},
      ];
      final writes = await _open(
        t,
        const Size(390, 844),
        1,
        false,
        posts: posts,
      );
      await _fill(t);
      await _tap(t, 'live-practice-review');
      expect(
        t.widget<Text>(key('live-practice-notice')).data,
        contains('بخطوتك'),
      );
      posts.add({
        ..._suggestion,
        'id': 'recent',
        'author_id': 'writer',
        'intent': 'moveTalk',
        'body': 'هتكلّم معاه في وقت يناسبه.',
        'created_at': '2026-06-01T13:00:00Z',
      });
      await _refresh(t);
      expect(t.widget<Text>(key('live-practice-origin')).data, _source);
      await _tap(t, 'live-practice-edit');
      expect(
        t.widget<TextField>(key('live-practice-action')).controller!.text,
        _action,
      );
      expect(
        t.widget<TextField>(key('live-practice-result')).controller!.text,
        _result,
      );
      await _tap(t, 'live-practice-choice-didRethink');
      await _tap(t, 'live-practice-review');
      await _tap(t, 'live-practice-publish');
      expect(writes.single['quoteId'], 'suggestion');
      expect(writes.single['intent'], 'didRethink');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Review needs a choice and two distinct safe paragraphs within the bounds',
    (t) async {
      final writes = await _open(t, const Size(390, 844), 1, false);
      await _tap(t, 'live-practice-review');
      expect(find.text('اختار وصف لتجربتك.'), findsOneWidget);
      await _tap(t, 'live-practice-choice-didTry');
      await _type(t, 'action', _action);
      for (final invalid in [
        '',
        'صغير',
        List.filled(600, 'ش').join(),
        _source,
        _action,
        'الشخص موجود على @sample',
      ]) {
        await _type(t, 'result', invalid);
        await _tap(t, 'live-practice-review');
        expect(key('live-practice-error'), findsOneWidget);
        expect(key('live-practice-publish'), findsNothing);
        expect(writes, isEmpty);
      }
      await _type(
        t,
        'action',
        '  قعدنا قبل الاجتماع\n\nواتّفقنا نعرض الفكرة سوا.  ',
      );
      await _type(t, 'result', '  $_result\u200b  ');
      await _tap(t, 'live-practice-review');
      expect(find.text(_action), findsOneWidget);
      expect(find.text(_result), findsOneWidget);
      await _tap(t, 'live-practice-publish');
      expect(writes.single['body'], '$_action\n\n$_result');
      expect(writes.single['intent'], 'didTry');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Retry IDs follow the exact reviewed words and change for edited posts',
    (t) async {
      final writes = await _open(
        t,
        const Size(1280, 900),
        1,
        false,
        failPosts: 2,
      );
      await _fill(t);
      await _tap(t, 'live-practice-review');
      for (var i = 0; i < 2; i++) {
        await _tap(t, 'live-practice-publish');
        expect(key('live-practice-editor'), findsOneWidget);
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        await _tap(t, 'live-practice-edit');
        if (i == 1) {
          await _type(t, 'result', 'وقفنا في النص واتفقنا نكمّل سوا بعدين.');
        }
        await _tap(t, 'live-practice-review');
      }
      await _tap(t, 'live-practice-publish');
      expect(writes, hasLength(3));
      expect(writes.first['id'], isNotEmpty);
      expect(writes.first, writes[1]);
      expect(writes.last['id'], isNot(writes.first['id']));
      expect(writes.last['quoteId'], 'suggestion');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A writer checks a long suggestion, goes back to editing and discards explicitly',
    (t) async {
      final long = List.filled(12, _source).join(' ');
      final writes = await _open(
        t,
        const Size(390, 844),
        1,
        false,
        posts: [
          _root,
          {..._suggestion, 'body': long},
        ],
      );
      expect(t.widget<Text>(key('live-practice-origin')).maxLines, 3);
      await _tap(t, 'live-practice-expand');
      expect(t.widget<Text>(key('live-practice-origin')).maxLines, isNull);
      await _tap(t, 'live-practice-expand');
      await _fill(t);
      await _tap(t, 'live-practice-review');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('live-practice-result')).controller!.text,
        _result,
      );
      await _tap(t, 'live-practice-close');
      await _tap(t, 'live-confirm');
      expect(key('live-practice-editor'), findsNothing);
      expect(key('live-thread'), findsOneWidget);
      expect(writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final reason in [
    'withdrawal',
    'block',
    'target',
    'author',
    'original',
    'wording',
    'viewer',
  ]) {
    testWidgets(
      'Changing $reason revokes the practice and never retargets a draft',
      (t) async {
        final posts = <Json>[_root, _suggestion];
        final blocked = <String>{};
        var viewer = 'writer';
        final writes = await _open(
          t,
          const Size(390, 844),
          1,
          false,
          posts: posts,
          blocked: blocked,
          viewer: () => viewer,
        );
        await _fill(t);
        await _tap(t, 'live-practice-review');
        expect(key('live-practice-publish'), findsOneWidget);
        switch (reason) {
          case 'withdrawal':
            posts.removeLast();
          case 'block':
            blocked.add('peer');
          case 'target':
            posts[1] = {..._suggestion, 'reply_target_unavailable': true};
          case 'author':
            posts[1] = {..._suggestion, 'author_id': 'third'};
          case 'original':
            posts[0] = {..._root, 'author_id': 'third'};
          case 'wording':
            posts[1] = {..._suggestion, 'body': 'هسأله عن فكرة بديلة.'};
          case 'viewer':
            viewer = 'another';
        }
        await _refresh(t);
        expect(key('live-practice-publish'), findsNothing);
        expect(key('live-practice-origin'), findsNothing);
        expect(find.text(_action), findsNothing);
        expect(find.text(_result), findsNothing);
        if (reason == 'withdrawal') {
          posts.add(_suggestion);
          await _refresh(t);
          expect(key('live-practice-revoked'), findsOneWidget);
          expect(key('live-practice-publish'), findsNothing);
        }
        expect(writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
