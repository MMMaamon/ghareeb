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

const _writer = 'سحاب 630315';
const _host = 'وتر 580741';
const _other = 'مدار 270381';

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
  String body, {
  String? root,
  String? target,
  String? style,
}) => {
  'id': id,
  'author_id': author,
  'kind': root == null ? 'story' : 'reply',
  'topic': (root ?? id) == 'team' ? 'work' : 'relations',
  'body': body,
  'created_at': DateTime.utc(2026, 3, 15, 12, minute).toIso8601String(),
  if (root != null) 'parent_id': root,
  if (target != null) 'reply_to': target,
  if (style != null) 'intent': style,
  'helpful': 0,
  'voted': false,
};

class _Replies {
  bool hidePeer = false, removeSource = false, removeFeedback = false;

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    expect(request.method, 'GET');
    final peer = _member('other', _other, 3);
    final data = {
      'signedIn': true,
      'post_intents': true,
      'me': _member('reader', 'ورق 150832', 1),
      'members': [
        _member('writer', _writer, 7),
        _member('host', _host, 6),
        peer,
      ],
      'blocked': [if (hidePeer) peer],
      'posts': [
        // The reader sees a response to the writer's own public post.
        _entry('plan', 'writer', 10, 'حد قاطع زميلي. قرّرت أكمّل كلامه مكانه.'),
        if (!removeFeedback)
          _entry(
            'opinion',
            'other',
            11,
            'طب ما تسأله لو حابب يكمّل بنفسه؟',
            root: 'plan',
            style: 'disagree',
          ),
        _entry('aside', 'reader', 12, 'أنا بتوتر في الاجتماعات.', root: 'plan'),
        _entry(
          'earlier',
          'writer',
          13,
          'هلحق أقوله بعد الاجتماع.',
          root: 'plan',
          target: 'opinion',
        ),
        _entry(
          'again',
          'writer',
          14,
          'فعلاً، طلبت نسمعه. كمّل فكرته بنفسه.',
          root: 'plan',
          target: 'opinion',
          style: 'rethink',
        ),
        // A later but unrelated reply is not a continuation.
        _entry(
          'parallel',
          'writer',
          15,
          'المرة الجاية الاجتماع بدري.',
          root: 'plan',
        ),
        // The exchange below belongs to a third person's discussion. Its
        // middle speaker is neither the host nor the owner of the profile.
        _entry('team', 'host', 1, 'حد جديد بدأ شغل معانا.'),
        if (!removeSource)
          _entry('source', 'host', 2, 'عايزين نستقبله كويس.', root: 'team'),
        _entry(
          'idea',
          'writer',
          3,
          'نعرّفه بالناس كلها أول يوم؟',
          root: 'team',
          target: 'source',
          style: 'ask',
        ),
        _entry(
          'peer',
          'other',
          4,
          'أنا اتوترت لما ده حصل معايا.',
          root: 'team',
          target: 'idea',
          style: 'relate',
        ),
        _entry(
          'change',
          'writer',
          5,
          'إيه رأيك نبدأ بفريقه بس؟',
          root: 'team',
          target: 'peer',
        ),
        _entry(
          'broken',
          'writer',
          16,
          'مشاركة اختفى أصلها.',
          root: 'team',
          target: 'no-such-id',
        ),
        _entry(
          'orphan',
          'host',
          17,
          'سؤال من غير سياق.',
          root: 'team',
          target: 'broken',
        ),
        _entry(
          'lost',
          'writer',
          18,
          'رد بلا سياق.',
          root: 'team',
          target: 'orphan',
        ),
      ],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<_Replies> _launch(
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
  final api = _Replies();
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
  await _press(t, 'live-open-plan');
  await _press(t, 'live-thread-speaker-plan');
  await _press(t, 'live-profile-after');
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

void _masked() {
  for (final name in [_writer, _host, _other]) {
    expect(find.textContaining(name), findsNothing);
  }
  expect(find.byType(PersonaAvatar), findsNothing);
  expect(key('live-profile-invite'), findsNothing);
  expect(key('live-profile-line-aside'), findsNothing);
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
    testWidgets('Find the latest exact return to a post at $variant', (
      t,
    ) async {
      await _launch(t, size, scale, dark);
      expect(find.text('رجع وردّ'), findsOneWidget);
      expect(find.text('موقف 1 من 2'), findsOneWidget);
      expect(key('live-profile-line-earlier'), findsNothing);
      expect(key('live-profile-line-parallel'), findsNothing);
      expect(key('live-profile-line-lost'), findsNothing);
      expect(key('live-profile-style-opinion'), findsOneWidget);
      expect(key('live-profile-style-again'), findsOneWidget);
      expect(key('live-reply-again'), findsOneWidget);
      _masked();
      double top = 0;
      for (final id in ['plan', 'opinion', 'again']) {
        final y = t.getTopLeft(key('live-profile-line-$id')).dy;
        expect(y, greaterThan(top));
        top = y;
      }
      if (captureReview) {
        await t.ensureVisible(key('live-profile-after'));
        await t.pumpAndSettle();
      }
      await saveReview(t, 'live-return-$variant');
      await _press(t, 'live-profile-line-again');
      expect(key('live-thread-speaker-again').hitTestable(), findsOneWidget);
      expect(key('live-thread-quote-again'), findsOneWidget);
      _masked();
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Keep the direct peer and drop broken chains on refresh', (
    t,
  ) async {
    final api = await _launch(t, const Size(850, 1600), 1, false);
    await _press(t, 'live-profile-next');
    for (final id in ['idea', 'peer', 'change']) {
      expect(key('live-profile-line-$id'), findsOneWidget);
    }
    expect(key('live-profile-line-source'), findsNothing);
    expect(key('live-profile-line-plan'), findsNothing);
    expect(key('live-profile-line-lost'), findsNothing);
    expect(key('live-reply-change'), findsOneWidget);
    _masked();
    api.removeSource = true;
    await t.pump(const Duration(seconds: 13));
    await t.pumpAndSettle();
    expect(key('live-profile-line-change'), findsNothing);
    expect(key('live-profile-next'), findsNothing);
    expect(key('live-profile-line-again'), findsOneWidget);
    api.removeFeedback = true;
    await t.pump(const Duration(seconds: 13));
    await t.pumpAndSettle();
    expect(key('live-profile-line-again'), findsNothing);
    expect(find.text('مفيش حوار كامل متاح دلوقتي.'), findsOneWidget);
    _masked();
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Blocking a peer removes excerpts without exposing aliases', (
    t,
  ) async {
    final api = await _launch(t, const Size(850, 1600), 1, false);
    api.hidePeer = true;
    await t.pump(const Duration(seconds: 13));
    await t.pumpAndSettle();
    expect(key('live-profile-line-opinion'), findsNothing);
    expect(key('live-profile-line-again'), findsNothing);
    expect(key('live-profile-line-change'), findsNothing);
    expect(find.text('مفيش حوار كامل متاح دلوقتي.'), findsOneWidget);
    _masked();
    await _press(t, 'live-profile-posts');
    expect(key('live-profile-after'), findsNothing);
    expect(key('live-profile-line-plan'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
