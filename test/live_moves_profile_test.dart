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
  'created_at': DateTime.utc(2026, 12, 19, 12, minute).toIso8601String(),
  if (root != null) 'parent_id': root,
  if (target != null) 'reply_to': target,
  if (style != null) 'intent': style,
  'helpful': 0,
  'voted': false,
};

const _initial = 'صاحبي زعلان عشان ما رديتش يومين. هتعمل إيه لو مكاني؟';
const _team = 'حد من الفريق بقى يسلّم شغله متأخر ومش عارف أكلمه إزاي.';
const _idea = 'أنا اتأخرت مرة، وزميلي عاتبني قدام الفريق كله.';
const _before = 'هقوله على انفراد إن العتاب قدام الناس ضايقني.';
const _now = 'هسأله إيه اللي حصل في غيابي، يمكن التأخير عطّل شغله.';
const _someoneElse = 'هستنى لما الاجتماع يخلص وأطلع أتمشى شوية.';
const _direct = 'هعرض عليه نقسّم الشغل لو محتاج مساعدة.';

class _Examples {
  bool removeSource = false, hidePeer = false, asWriter = false;
  bool removePast = false, direct = false;

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    expect(request.method, 'GET');
    final host = _member('host', _host, 6);
    final author = _member('writer', _writer, 7);
    final other = _member('other', _other, 3);
    final data = {
      'signedIn': true,
      'post_intents': true,
      'me': asWriter ? author : _member('reader', 'ورق 150832', 1),
      'members': [if (!asWriter) author, host, other],
      'blocked': [if (hidePeer) other],
      'posts': [
        _entry('plan', 'writer', 11, _initial, style: 'invite'),
        _entry('team', 'host', 1, _team, style: 'invite'),
        if (!removeSource) _entry('idea', 'other', 2, _idea, root: 'team'),
        if (!removePast)
          _entry(
            'before',
            'writer',
            3,
            _before,
            root: 'team',
            target: 'idea',
            style: 'moveTalk',
          ),
        _entry(
          'now',
          'writer',
          4,
          _now,
          root: 'team',
          target: 'idea',
          style: 'moveHear',
        ),
        if (direct)
          _entry(
            'direct',
            'writer',
            5,
            _direct,
            root: 'team',
            style: 'moveHelp',
          ),
        _entry(
          'else',
          'host',
          6,
          _someoneElse,
          root: 'team',
          target: 'idea',
          style: 'moveWait',
        ),
      ],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<_Examples> _launch(
  WidgetTester t,
  Size size,
  double scale,
  bool dark, {
  bool self = false,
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
  final api = _Examples()..asWriter = self;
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
  if (self) {
    await _press(t, 'live-tab-4');
    await _press(t, 'live-my-portrait');
  } else {
    await _press(t, 'live-open-plan');
    await _press(t, 'live-thread-speaker-plan');
  }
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
  expect(key('live-profile-invite'), findsNothing);
}

Future<void> _refresh(WidgetTester t) async {
  await t.pump(const Duration(seconds: 13));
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
      'Profile keeps the proposal, revision and exact context at $variant',
      (t) async {
        await _launch(t, size, scale, dark);
        expect(
          t.widget<ChoiceChip>(key('live-profile-moves')).selected,
          isTrue,
        );
        expect(key('live-profile-move-now'), findsOneWidget);
        for (final line in [
          _idea,
          _before,
          _now,
          'اختيار سابق',
          'أول خطوة مقترحة',
          'هتكلم معاه',
          'هسمع الأول',
        ]) {
          expect(find.textContaining(line), findsOneWidget);
        }
        for (final line in [_initial, _someoneElse, _team]) {
          expect(find.textContaining(line), findsNothing);
        }
        for (final action in ['impact', 'save', 'reply']) {
          expect(key('live-$action-now'), findsOneWidget);
          expect(key('live-$action-before'), findsNothing);
          expect(key('live-$action-idea'), findsNothing);
        }
        var top = 0.0;
        for (final id in ['idea', 'before', 'now']) {
          final next = t.getTopLeft(key('live-profile-move-open-$id')).dy;
          expect(next, greaterThan(top));
          top = next;
        }
        _masked();
        if (captureReview) {
          if (size.width == 320) {
            await t.ensureVisible(key('live-profile-move-open-idea'));
            await t.pumpAndSettle();
          }
          await saveReview(t, 'live-move-profile-$variant');
        }
        await _press(t, 'live-profile-move-context-now');
        expect(key('live-thread-speaker-now').hitTestable(), findsOneWidget);
        expect(key('live-thread-quote-now'), findsOneWidget);
        _masked();
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'A withdrawn choice and its exact source disappear without borrowing the post',
    (t) async {
      final api = await _launch(t, const Size(850, 1600), 1, false);
      api.removePast = true;
      await _refresh(t);
      expect(find.textContaining(_before), findsNothing);
      expect(find.text('اختيار سابق'), findsNothing);
      expect(find.textContaining(_now), findsOneWidget);
      api.removeSource = true;
      await _refresh(t);
      expect(find.text('مفيش اختيارات متاحة دلوقتي.'), findsOneWidget);
      expect(key('live-profile-move-now'), findsNothing);
      expect(find.textContaining(_team), findsNothing);
      expect(find.textContaining(_idea), findsNothing);
      await _press(t, 'live-profile-posts');
      expect(key('live-profile-moves'), findsNothing);
      expect(find.textContaining(_initial), findsOneWidget);
      expect(find.text('لو مكاني؟'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('The original speaker stays masked even after profile reveal', (
    t,
  ) async {
    await _launch(t, const Size(850, 1600), 1, false);
    await _press(t, 'live-profile-reveal');
    expect(find.text(_writer), findsOneWidget);
    expect(find.textContaining(_other), findsNothing);
    await _press(t, 'live-profile-move-open-idea');
    expect(key('live-thread-speaker-idea').hitTestable(), findsOneWidget);
    _masked();
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Own profile sorts by own proposals and drops blocked speakers', (
    t,
  ) async {
    final api = await _launch(t, const Size(850, 1900), 1, false, self: true);
    api.direct = true;
    await _refresh(t);
    expect(key('live-profile-invite'), findsOneWidget);
    expect(key('live-profile-move-direct'), findsOneWidget);
    expect(key('live-profile-move-now'), findsOneWidget);
    expect(find.textContaining(_direct), findsOneWidget);
    expect(find.textContaining(_team), findsOneWidget);
    expect(find.textContaining(_other), findsNothing);
    expect(
      t.getTopLeft(key('live-profile-move-direct')).dy,
      lessThan(t.getTopLeft(key('live-profile-move-now')).dy),
    );
    api.hidePeer = true;
    await _refresh(t);
    expect(key('live-profile-move-direct'), findsOneWidget);
    expect(key('live-profile-move-now'), findsNothing);
    expect(find.textContaining(_idea), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
