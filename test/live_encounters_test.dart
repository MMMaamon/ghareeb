import 'dart:convert';

import 'package:flutter/material.dart';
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

const _alias = 'سحاب 630315';

Map<String, Object> _member(String id, String name, int avatar) => {
  'id': id,
  'name': name,
  'avatar': avatar,
  'created_at': '2026-03-01T07:00:00Z',
  'points': 0,
};

Map<String, Object> _entry(
  String id,
  String author,
  int minute,
  String text, {
  String? root,
  String? target,
}) => {
  'id': id,
  'author_id': author,
  'kind': root == null ? 'story' : 'reply',
  'topic': (root ?? id) == 'visit' ? 'relations' : 'work',
  'body': text,
  'created_at': DateTime.utc(2026, 3, 15, 12, minute).toIso8601String(),
  if (root != null) 'parent_id': root,
  if (target != null) 'reply_to': target,
  'helpful': 0,
  'voted': false,
};

class _Stories {
  bool withdrawn = false;
  bool blocked = false;

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    expect(request.method, 'GET');
    final speaker = _member('writer', _alias, 7);
    final data = {
      'signedIn': true,
      'me': _member('reader', 'ورق 150832', 1),
      'members': [
        speaker,
        _member('host', 'وتر 895311', 6),
        _member('other', 'موج 894123', 3),
      ],
      'blocked': [if (blocked) speaker],
      'posts': [
        _entry('visit', 'host', 1, 'صاحبي تعبان ومش عارف أساعده إزاي.'),
        if (!withdrawn)
          _entry('question', 'reader', 2, 'هو حابب حد يزوره؟', root: 'visit'),
        _entry(
          'offer',
          'writer',
          3,
          'ممكن نسأله الأول ونستأذن قبل الزيارة.',
          root: 'visit',
          target: 'question',
        ),
        _entry(
          'aside',
          'other',
          4,
          'أنا كنت بفكر آخد له كتاب.',
          root: 'visit',
          target: 'question',
        ),
        _entry(
          'return',
          'reader',
          5,
          'فعلاً، كده أحسن. هكلمه الأول.',
          root: 'visit',
          target: 'offer',
        ),
        _entry('ideas', 'host', 6, 'بنوصل آخر الاجتماع من غير ما الكل يتكلم.'),
        _entry(
          'round',
          'writer',
          7,
          'نجرب ندي كل واحد دقيقة في البداية؟',
          root: 'ideas',
        ),
        _entry('team', 'other', 8, 'واحد في الفريق قلقان من أول عرض ليه.'),
        _entry(
          'help',
          'writer',
          9,
          'ممكن تعرض عليه تتدربوا سوا.',
          root: 'team',
        ),
        _entry(
          'parallel',
          'reader',
          10,
          'أنا بتوتر من العروض برضه.',
          root: 'team',
        ),
        _entry(
          'self',
          'writer',
          11,
          'فكرة لنفسي.',
          root: 'team',
          target: 'help',
        ),
        _entry(
          'broken',
          'writer',
          12,
          'مقتطف ناقص.',
          root: 'team',
          target: 'missing',
        ),
        _entry(
          'orphan',
          'reader',
          13,
          'ردّ فقد سياقه.',
          root: 'team',
          target: 'broken',
        ),
      ],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<_Stories> _launch(
  WidgetTester t,
  Size size,
  double scale,
  bool dark,
) async {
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
  final api = _Stories();
  final client = MockClient(api.handle);
  addTearDown(client.close);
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
  await _press(t, 'live-feed-portraits');
  return api;
}

Future<void> _press(WidgetTester t, String name) async {
  final target = key(name);
  if (target.evaluate().isEmpty) {
    final page = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    await t.scrollUntilVisible(target, 200, scrollable: page);
    await t.pumpAndSettle();
  }
  if (target.hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: name);
  await t.tap(target);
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
      'Compare the same speaker across two topics and revisit a direct reply at $variant',
      (t) async {
        final api = await _launch(t, size, scale, dark);
        final chip = t.getRect(key('live-feed-portraits'));
        expect(chip.left, greaterThanOrEqualTo(12));
        expect(chip.right, lessThanOrEqualTo(size.width - 12));
        expect(key('live-contrast-writer'), findsOneWidget);
        expect(key('live-contrast-reader'), findsNothing);
        expect(key('live-dialogue-open-help'), findsOneWidget);
        expect(key('live-dialogue-open-offer'), findsOneWidget);
        expect(key('live-dialogue-line-offer-question'), findsOneWidget);
        for (final id in [
          'broken',
          'orphan',
          'self',
          'round',
          'parallel',
          'aside',
        ]) {
          expect(key('live-dialogue-open-$id'), findsNothing);
        }
        expect(find.textContaining(_alias), findsNothing);

        await saveReview(t, 'live-contrast-$variant');
        await _press(t, 'live-person-writer');
        await _press(t, 'live-profile-shared');
        expect(key('live-shared-visit'), findsOneWidget);
        expect(key('live-shared-team'), findsNothing);
        expect(key('live-dialogue-line-return-offer'), findsOneWidget);
        expect(key('live-dialogue-line-return-return'), findsOneWidget);
        expect(key('live-reply-offer'), findsOneWidget);
        expect(find.textContaining(_alias), findsNothing);
        await t.ensureVisible(key('live-profile-shared'));
        await t.pumpAndSettle();
        await saveReview(t, 'live-shared-$variant');
        await _press(t, 'live-dialogue-open-return');
        expect(key('live-thread-body-return'), findsOneWidget);
        expect(find.textContaining(_alias), findsNothing);
        await _press(t, 'live-thread-back');
        api.withdrawn = true;
        await _refresh(t);
        expect(key('live-shared-visit'), findsNothing);
        expect(find.text('مفيش ردود متاحة بينكم دلوقتي.'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Search can pin an older pair, withdrawal and block update discovery',
    (t) async {
      final api = await _launch(t, const Size(1100, 1600), 1, false);
      await _press(t, 'live-search-button');
      await t.enterText(key('live-search'), 'دقيقة');
      await t.pumpAndSettle();
      expect(key('live-dialogue-open-round'), findsOneWidget);
      expect(key('live-dialogue-open-offer'), findsOneWidget);
      api.withdrawn = true;
      await _refresh(t);
      expect(key('live-dialogue-open-offer'), findsNothing);
      expect(key('live-dialogue-open-help'), findsOneWidget);
      api.blocked = true;
      await _refresh(t);
      expect(key('live-contrast-writer'), findsNothing);
      expect(find.text('مفيش نتائج'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
