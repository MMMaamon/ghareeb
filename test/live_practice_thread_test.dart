import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

const _owner = 'ورق 839554';
const _speaker = 'وتر 272512';
const _friend = 'مدار 156387';
const _opening = 'زميلي اتلخبط في الاجتماع. أكمل كلامه ولا أستنى؟';
const _suggestion = 'هسأله قبل الاجتماع لو حابب أساعده لما يتلخبط.';
const _action = 'اتفقنا على إشارة صغيرة قبل العرض.';
const _result = 'لما شاور لي فتحت الملاحظات، وهو كمّل لوحده.';
const _another = 'سألت صاحبتي تحب نراجع سوا قبل كلامها.';
const _response = 'طلبت أسمعها للآخر وأقول رأيي بعدين.';
const _later = 'هستنى لحد ما يطلب مني المساعدة بنفسه.';
const _linked = 'أخويا بيمر بموقف قريب في المدرسة، وعايز يحلّه بنفسه.';
const _prefix = 'live-thread-practices';

Json _person(String id, String alias, int avatar) => {
  'id': id,
  'name': alias,
  'avatar': avatar,
  'points': 0,
  'created_at': '2026-04-08T06:00:00Z',
};
Json _entry(
  String id,
  String author,
  int m,
  String body, {
  String? parent,
  String? source,
  bool detached = false,
  String? intent,
  String? to,
  String topic = 'relations',
}) => {
  'id': id,
  'author_id': author,
  'kind': parent == null ? 'story' : 'reply',
  'topic': topic,
  'body': body,
  'created_at': DateTime.utc(2026, 5, 9, 9, m).toIso8601String(),
  if (intent != null) 'intent': intent,
  if (to != null) 'reply_to': to,
  'voted': false,
  'helpful': 0,
  if (parent != null) 'parent_id': parent,
  if (detached)
    'quote_unavailable': true
  else if (source != null)
    'quote_id': source,
};

class _PracticeApi {
  bool loaded = false;
  bool unlinked = false;
  bool withdrawn = false;
  bool removedTarget = false;
  bool blocked = false;
  bool hideSelfStory = false;
  String viewer = 'reader';
  int writes = 0;

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method != 'GET') writes++;
    final speaker = _person('speaker', _speaker, 5);
    final data = {
      'signedIn': true,
      'post_intents': true,
      'me': _person(viewer, 'سحاب 191800', 6),
      'members': [
        _person('owner', _owner, 4),
        speaker,
        _person('friend', _friend, 1),
      ],
      'blocked': [if (blocked) speaker],
      'posts': [
        if (viewer == 'replacement')
          _entry('fresh', 'owner', 11, 'موقف من حساب تاني.'),
        if (loaded && viewer == 'reader') ...[
          // Another member tried the same person's earlier choice.
          _entry(
            'other',
            'friend',
            10,
            '$_another\n\n$_response',
            source: 'proposal',
            intent: 'didTry',
            detached: unlinked,
          ),
          if (!hideSelfStory)
            _entry(
              'own',
              'speaker',
              9,
              '$_action\n\n$_result',
              source: 'proposal',
              intent: 'didAdjust',
              topic: 'work',
              detached: unlinked,
            ),
          // A conventional linked story and a practice on a different
          // choice must both stay out of the selected practice list.
          _entry('link', 'friend', 8, _linked, source: 'proposal'),
          _entry(
            'new',
            'friend',
            7,
            'سكتّ وسيبته يتكلم.\n\nقال لي إنه كان محتاج مساعدة.',
            source: 'later',
            intent: 'didRethink',
          ),
        ],
        _entry(
          'later',
          'speaker',
          5,
          _later,
          parent: 'opening',
          to: 'comment',
          intent: 'moveWait',
        ),
        if (!withdrawn)
          _entry(
            'proposal',
            'speaker',
            3,
            _suggestion,
            parent: 'opening',
            to: 'comment',
            intent: 'moveHear',
          ),
        if (!removedTarget)
          _entry(
            'comment',
            'owner',
            2,
            'هو مش حابب حد يتكلّم مكانه.',
            parent: 'opening',
          ),
        _entry('opening', 'owner', 1, _opening),
      ],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<_PracticeApi> _launch(
  WidgetTester t, {
  Size size = const Size(840, 1600),
  double scale = 1,
  bool dark = false,
  bool fromStory = false,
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
  final api = _PracticeApi()..loaded = fromStory;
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
  await _press(t, fromStory ? 'live-open-other' : 'live-open-opening');
  expect(key('live-thread'), findsOneWidget);
  if (!fromStory) {
    expect(key('$_prefix-proposal'), findsNothing);
    api.loaded = true;
    await _poll(t);
  }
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
    await Scrollable.ensureVisible(t.element(target), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _poll(WidgetTester t) async {
  await t.pump(const Duration(seconds: 13));
  await t.pumpAndSettle();
}

void _masked() {
  for (final name in [_speaker, _owner, _friend]) {
    expect(find.textContaining(name), findsNothing);
  }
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
      'From an exact previous move to its experience and back at $variant',
      (t) async {
        final api = await _launch(t, size: size, scale: scale, dark: dark);
        await _press(t, '$_prefix-proposal');
        expect(key('$_prefix-sheet'), findsOneWidget);
        expect(
          find.descendant(
            of: key('$_prefix-source'),
            matching: find.text(_suggestion),
          ),
          findsOneWidget,
        );
        expect(key('$_prefix-open-new'), findsNothing);
        expect(key('$_prefix-open-link'), findsNothing);
        expect(key('$_prefix-open-other'), findsOneWidget);
        _masked();
        await saveReview(t, 'live-practice-thread-$variant');
        await _press(t, '$_prefix-open-other');
        expect(key('$_prefix-sheet'), findsNothing);
        final body = key('live-thread-body-other');
        expect(body, findsOneWidget);
        for (final passage in [_another, _response]) {
          expect(
            find.descendant(of: body, matching: find.textContaining(passage)),
            findsOneWidget,
          );
        }
        _masked();
        await _press(t, 'live-bridge-source-other');
        expect(
          find.descendant(
            of: key('live-thread-entry-proposal'),
            matching: key('live-thread-share-reply'),
          ),
          findsOneWidget,
        );
        _masked();
        await _press(t, 'live-thread-back');
        expect(key('live-thread'), findsNothing);
        expect(api.writes, 0);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'A source author can show their own result without mixing ordinary stories',
    (t) async {
      final api = await _launch(t);
      await _press(t, '$_prefix-proposal');
      expect(find.text('تجربة صاحب الخطوة'), findsOneWidget);
      expect(find.text('تجربة شخص تاني'), findsOneWidget);
      _masked();
      expect(
        t.getTopLeft(key('$_prefix-open-other')).dy,
        lessThan(t.getTopLeft(key('$_prefix-open-own')).dy),
      );
      await _press(t, '$_prefix-open-own');
      expect(key('live-thread-body-own'), findsOneWidget);
      await _press(t, 'live-bridge-source-own');
      await _press(t, 'live-related-proposal');
      expect(key('live-related-open-link'), findsOneWidget);
      expect(key('live-related-open-own'), findsNothing);
      expect(key('live-related-open-other'), findsNothing);
      await _press(t, 'live-related-close');
      await _press(t, 'live-thread-mask');
      await _press(t, '$_prefix-proposal');
      expect(
        find.descendant(
          of: key('$_prefix-sheet'),
          matching: find.textContaining(_speaker),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: key('$_prefix-sheet'),
          matching: find.textContaining(_friend),
        ),
        findsOneWidget,
      );
      api.hideSelfStory = true;
      await _poll(t);
      expect(key('$_prefix-open-other'), findsOneWidget);
      expect(key('$_prefix-open-own'), findsNothing);
      expect(
        find.descendant(
          of: key('$_prefix-sheet'),
          matching: find.textContaining(_speaker),
        ),
        findsNothing,
      );
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('A post keeps its action and result but drops the link live', (
    t,
  ) async {
    final api = await _launch(t, fromStory: true);
    await _press(t, 'live-bridge-source-other');
    await _press(t, '$_prefix-proposal');
    await _press(t, '$_prefix-open-other');
    expect(key('live-thread-body-other'), findsOneWidget);
    api.unlinked = true;
    await _poll(t);
    expect(key('live-bridge-source-other'), findsNothing);
    expect(find.text(_suggestion), findsNothing);
    expect(find.textContaining(_another), findsOneWidget);
    expect(find.textContaining(_response), findsOneWidget);
    await _press(t, 'live-thread-back');
    expect(key('live-thread'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('A later move by the same speaker has its own results', (
    t,
  ) async {
    await _launch(t);
    await _press(t, '$_prefix-later');
    expect(key('$_prefix-open-new'), findsOneWidget);
    expect(key('$_prefix-open-own'), findsNothing);
    expect(key('$_prefix-open-other'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final change in ['withdraw', 'target', 'block', 'unlink', 'switch']) {
    testWidgets(
      'A live $change removes the relationship without a sibling fallback',
      (t) async {
        final api = await _launch(t);
        await _press(t, '$_prefix-proposal');
        expect(key('$_prefix-open-other'), findsOneWidget);
        switch (change) {
          case 'withdraw':
            api.withdrawn = true;
          case 'target':
            api.removedTarget = true;
          case 'block':
            api.blocked = true;
          case 'unlink':
            api.unlinked = true;
          case 'switch':
            api.viewer = 'replacement';
        }
        await _poll(t);
        expect(key('$_prefix-open-own'), findsNothing);
        expect(key('$_prefix-open-other'), findsNothing);
        expect(key('$_prefix-open-new'), findsNothing);
        expect(key('$_prefix-source'), findsNothing);
        expect(key('$_prefix-proposal'), findsNothing);
        expect(find.textContaining(_result), findsNothing);
        expect(find.textContaining(_response), findsNothing);
        if (change == 'switch') {
          expect(key('live-home'), findsOneWidget);
          expect(key('$_prefix-sheet'), findsNothing);
          expect(key('live-thread'), findsNothing);
        }
        expect(api.writes, 0);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
