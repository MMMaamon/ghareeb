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
  String? quote,
  bool unavailable = false,
}) => {
  'id': id,
  'author_id': author,
  'kind': root == null ? 'story' : 'reply',
  'topic': (root ?? id) == 'team' ? 'work' : 'relations',
  'body': body,
  'created_at': DateTime.utc(2026, 12, 19, 12, minute).toIso8601String(),
  if (root != null) 'parent_id': root,
  if (quote != null) 'quote_id': quote,
  if (unavailable) 'quote_unavailable': true,
  'helpful': 0,
  'voted': false,
};

const _initial = 'بدأنا الاجتماع وزميلي لسه بيشرح موقفه. سكتنا عشان نسمعه.';
const _own = 'استنيت لحد ما صاحبي خلّص كلامه، وبعدها سألته محتاج منّي إيه.';
const _idea = 'قبل ما أنصح حد بسأله لو محتاج رأيي أو عايزني أسمعه.';
const _story =
    'أختي حكت لي عن يوم صعب. سألتها تحبّي ندوّر على حل؟ قالت اسمعني بس، وده اللي عملته.';
const _unrelated = 'موقف تاني ملوش علاقة بالشخص ده.';

class _Examples {
  bool hideHost = false,
      removeSource = false,
      removeOwn = false,
      detach = false;
  bool asWriter = false;

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    expect(request.method, 'GET');
    final host = _member('host', _host, 6);
    final author = _member('writer', _writer, 7);
    final data = {
      'signedIn': true,
      'post_intents': true,
      'me': asWriter ? author : _member('reader', 'ورق 150832', 1),
      'members': [if (!asWriter) author, host, _member('other', _other, 3)],
      'blocked': [if (hideHost) host],
      'posts': [
        _entry('plan', 'writer', 11, 'في نقاشاتنا بنسيب مساحة للكلام.'),
        _entry('team', 'host', 1, _initial),
        if (!removeSource) _entry('idea', 'writer', 2, _idea, root: 'team'),
        if (!removeOwn) _entry('own', 'writer', 3, _own, quote: 'team'),
        _entry(
          'related',
          'host',
          4,
          _story,
          quote: detach ? null : 'idea',
          unavailable: detach,
        ),
        // Another person quotes a reply that was made on the profile owner's
        // own post. Only the specific reply author can be credited here.
        _entry('aside', 'other', 12, 'اقتراح تاني.', root: 'plan'),
        _entry('unrelated', 'host', 13, _unrelated, quote: 'aside'),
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
  await _press(t, 'live-profile-bridges');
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
      'Profile separates personal stories from a peer response at $variant',
      (t) async {
        await _launch(t, size, scale, dark);
        expect(key('live-profile-bridge-own'), findsOneWidget);
        expect(key('live-profile-bridge-related'), findsNothing);
        for (final line in [_initial, _own]) {
          expect(find.textContaining(line), findsOneWidget);
        }
        _masked();
        await _press(t, 'live-profile-bridges-linked');
        expect(
          find.text('ناس ربطت مواقفها بمنشور أو ردّ للشخص ده.'),
          findsOneWidget,
        );
        expect(key('live-profile-bridge-related'), findsOneWidget);
        for (final line in [_idea, _story]) {
          expect(find.textContaining(line), findsOneWidget);
        }
        expect(find.textContaining(_unrelated), findsNothing);
        expect(key('live-profile-bridge-own'), findsNothing);
        expect(key('live-profile-bridge-unrelated'), findsNothing);
        _masked();
        if (captureReview) {
          await t.ensureVisible(
            key(
              size.width == 320
                  ? 'live-profile-bridges-linked'
                  : 'live-profile-bridges',
            ),
          );
          await t.pumpAndSettle();
        }
        await saveReview(t, 'live-bridge-profile-$variant');
        await _press(t, 'live-bridge-open-related');
        expect(key('live-thread-body-related'), findsOneWidget);
        expect(key('live-thread-speaker-related'), findsOneWidget);
        _masked();
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('One profile reveal never reveals the other speaker', (t) async {
    await _launch(t, const Size(850, 1600), 1, false);
    await _press(t, 'live-profile-reveal');
    expect(find.textContaining(_host), findsNothing);
    await _press(t, 'live-profile-bridges-linked');
    expect(find.text(_writer), findsOneWidget);
    expect(find.textContaining(_host), findsNothing);
    await _press(t, 'live-bridge-open-related');
    expect(key('live-thread-speaker-related'), findsOneWidget);
    _masked();
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final reason in ['detached', 'withdrawn']) {
    testWidgets(
      'A $reason reply link leaves the original personal story intact',
      (t) async {
        final api = await _launch(t, const Size(850, 1600), 1, false);
        await _press(t, 'live-profile-bridges-linked');
        if (reason == 'detached') {
          api.detach = true;
        } else {
          api.removeSource = true;
        }
        await t.pump(const Duration(seconds: 13));
        await t.pumpAndSettle();
        expect(find.text('مفيش مواقف مرتبطة متاحة دلوقتي.'), findsOneWidget);
        expect(find.text(_idea), findsNothing);
        expect(find.text(_story), findsNothing);
        await _press(t, 'live-profile-bridges-own');
        expect(key('live-profile-bridge-own'), findsOneWidget);
        expect(key('live-profile-bridges-linked'), findsNothing);
        _masked();
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Linked-only profile drops a blocked author and hides empty tab on exit',
    (t) async {
      final api = await _launch(t, const Size(850, 1600), 1, false);
      await _press(t, 'live-profile-posts');
      api.removeOwn = true;
      await t.pump(const Duration(seconds: 13));
      await t.pumpAndSettle();
      await _press(t, 'live-profile-bridges');
      expect(key('live-profile-bridge-related'), findsOneWidget);
      expect(key('live-profile-bridges-own'), findsNothing);
      api.hideHost = true;
      await t.pump(const Duration(seconds: 13));
      await t.pumpAndSettle();
      expect(find.text(_story), findsNothing);
      expect(find.text('مفيش مواقف مرتبطة متاحة دلوقتي.'), findsOneWidget);
      await _press(t, 'live-profile-posts');
      expect(key('live-profile-bridges'), findsNothing);
      expect(find.text('في نقاشاتنا بنسيب مساحة للكلام.'), findsOneWidget);
      _masked();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Own profile uses first person without exposing the peer', (
    t,
  ) async {
    await _launch(t, const Size(1280, 1400), 1, false, self: true);
    expect(find.text('مواقف حكيتها'), findsOneWidget);
    await _press(t, 'live-profile-bridges-linked');
    expect(find.text('ناس ربطت مواقفها بمنشور أو ردّ ليك.'), findsOneWidget);
    expect(find.textContaining(_host), findsNothing);
    expect(key('live-profile-bridge-related'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
