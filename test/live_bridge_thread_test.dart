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
const _first = 'مدار 156387';
const _second = 'أفق 454623';
const _opening = 'أخويا اتضايق لما صحّحت له كلامه قدّام صحابه.';
const _suggestion = 'بتفرق معايا لما حد يستنى لحد ما نبقى لوحدنا ويكلّمني.';
const _visitor =
    'زميلي نسي معلومة في العرض. استنيت لما خلّص، وسألته بهدوء لو حابب يضيفها.';
const _neighbor = 'صحّحت لصاحبي قدّام ناس، وبعدها اعتذرت له قدّام نفس الناس.';
const _direct = 'أنا وأخويا اتفقنا على إشارة بينا لو نسينا حاجة.';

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
  String topic = 'relations',
}) => {
  'id': id,
  'author_id': author,
  'kind': parent == null ? 'story' : 'reply',
  'topic': topic,
  'body': body,
  'created_at': '2026-05-09T09:0$m:00Z',
  'voted': false,
  'helpful': 0,
  if (parent != null) 'parent_id': parent,
  if (detached)
    'quote_unavailable': true
  else if (source != null)
    'quote_id': source,
};

class _RelatedApi {
  bool loaded = false;
  bool unlinked = false;
  bool withdrawn = false;
  bool blocked = false;
  String viewer = 'reader';
  int writes = 0;

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method != 'GET') writes++;
    final speaker = _person('speaker', _speaker, 5);
    final data = {
      'signedIn': true,
      'me': _person(viewer, 'سحاب 191800', 6),
      'members': [
        _person('owner', _owner, 4),
        speaker,
        _person('first', _first, 1),
        _person('second', _second, 3),
      ],
      'blocked': [if (blocked) speaker],
      'posts': [
        if (viewer == 'replacement')
          _entry('fresh', 'owner', 6, 'موقف من حساب تاني.'),
        // The new account sees the original thread but not the two linked
        // stories from the old account's snapshot. Detect any stale text.
        if (loaded && viewer == 'reader') ...[
          _entry(
            'first',
            'first',
            5,
            _visitor,
            source: 'suggestion',
            topic: 'work',
            detached: unlinked,
          ),
          _entry(
            'second',
            'second',
            4,
            _neighbor,
            source: 'suggestion',
            detached: unlinked,
          ),
          _entry('direct', 'speaker', 3, _direct, source: 'opening'),
        ],
        if (!withdrawn)
          _entry('suggestion', 'speaker', 2, _suggestion, parent: 'opening'),
        _entry('opening', 'owner', 1, _opening),
      ],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<_RelatedApi> _launch(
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
  final api = _RelatedApi()..loaded = fromStory;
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
  await _press(t, fromStory ? 'live-open-first' : 'live-open-opening');
  expect(key('live-thread'), findsOneWidget);
  if (!fromStory) {
    expect(key('live-related-opening'), findsNothing);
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
  for (final name in [_speaker, _owner, _first, _second]) {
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
      'Same reply, different behavior, and one step back at $variant',
      (t) async {
        final api = await _launch(t, size: size, scale: scale, dark: dark);
        await _press(t, 'live-related-suggestion');
        expect(key('live-related-sheet'), findsOneWidget);
        expect(
          find.descendant(
            of: key('live-related-source'),
            matching: find.text(_suggestion),
          ),
          findsOneWidget,
        );
        expect(key('live-related-open-direct'), findsNothing);
        expect(key('live-related-open-first'), findsOneWidget);
        _masked();
        await saveReview(t, 'live-bridge-thread-$variant');
        await _press(t, 'live-related-open-first');
        expect(key('live-thread-body-first'), findsOneWidget);
        expect(key('live-related-sheet'), findsNothing);
        _masked();
        await _press(t, 'live-bridge-source-first');
        expect(key('live-thread-body-suggestion'), findsOneWidget);
        expect(key('live-thread-share-reply'), findsOneWidget);
        await _press(t, 'live-thread-back');
        expect(key('live-thread'), findsNothing);
        expect(api.writes, 0);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets(
    'From a linked story, returning through its source does not stack another copy',
    (t) async {
      await _launch(t, fromStory: true);
      await _press(t, 'live-bridge-source-first');
      await _press(t, 'live-related-suggestion');
      await _press(t, 'live-related-open-first');
      expect(key('live-thread-body-first'), findsOneWidget);
      await _press(t, 'live-thread-back');
      expect(key('live-thread'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'Root and reply links do not mix and the sheet follows the nickname setting',
    (t) async {
      await _launch(t);
      await _press(t, 'live-related-opening');
      expect(key('live-related-open-direct'), findsOneWidget);
      expect(key('live-related-open-first'), findsNothing);
      expect(key('live-related-open-second'), findsNothing);
      _masked();
      await _press(t, 'live-related-close');
      await _press(t, 'live-thread-mask');
      await _press(t, 'live-related-suggestion');
      expect(
        find.descendant(
          of: key('live-related-sheet'),
          matching: find.textContaining(_first),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: key('live-related-sheet'),
          matching: find.textContaining(_second),
        ),
        findsOneWidget,
      );
      expect(
        t.getTopLeft(key('live-related-open-first')).dy,
        lessThan(t.getTopLeft(key('live-related-open-second')).dy),
      );
      await _press(t, 'live-related-close');
      expect(key('live-thread-body-opening'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  for (final change in ['withdraw', 'block', 'unlink', 'switch']) {
    testWidgets(
      'A live $change clears all context even with the related sheet open',
      (t) async {
        final api = await _launch(t);
        await _press(t, 'live-related-suggestion');
        expect(key('live-related-open-first'), findsOneWidget);
        switch (change) {
          case 'withdraw':
            api.withdrawn = true;
          case 'block':
            api.blocked = true;
          case 'unlink':
            api.unlinked = true;
          case 'switch':
            api.viewer = 'replacement';
        }
        await _poll(t);
        expect(key('live-related-open-first'), findsNothing);
        expect(key('live-related-open-second'), findsNothing);
        expect(key('live-related-source'), findsNothing);
        expect(key('live-related-suggestion'), findsNothing);
        expect(find.text(_visitor), findsNothing);
        expect(find.text(_neighbor), findsNothing);
        if (change == 'switch') {
          expect(key('live-home'), findsOneWidget);
          expect(key('live-related-sheet'), findsNothing);
          expect(key('live-thread'), findsNothing);
          expect(find.text('موقف من حساب تاني.'), findsOneWidget);
        }
        expect(api.writes, 0);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
