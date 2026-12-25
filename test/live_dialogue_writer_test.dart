import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/reply_style.dart';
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
  'intent': 'ask',
  'body': 'ممكن تسأله عايز يتكلم بنفسه ولا محتاج مساعدة؟',
  'created_at': '2026-06-01T12:00:00Z',
};
const _words = 'إيه اللي خلّاك تقرّر تتكلّم مكانه؟ كان قلقان من إيه؟';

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
    testWidgets('Ask the specific post author in a public reply at $variant', (
      t,
    ) async {
      final writes = await _open(t, size, scale, dark);
      await _tap(t, 'live-menu-meeting');
      await _tap(t, 'live-menu-ask-meeting');
      final chip = key('live-reply-style-ask');
      expect(t.widget<ChoiceChip>(chip).selected, isTrue);
      expect(t.widget<TextField>(key('live-body')).controller!.text, isEmpty);
      expect(find.text('اسأل عن تفصيلة'), findsOneWidget);
      expect(find.textContaining('مدار 10203'), findsNothing);
      await _tap(t, 'live-review');
      expect(key('live-publish'), findsNothing);
      await _type(t);
      await t.ensureVisible(chip);
      await t.pumpAndSettle();
      await saveReview(t, 'live-dialogue-write-$variant');
      await _tap(t, 'live-review');
      expect(
        t.widget<Text>(key('live-preview-style')).data,
        ReplyStyle.ask.label,
      );
      expect(t.widget<Text>(key('live-preview-text')).data, _words);
      expect(writes, isEmpty);
      await _tap(t, 'live-publish');
      final sent = writes.single;
      expect(sent['intent'], 'ask');
      expect(sent['kind'], 'reply');
      expect(sent['parent'], 'meeting');
      expect(sent['body'], _words);
      expect(sent.containsKey('replyTo'), isFalse);
      expect(sent.containsKey('quoteId'), isFalse);
      expect(jsonEncode(sent), isNot(contains(_root['body'])));
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'Quick question targets an update without creating another update',
    (t) async {
      final writes = await _open(
        t,
        const Size(1280, 900),
        1,
        false,
        posts: [
          _root,
          {..._suggestion, 'author_id': 'owner', 'intent': 'tried'},
        ],
      );
      await _tap(t, 'live-open-meeting');
      await _tap(t, 'live-ask-suggestion');
      expect(
        t.widget<ChoiceChip>(key('live-reply-style-ask')).selected,
        isTrue,
      );
      await _type(t);
      await _tap(t, 'live-review');
      await _tap(t, 'live-publish');
      final sent = writes.single;
      expect(sent['intent'], 'ask');
      expect(sent['kind'], 'reply');
      expect(sent['parent'], 'meeting');
      expect(sent['replyTo'], 'suggestion');
      expect(sent['body'], _words);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Disagree with a reply, review and opt out without losing the text',
    (t) async {
      final writes = await _open(t, const Size(390, 844), 1, false);
      await _tap(t, 'live-open-meeting');
      await _tap(t, 'live-menu-suggestion');
      await _tap(t, 'live-menu-disagree-suggestion');
      expect(find.textContaining('كنت هتعمل إيه مكانه وليه؟'), findsOneWidget);
      expect(
        t.widget<ChoiceChip>(key('live-reply-style-disagree')).selected,
        isTrue,
      );
      const text = 'كنت هسيبه يتكلم الأول عشان يتعوّد ياخد فرصة ويجرّب.';
      await _type(t, text);
      await _tap(t, 'live-review');
      expect(
        t.widget<Text>(key('live-preview-style')).data,
        ReplyStyle.disagree.label,
      );
      await _tap(t, 'live-edit');
      await _tap(t, 'live-reply-style-disagree');
      expect(find.textContaining('كنت هتعمل إيه مكانه وليه؟'), findsNothing);
      await _tap(t, 'live-review');
      expect(key('live-preview-style'), findsNothing);
      await _tap(t, 'live-publish');
      expect(writes.single.containsKey('intent'), isFalse);
      expect(writes.single['replyTo'], 'suggestion');
      expect(writes.single['body'], text);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Read the entire question and answer with just my own words', (
    t,
  ) async {
    final question = List.filled(9, _suggestion['body']).join(' ');
    final writes = await _open(
      t,
      const Size(390, 844),
      1,
      false,
      posts: [
        _root,
        {..._suggestion, 'body': question},
      ],
    );
    await _tap(t, 'live-open-meeting');
    await _tap(t, 'live-reply-suggestion');
    expect(find.text('السؤال اللي بتردّ عليه'), findsOneWidget);
    final source = find.descendant(
      of: key('live-composer'),
      matching: find.text(question),
    );
    expect(t.widget<Text>(source).maxLines, 4);
    await _tap(t, 'live-source-expand');
    expect(t.widget<Text>(source).maxLines, isNull);
    await _tap(t, 'live-source-expand');
    const answer = 'سألته قبل الاجتماع وكان حابب نبدأ سوا.';
    await _type(t, answer);
    await _tap(t, 'live-review');
    expect(find.text('السؤال اللي بتردّ عليه'), findsOneWidget);
    expect(writes, isEmpty);
    await _tap(t, 'live-publish');
    expect(writes.single['body'], answer);
    expect(writes.single['replyTo'], 'suggestion');
    expect(writes.single.containsKey('intent'), isFalse);
    expect(jsonEncode(writes), isNot(contains(question)));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'No directed shortcuts on my own words or a reply with hidden context',
    (t) async {
      await _open(
        t,
        const Size(1280, 1100),
        1,
        false,
        posts: [
          {..._root, 'author_id': 'writer'},
          {..._suggestion, 'reply_target_unavailable': true},
        ],
      );
      await _tap(t, 'live-open-meeting');
      for (final id in ['meeting', 'suggestion']) {
        expect(key('live-ask-$id'), findsNothing);
        await _tap(t, 'live-menu-$id');
        expect(key('live-menu-ask-$id'), findsNothing);
        expect(key('live-menu-disagree-$id'), findsNothing);
        await t.tapAt(const Offset(2, 2));
        await t.pumpAndSettle();
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final reason in ['withdrawal', 'block', 'lostTarget', 'switch']) {
    testWidgets('$reason revokes the directed reply and the source', (t) async {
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
      await _tap(t, 'live-menu-ask-suggestion');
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
