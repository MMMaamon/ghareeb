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
}) => {
  'id': id,
  'author_id': author,
  'kind': root == null ? 'story' : 'reply',
  'topic': (root ?? id) == 'team' ? 'work' : 'relations',
  'body': body,
  'created_at': DateTime.utc(2026, 3, 15, 12, minute).toIso8601String(),
  if (root != null) 'parent_id': root,
  if (target != null) 'reply_to': target,
  'helpful': 0,
  'voted': false,
};

class _Exchanges {
  bool withdrawn = false;

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    expect(request.method, 'GET');
    final data = {
      'signedIn': true,
      'me': _member('reader', 'ورق 150832', 1),
      'members': [
        _member('writer', _writer, 7),
        _member('host', _host, 6),
        _member('other', _other, 0),
      ],
      'posts': [
        _entry(
          'ask',
          'writer',
          12,
          'في أول شغل ليا زميل خصص لي ربع ساعة كل يوم للأسئلة. تحب تجرّب ده معاه؟',
          root: 'team',
        ),
        _entry(
          'team',
          'host',
          11,
          'معانا حد جديد في الفريق، وكل ما يحتاج يسأل بيعتذر الأول.',
        ),
        _entry(
          'closing',
          'host',
          9,
          'هقترح عليه كده، شكرًا.',
          root: 'visit',
          target: 'return',
        ),
        _entry(
          'return',
          'writer',
          8,
          'يبقى أروح أنا له المرة دي ونتمشى جنبه.',
          root: 'visit',
          target: 'feedback',
        ),
        if (!withdrawn)
          _entry(
            'feedback',
            'host',
            7,
            'محتاج يخرج، بس الطريق طويل عليه.',
            root: 'visit',
            target: 'answer',
          ),
        _entry(
          'aside',
          'other',
          6,
          'فيه حديقة هادية قريبة مني.',
          root: 'visit',
          target: 'answer',
        ),
        _entry(
          'answer',
          'writer',
          5,
          'سألته لو حابب يخرج ولا يفضل في البيت؟',
          root: 'visit',
          target: 'question',
        ),
        _entry(
          'question',
          'host',
          4,
          'بحس إني بضغط عليه لما أعزمه نخرج.',
          root: 'visit',
          target: 'prior',
        ),
        _entry(
          'prior',
          'writer',
          3,
          'وإيه اللي مانعكم تتقابلوا؟',
          root: 'visit',
        ),
        _entry('visit', 'host', 2, 'وحشني صاحبي وبقالنا فترة مش بنتقابل.'),
      ],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<_Exchanges> _launch(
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
  final api = _Exchanges();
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
  await _press(t, 'live-open-team');
  await _press(t, 'live-thread-speaker-ask');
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
    testWidgets('A masked speaker across discussions at $variant', (t) async {
      await _launch(t, size, scale, dark);
      expect(key('live-profile-line-ask'), findsOneWidget);
      expect(key('live-profile-line-answer'), findsNothing);
      _masked();
      await saveReview(t, 'live-exchanges-$variant');
      await _press(t, 'live-profile-next');
      expect(key('live-profile-line-answer'), findsOneWidget);
      expect(key('live-profile-line-ask'), findsNothing);
      await _press(t, 'live-profile-previous');
      expect(key('live-profile-line-ask'), findsOneWidget);
      await _press(t, 'live-profile-after');
      expect(key('live-profile-next'), findsNothing);
      for (final id in ['question', 'answer', 'feedback', 'return']) {
        expect(key('live-profile-line-$id'), findsOneWidget);
      }
      expect(key('live-profile-line-prior'), findsNothing);
      expect(key('live-profile-line-closing'), findsNothing);
      expect(key('live-reply-return'), findsOneWidget);
      _masked();
      if (captureReview) {
        await t.ensureVisible(key('live-profile-after'));
        await t.pumpAndSettle();
      }
      await saveReview(t, 'live-after-$variant');
      await _press(t, 'live-profile-more');
      double last = 0;
      for (final id in [
        'visit',
        'prior',
        'question',
        'answer',
        'feedback',
        'return',
        'closing',
      ]) {
        final top = t.getTopLeft(key('live-profile-line-$id')).dy;
        expect(top, greaterThan(last));
        last = top;
      }
      expect(key('live-reply-return'), findsOneWidget);
      _masked();
      await _press(t, 'live-profile-more');
      expect(key('live-profile-line-closing'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('A withdrawn turn breaks the previous exchange on refresh', (
    t,
  ) async {
    final api = await _launch(t, const Size(850, 1600), 1, false);
    await _press(t, 'live-profile-after');
    await _press(t, 'live-profile-more');
    expect(key('live-profile-line-feedback'), findsOneWidget);
    api.withdrawn = true;
    await t.pump(const Duration(seconds: 13));
    await t.pumpAndSettle();
    // The earlier direct three turns still form a complete exchange.
    // Losing the later bridge must drop every subsequent link, not history.
    expect(key('live-profile-after'), findsOneWidget);
    for (final id in ['prior', 'question', 'answer']) {
      expect(key('live-profile-line-$id'), findsOneWidget);
    }
    expect(key('live-profile-more'), findsNothing);
    expect(key('live-profile-line-feedback'), findsNothing);
    expect(key('live-profile-line-return'), findsNothing);
    expect(key('live-profile-line-closing'), findsNothing);
    _masked();
    await t.pumpWidget(const SizedBox.shrink());
  });
}
