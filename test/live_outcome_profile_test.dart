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

const _plan = 'زميلي اتقاطع في الاجتماع، فكمّلت كلامه بداله.';
const _opinion = 'طب ما تسأله لو حابب يكمّل بنفسه؟';
const _repaired = 'اعتذرت له وسألته. طلبنا نسمعه وكمّل فكرته بنفسه.';
const _team = 'حد جديد بدأ شغل معانا. نستقبله إزاي؟';
const _idea = 'إيه رأيك تعرّفه بفريقه بس في الأول؟';
const _tried = 'بدأنا بفريقه، واختار هو معاد يتعرّف فيه على الباقي.';

class _Replies {
  bool hideHost = false, removeSource = false, removeOwn = false;

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    expect(request.method, 'GET');
    final host = _member('host', _host, 6);
    final data = {
      'signedIn': true,
      'post_intents': true,
      'me': _member('reader', 'ورق 150832', 1),
      'members': [
        _member('writer', _writer, 7),
        host,
        _member('other', _other, 3),
      ],
      'blocked': [if (hideHost) host],
      'posts': [
        _entry('plan', 'writer', 10, _plan),
        _entry('opinion', 'other', 11, _opinion, root: 'plan', style: 'ask'),
        _entry('aside', 'reader', 12, 'الموضوع ده مهم.', root: 'plan'),
        if (!removeOwn)
          _entry(
            'again',
            'writer',
            13,
            _repaired,
            root: 'plan',
            target: 'opinion',
            style: 'repaired',
          ),
        _entry('parallel', 'writer', 14, 'الاجتماع الجاي بكرة.', root: 'plan'),
        _entry('team', 'host', 1, _team),
        if (!removeSource)
          _entry('idea', 'writer', 2, _idea, root: 'team', style: 'ask'),
        _entry(
          'tried',
          'host',
          3,
          _tried,
          root: 'team',
          target: 'idea',
          style: 'tried',
        ),
        // Only an explicit link to this person's words belongs in the second filter.
        _entry('peer', 'other', 4, 'طب لو عايز يقابلهم كلهم؟', root: 'team'),
        _entry(
          'other-link',
          'host',
          5,
          'غيّرنا ترتيب اللقاءات.',
          root: 'team',
          target: 'peer',
          style: 'changed',
        ),
        _entry(
          'unlinked',
          'host',
          6,
          'قابلهم كلهم في الآخر.',
          root: 'team',
          style: 'changed',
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
  await _press(t, 'live-profile-outcomes');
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

    testWidgets(
      'Profile shows personal and linked updates in context at $variant',
      (t) async {
        await _launch(t, size, scale, dark);
        expect(key('live-profile-outcome-again'), findsOneWidget);
        expect(key('live-profile-outcome-parallel'), findsNothing);
        expect(key('live-profile-outcome-tried'), findsNothing);
        for (final line in [_plan, _opinion, _repaired]) {
          expect(find.text(line), findsOneWidget);
        }
        _masked();
        await _press(t, 'live-profile-updates-linked');
        expect(
          find.text('صاحب كل موقف ربط التحديث بردّ الشخص ده.'),
          findsOneWidget,
        );
        expect(key('live-profile-outcome-tried'), findsOneWidget);
        for (final line in [_team, _idea, _tried]) {
          expect(find.text(line), findsOneWidget);
        }
        for (final id in ['again', 'other-link', 'unlinked']) {
          expect(key('live-profile-outcome-$id'), findsNothing);
        }
        expect(key('live-reply-tried'), findsOneWidget);
        _masked();
        if (captureReview) {
          await t.ensureVisible(
            key(
              size.width == 320
                  ? 'live-profile-updates-linked'
                  : 'live-profile-outcomes',
            ),
          );
          await t.pumpAndSettle();
        }
        await saveReview(t, 'live-outcome-profile-$variant');
        await _press(t, 'live-outcome-open-tried');
        expect(key('live-thread-speaker-tried').hitTestable(), findsOneWidget);
        expect(key('live-thread-quote-tried'), findsOneWidget);
        _masked();
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('Revealing the profile does not reveal the other author', (
    t,
  ) async {
    await _launch(t, const Size(850, 1600), 1, false);
    await _press(t, 'live-profile-reveal');
    await _press(t, 'live-profile-updates-linked');
    expect(find.text(_writer), findsOneWidget);
    expect(find.textContaining(_host), findsNothing);
    await _press(t, 'live-outcome-open-tried');
    expect(key('live-thread-speaker-tried').hitTestable(), findsOneWidget);
    _masked();
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('No stale credit after a source is withdrawn', (t) async {
    final api = await _launch(t, const Size(850, 1600), 1, false);
    await _press(t, 'live-profile-updates-linked');
    api.removeSource = true;
    await t.pump(const Duration(seconds: 13));
    await t.pumpAndSettle();
    expect(find.text('مفيش تحديثات متاحة دلوقتي.'), findsOneWidget);
    expect(find.text(_idea), findsNothing);
    expect(find.text(_tried), findsNothing);
    await _press(t, 'live-profile-updates-own');
    expect(key('live-profile-outcome-again'), findsOneWidget);
    expect(key('live-profile-updates-linked'), findsNothing);
    _masked();
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Linked-only profile drops a blocked author and hides empty tab on exit',
    (t) async {
      final api = await _launch(t, const Size(850, 1600), 1, false);
      await _press(t, 'live-profile-posts');
      api.removeOwn = true;
      await t.pump(const Duration(seconds: 13));
      await t.pumpAndSettle();
      await _press(t, 'live-profile-outcomes');
      expect(key('live-profile-outcome-tried'), findsOneWidget);
      expect(key('live-profile-updates-own'), findsNothing);
      api.hideHost = true;
      await t.pump(const Duration(seconds: 13));
      await t.pumpAndSettle();
      expect(find.text(_tried), findsNothing);
      expect(find.text('مفيش تحديثات متاحة دلوقتي.'), findsOneWidget);
      await _press(t, 'live-profile-posts');
      expect(key('live-profile-outcomes'), findsNothing);
      expect(find.text(_plan), findsOneWidget);
      _masked();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
