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

const _initial = 'قلت لزميلي قدّام الفريق إنه اتأخّر في التسليم.';
const _objection = 'أنا مختلف معاك. ليه ما كلمتوش بينكم؟';
const _response = 'عندك حق، اعتذرت له وسألته نوزّع الشغل إزاي.';
const _idea = 'استنيت بعد الاجتماع عشان أسمع زميلي.';
const _question = 'عرفت منه إيه؟';
const _answer = 'طلع مستني بيانات مني أنا. بعتّها واتفقنا على ميعاد جديد.';
const _otherAnswer = 'ردّ من شخص تاني في النقاش.';

class _Examples {
  bool removePrompt = false, hidePeer = false, asWriter = false;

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
        _entry('plan', 'writer', 11, _initial),
        if (!removePrompt)
          _entry(
            'different',
            'other',
            12,
            _objection,
            root: 'plan',
            style: 'disagree',
          ),
        _entry(
          'review',
          'writer',
          13,
          _response,
          root: 'plan',
          target: 'different',
          style: 'rethink',
        ),
        _entry('team', 'host', 1, 'زميلي بيقول إننا بنحكم عليه بسرعة.'),
        _entry('idea', 'writer', 2, _idea, root: 'team'),
        _entry(
          'ask',
          'other',
          3,
          _question,
          root: 'team',
          target: 'idea',
          style: 'ask',
        ),
        _entry('answer', 'writer', 4, _answer, root: 'team', target: 'ask'),
        // The reply below is from the profile owner too, but responds
        // to a question directed at the host, not one directed at them.
        _entry(
          'aside',
          'other',
          5,
          'سألت زميلك عن السبب؟',
          root: 'team',
          style: 'ask',
        ),
        _entry(
          'unrelated',
          'writer',
          6,
          _otherAnswer,
          root: 'team',
          target: 'aside',
        ),
        _entry(
          'peerReply',
          'host',
          7,
          'أيوه سألته.',
          root: 'team',
          target: 'aside',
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
  expect(find.byType(PersonaAvatar), findsNothing);
  expect(key('live-profile-invite'), findsNothing);
  expect(find.textContaining(_otherAnswer), findsNothing);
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

    testWidgets('Read the exact speaker in each exchange at $variant', (
      t,
    ) async {
      await _launch(t, size, scale, dark);
      expect(
        t.widget<ChoiceChip>(key('live-profile-dialogue')).selected,
        isTrue,
      );
      expect(find.text('في الحوار'), findsOneWidget);
      expect(key('live-profile-after'), findsNothing);
      _masked();
      await _press(t, 'live-profile-scope-ask');
      expect(key('live-profile-dialogue-answer'), findsOneWidget);
      for (final line in [_idea, _question, _answer]) {
        expect(find.textContaining(line), findsOneWidget);
      }
      for (final id in ['review', 'unrelated', 'peerReply']) {
        expect(key('live-profile-dialogue-$id'), findsNothing);
      }
      _masked();
      await _press(t, 'live-profile-scope-disagree');
      expect(key('live-profile-dialogue-answer'), findsNothing);
      expect(key('live-profile-dialogue-review'), findsOneWidget);
      expect(key('live-reply-review'), findsOneWidget);
      expect(key('live-impact-review'), findsOneWidget);
      expect(key('live-save-review'), findsOneWidget);
      expect(key('live-reply-different'), findsNothing);
      var top = 0.0;
      for (final id in ['plan', 'different', 'review']) {
        final next = t.getTopLeft(key('live-dialogue-turn-$id')).dy;
        expect(next, greaterThan(top));
        top = next;
      }
      _masked();
      if (captureReview) {
        if (size.width == 320) {
          await t.ensureVisible(key('live-profile-scope-disagree'));
          await t.pumpAndSettle();
        }
        await saveReview(t, 'live-dialogue-profile-$variant');
      }
      await _press(t, 'live-dialogue-turn-review');
      expect(key('live-thread-speaker-review').hitTestable(), findsOneWidget);
      expect(key('live-thread-quote-review'), findsOneWidget);
      _masked();
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets(
    'A withdrawn prompt keeps the filter until the reader switches it',
    (t) async {
      final api = await _launch(t, const Size(850, 1600), 1, false);
      await _press(t, 'live-profile-scope-disagree');
      api.removePrompt = true;
      await t.pump(const Duration(seconds: 13));
      await t.pumpAndSettle();
      expect(find.text('مفيش حوار كامل متاح دلوقتي.'), findsOneWidget);
      expect(find.textContaining(_objection), findsNothing);
      expect(find.textContaining(_response), findsNothing);
      expect(find.textContaining(_question), findsNothing);
      await _press(t, 'live-profile-scope-all');
      expect(key('live-profile-dialogue-answer'), findsOneWidget);
      expect(key('live-profile-scope-disagree'), findsNothing);
      _masked();
      api.hidePeer = true;
      await t.pump(const Duration(seconds: 13));
      await t.pumpAndSettle();
      expect(find.text('مفيش حوار كامل متاح دلوقتي.'), findsOneWidget);
      expect(key('live-profile-dialogue-answer'), findsNothing);
      expect(find.textContaining(_question), findsNothing);
      await _press(t, 'live-profile-posts');
      expect(key('live-profile-dialogue'), findsNothing);
      expect(find.textContaining(_initial), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'Consent reveals only the profile and leaves the peer anonymous',
    (t) async {
      await _launch(t, const Size(850, 1600), 1, false);
      await _press(t, 'live-profile-reveal');
      expect(find.text(_writer), findsOneWidget);
      expect(find.textContaining(_other), findsNothing);
      await _press(t, 'live-profile-scope-ask');
      await _press(t, 'live-dialogue-turn-answer');
      expect(key('live-thread-speaker-answer').hitTestable(), findsOneWidget);
      for (final name in [_writer, _host, _other]) {
        expect(find.textContaining(name), findsNothing);
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('A member can find both exchanges on their own profile', (
    t,
  ) async {
    await _launch(t, const Size(850, 1900), 1, false, self: true);
    expect(key('live-profile-invite'), findsOneWidget);
    expect(key('live-profile-dialogue-answer'), findsOneWidget);
    expect(key('live-profile-dialogue-review'), findsOneWidget);
    expect(key('live-profile-dialogue-unrelated'), findsNothing);
    expect(key('live-profile-dialogue-peerReply'), findsNothing);
    expect(find.textContaining(_other), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
