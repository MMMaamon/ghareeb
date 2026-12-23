import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/first_move.dart';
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
const _words = 'هسمعه الأول عشان أفهم إيه اللي مقلقه من الاجتماع.';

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

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';

    testWidgets(
      'Choose a first step and explain it before posting at $variant',
      (t) async {
        final writes = await _open(t, size, scale, dark);
        await _tap(t, 'live-menu-meeting');
        await _tap(t, 'live-menu-move-meeting');
        expect(t.widget<TextField>(key('live-body')).controller!.text, isEmpty);
        for (final step in FirstMove.values) {
          final chip = key('live-move-choice-${step.name}');
          expect(t.widget<ChoiceChip>(chip).selected, isFalse);
        }
        await _tap(t, 'live-move-choice-moveHear');
        expect(find.text(FirstMove.moveHear.hint), findsOneWidget);
        await _type(t);
        await t.ensureVisible(key('live-move-choice-moveHear'));
        await t.pumpAndSettle();
        await saveReview(t, 'live-move-write-$variant');
        await _tap(t, 'live-review');
        expect(
          t.widget<Text>(key('live-preview-move')).data,
          FirstMove.moveHear.label,
        );
        expect(t.widget<Text>(key('live-preview-text')).data, _words);
        expect(key('live-preview-style'), findsNothing);
        expect(key('live-preview-invite'), findsNothing);
        expect(writes, isEmpty);
        await _tap(t, 'live-publish');
        final sent = writes.single;
        expect(sent['intent'], 'moveHear');
        expect(sent['kind'], 'reply');
        expect(sent['parent'], 'meeting');
        expect(sent['topic'], 'work');
        expect(sent['body'], _words);
        expect(sent.containsKey('replyTo'), isFalse);
        expect(sent.containsKey('quoteId'), isFalse);
        expect(jsonEncode(sent), isNot(contains(_root['body'])));
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Reject a missing step, short reason and duplicated source on an exact comment',
    (t) async {
      final writes = await _open(t, const Size(390, 844), 1, false);
      await _tap(t, 'live-open-meeting');
      await _tap(t, 'live-menu-suggestion');
      await _tap(t, 'live-menu-move-suggestion');
      await _type(t);
      await _tap(t, 'live-review');
      expect(find.text('اختار أول خطوة.'), findsOneWidget);
      await _tap(t, 'live-move-choice-moveTalk');
      await _type(t, '  ١٢٣٤٥  ');
      await _tap(t, 'live-review');
      expect(find.text('اكتب السبب في ٦ حروف على الأقل.'), findsOneWidget);
      await _type(t, _suggestion['body'] as String);
      await _tap(t, 'live-review');
      expect(
        find.text('اكتب سبب اختيارك بكلامك، من غير ما تنقل النص الأصلي.'),
        findsOneWidget,
      );
      expect(key('live-publish'), findsNothing);
      await _type(t);
      await _tap(t, 'live-review');
      await _tap(t, 'live-edit');
      await _tap(t, 'live-move-choice-moveHear');
      await _tap(t, 'live-review');
      expect(
        t.widget<Text>(key('live-preview-move')).data,
        FirstMove.moveHear.label,
      );
      expect(writes, isEmpty);
      await _tap(t, 'live-publish');
      final sent = writes.single;
      expect(sent['intent'], 'moveHear');
      expect(sent['kind'], 'reply');
      expect(sent['parent'], 'meeting');
      expect(sent['replyTo'], 'suggestion');
      expect(sent['body'], _words);
      expect(jsonEncode(sent), isNot(contains(_suggestion['body'])));
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Invite different first steps on an original post only', (
    t,
  ) async {
    final writes = await _open(t, const Size(390, 844), 1, false);
    await _tap(t, 'live-create');
    await _type(t, 'صاحبي عايزني أتكلم مكانه في الاجتماع. لو مكاني هتعمل إيه؟');
    await _tap(t, 'live-intent');
    await _tap(t, 'live-intent-invite');
    await _tap(t, 'live-review');
    expect(key('live-preview-invite'), findsOneWidget);
    expect(key('live-preview-move'), findsNothing);
    expect(writes, isEmpty);
    await _tap(t, 'live-publish');
    expect(writes.single['kind'], 'ask');
    expect(writes.single['intent'], 'invite');
    expect(writes.single.containsKey('parent'), isFalse);
    expect(writes.single.containsKey('quoteId'), isFalse);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final kind in ['daily', 'linked']) {
    testWidgets('A $kind story cannot also invite first steps', (t) async {
      final writes = await _open(t, const Size(390, 844), 1, false);
      if (kind == 'daily') {
        await _tap(t, 'live-daily');
      } else {
        await _tap(t, 'live-menu-meeting');
        await _tap(t, 'live-menu-quote-meeting');
      }
      await _tap(t, 'live-intent');
      expect(key('live-intent-listen'), findsOneWidget);
      expect(key('live-intent-invite'), findsNothing);
      expect(writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'The dedicated invitation can be changed without losing the draft',
    (t) async {
      final writes = await _open(t, const Size(1280, 900), 1, false);
      await _tap(t, 'live-feed-moves');
      await _tap(t, 'live-create-invite');
      await _type(t);
      await _tap(t, 'live-review');
      expect(key('live-preview-invite'), findsOneWidget);
      await _tap(t, 'live-edit');
      await _tap(t, 'live-intent');
      await _tap(t, 'live-intent-listen');
      await _tap(t, 'live-review');
      expect(key('live-preview-invite'), findsNothing);
      expect(t.widget<Text>(key('live-preview-text')).data, _words);
      await _tap(t, 'live-publish');
      expect(writes.single['intent'], 'listen');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('An invite in the feed opens an empty response to that post', (
    t,
  ) async {
    final writes = await _open(
      t,
      const Size(390, 844),
      1,
      false,
      posts: [
        {..._root, 'intent': 'invite'},
      ],
    );
    await _tap(t, 'live-move-write-meeting');
    expect(t.widget<TextField>(key('live-body')).controller!.text, isEmpty);
    await _tap(t, 'live-move-choice-moveOther');
    await _type(t, 'هقدّم طلب إننا نعرض الفكرة سوا عشان نساند بعض.');
    await _tap(t, 'live-review');
    await _tap(t, 'live-publish');
    expect(writes.single['kind'], 'reply');
    expect(writes.single['intent'], 'moveOther');
    expect(writes.single['parent'], 'meeting');
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'A change in another tab requires review again and an earlier choice stays public',
    (t) async {
      final earlier = List.filled(
        10,
        'هتكلم معاه بعيد عن الناس عشان ياخد راحته.',
      ).join(' ');
      final posts = <Json>[
        _root,
        _suggestion,
        {
          ..._suggestion,
          'id': 'before',
          'author_id': 'writer',
          'intent': 'moveTalk',
          'body': earlier,
          'created_at': '2026-06-02T09:00:00Z',
        },
      ];
      final writes = await _open(
        t,
        const Size(390, 844),
        1,
        false,
        posts: posts,
      );
      await _tap(t, 'live-menu-meeting');
      await _tap(t, 'live-menu-move-meeting');
      expect(key('live-move-previous'), findsOneWidget);
      final prior = find.descendant(
        of: key('live-move-previous'),
        matching: find.text(earlier),
      );
      expect(t.widget<Text>(prior).maxLines, 4);
      await _tap(t, 'live-move-previous-expand');
      expect(t.widget<Text>(prior).maxLines, isNull);
      await _tap(t, 'live-move-previous-expand');
      expect(key('live-move-choice-moveTalk'), findsNothing);
      expect(t.widget<TextField>(key('live-body')).controller!.text, isEmpty);
      await _tap(t, 'live-move-choice-moveHear');
      await _type(t);
      await _tap(t, 'live-review');
      posts.add({
        ..._suggestion,
        'id': 'newer',
        'author_id': 'writer',
        'intent': 'moveHelp',
        'body': 'هعرض عليه نتدرّب مع بعض قبلها عشان نجرّب.',
        'created_at': '2026-06-02T10:00:00Z',
      });
      await _refresh(t);
      expect(key('live-move-stale'), findsOneWidget);
      expect(t.widget<FilledButton>(key('live-publish')).onPressed, isNull);
      expect(writes, isEmpty);
      await _tap(t, 'live-edit');
      expect(key('live-move-choice-moveHelp'), findsNothing);
      expect(key('live-move-choice-moveTalk'), findsOneWidget);
      await _tap(t, 'live-review');
      await _tap(t, 'live-publish');
      expect(writes.single['op'], 'publish');
      expect(writes.single['id'], isNot(anyOf('before', 'newer')));
      expect(writes.single['intent'], 'moveHear');
      expect(writes.single['body'], _words);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final reason in ['withdrawal', 'block', 'lostTarget', 'switch']) {
    testWidgets('$reason revokes the first step and the source', (t) async {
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
      await _tap(t, 'live-open-meeting');
      await _tap(t, 'live-menu-suggestion');
      await _tap(t, 'live-menu-move-suggestion');
      await _tap(t, 'live-move-choice-moveHear');
      await _type(t);
      await _tap(t, 'live-review');
      expect(key('live-publish'), findsOneWidget);
      switch (reason) {
        case 'withdrawal':
          posts.removeLast();
        case 'block':
          blocked.add('peer');
        case 'lostTarget':
          posts[1] = {..._suggestion, 'reply_target_unavailable': true};
        case 'switch':
          viewer = 'another';
      }
      await _refresh(t);
      expect(key('live-publish'), findsNothing);
      expect(key('live-preview-text'), findsNothing);
      expect(find.text(_words), findsNothing);
      expect(writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
