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
  bool detached = false,
  String? style,
}) => {
  'id': id,
  'author_id': author,
  'kind': root == null ? 'story' : 'reply',
  'topic': 'work',
  'body': body,
  'created_at': DateTime.utc(2026, 12, 19, 12, minute).toIso8601String(),
  if (root != null) 'parent_id': root,
  if (quote != null && !detached) 'quote_id': quote,
  if (detached) 'quote_unavailable': true,
  if (style != null) 'intent': style,
  'helpful': 0,
  'voted': false,
};

const _entryPoint = 'صاحبي زعلان عشان ما رديتش يومين.';
const _team = 'معانا زميل جديد متردد يتكلم في الاجتماع. نعمل إيه؟';
const _first = 'هسأله لو حابب يعرض فكرته بنفسه.';
const _revision = 'هعرض أساعده يجهّز العرض ويقدمه براحته.';
const _alternative = 'هستنى لحد ما يطلب رأيي.';
const _tried = 'سألته على انفراد لو حابب يتكلم في الاجتماع.';
const _result = 'وافق وشرح فكرته، واتفقنا نشتغل عليها سوا.';
const _peerAction = 'طلبت رأي زميلي في ترتيب الكلام قبل ما نبدأ.';
const _peerResult = 'اختار يبدأ هو، وساعدني أكمّل.';
const _older = 'استنيت لما زميلي فتح الموضوع بنفسه.';
const _unrelated = 'سمعت من زميلي واستنيت لما يطلب رأيي.';

class _Examples {
  bool asWriter = false, detach = false, removeSource = false;
  bool hidePeer = false, hideRoot = false, hideMember = false;
  bool includeOlder = false, removeOwn = false;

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
      'blocked': [
        if (hidePeer) other,
        if (hideRoot) host,
        if (hideMember) author,
      ],
      // Reverse dependency order, with two attempts on the *earlier* move.
      'posts': [
        _entry('plan', 'writer', 10, _entryPoint),
        if (includeOlder)
          _entry(
            'old',
            'writer',
            5,
            '$_older\n\nطلب منّي رأي محدّد في جزء من العرض.',
            style: 'didRethink',
            quote: 'alternative',
          ),
        _entry(
          'elsewhere',
          'host',
          9,
          '$_unrelated\n\nفضّل يراجع كلامه مع الفريق.',
          style: 'didTry',
          quote: 'alternative',
        ),
        _entry(
          'echo',
          'other',
          8,
          '$_peerAction\n\n$_peerResult',
          style: 'didAdjust',
          quote: 'first',
          detached: detach,
        ),
        if (!removeOwn)
          _entry(
            'own',
            'writer',
            7,
            '$_tried\n\n$_result',
            style: 'didTry',
            quote: 'first',
            detached: detach,
          ),
        _entry(
          'revision',
          'writer',
          6,
          _revision,
          root: 'team',
          style: 'moveHelp',
        ),
        _entry(
          'alternative',
          'other',
          4,
          _alternative,
          root: 'team',
          style: 'moveWait',
        ),
        if (!removeSource)
          _entry('first', 'writer', 2, _first, root: 'team', style: 'moveHear'),
        _entry('team', 'host', 1, _team, style: 'invite'),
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
    await Scrollable.ensureVisible(t.element(target), alignment: .45);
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
      'First-hand account and another member trying the same step at $variant',
      (t) async {
        await _launch(t, size, scale, dark);
        expect(
          t.widget<ChoiceChip>(key('live-profile-practice')).selected,
          isTrue,
        );
        expect(key('live-profile-bridges'), findsNothing);
        expect(key('live-profile-practice-story-own'), findsOneWidget);
        expect(key('live-profile-practice-story-echo'), findsNothing);
        expect(find.text('تجاربه'), findsOneWidget);
        for (final text in [_tried, _result, _first]) {
          expect(find.textContaining(text), findsOneWidget);
        }
        for (final text in [_unrelated, _alternative, _revision, _peerResult]) {
          expect(find.textContaining(text), findsNothing);
        }
        _masked();
        if (captureReview) {
          await t.ensureVisible(
            key(
              size.width == 320
                  ? 'live-profile-practice-own'
                  : 'live-profile-practice',
            ),
          );
          await t.pumpAndSettle();
          await saveReview(t, 'live-practice-profile-$variant');
        }
        await _press(t, 'live-profile-practice-linked');
        expect(key('live-profile-practice-story-echo'), findsOneWidget);
        expect(key('live-profile-practice-story-own'), findsNothing);
        expect(find.text('ناس جرّبت اقتراحه وحكت اللي حصل.'), findsOneWidget);
        for (final text in [_peerAction, _peerResult, _first]) {
          expect(find.textContaining(text), findsOneWidget);
        }
        expect(find.textContaining(_unrelated), findsNothing);
        expect(find.textContaining(_revision), findsNothing);
        _masked();
        await _press(t, 'live-practice-read-echo');
        expect(key('live-thread-speaker-echo'), findsOneWidget);
        expect(key('live-thread-body-echo'), findsOneWidget);
        _masked();
        await _press(t, 'live-thread-back');
        expect(key('live-profile-practice-story-echo'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final reason in ['detached', 'removed', 'blocked root']) {
    testWidgets(
      'A $reason link preserves the personal account without crediting the next move',
      (t) async {
        final api = await _launch(t, const Size(850, 1600), 1, false);
        await _press(t, 'live-profile-practice-linked');
        api.detach = reason == 'detached';
        api.removeSource = reason == 'removed';
        api.hideRoot = reason == 'blocked root';
        await _refresh(t);
        expect(find.text('مفيش تجارب متاحة دلوقتي.'), findsOneWidget);
        expect(key('live-profile-practice-story-echo'), findsNothing);
        expect(find.textContaining(_peerResult), findsNothing);
        await _press(t, 'live-profile-practice-own');
        expect(key('live-profile-practice-story-own'), findsOneWidget);
        expect(find.textContaining(_tried), findsOneWidget);
        expect(find.textContaining(_result), findsOneWidget);
        for (final text in [_first, _revision, _alternative, _peerResult]) {
          expect(find.textContaining(text), findsNothing);
        }
        expect(key('live-profile-practice-linked'), findsNothing);
        _masked();
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'An incoming practice stays in its own scope after the profile owner withdraws and the peer is blocked',
    (t) async {
      final api = await _launch(t, const Size(850, 1600), 1, false);
      api.removeOwn = true;
      await _refresh(t);
      expect(find.text('مفيش تجارب متاحة دلوقتي.'), findsOneWidget);
      expect(find.textContaining(_peerResult), findsNothing);
      await _press(t, 'live-profile-practice-linked');
      expect(key('live-profile-practice-story-echo'), findsOneWidget);
      api.hidePeer = true;
      await _refresh(t);
      expect(find.text('مفيش تجارب متاحة دلوقتي.'), findsOneWidget);
      expect(find.textContaining(_peerResult), findsNothing);
      await _press(t, 'live-profile-posts');
      expect(key('live-profile-practice'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Own profile sorts by trial date and shows the action and result in posts too',
    (t) async {
      final api = await _launch(t, const Size(850, 1900), 1, false, self: true);
      api.includeOlder = true;
      await _refresh(t);
      expect(find.text('تجاربي'), findsOneWidget);
      expect(find.text('من اقتراحاتي'), findsOneWidget);
      expect(
        t.getTopLeft(key('live-profile-practice-story-own')).dy,
        lessThan(t.getTopLeft(key('live-profile-practice-story-old')).dy),
      );
      expect(find.textContaining(_older), findsOneWidget);
      expect(find.textContaining(_other), findsNothing);
      await _press(t, 'live-profile-posts');
      expect(key('live-profile-line-own'), findsOneWidget);
      expect(find.textContaining(_tried), findsOneWidget);
      expect(find.textContaining(_result), findsOneWidget);
      expect(find.textContaining(_first), findsNothing);
      await _press(t, 'live-profile-practice');
      await _press(t, 'live-profile-practice-linked');
      expect(find.text('ناس جرّبت اقتراحك وحكت اللي حصل.'), findsOneWidget);
      expect(find.textContaining(_other), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Showing one alias cannot show a peer or restore a blocked profile',
    (t) async {
      final api = await _launch(t, const Size(850, 1600), 1, false);
      await _press(t, 'live-profile-reveal');
      await _press(t, 'live-profile-practice-linked');
      expect(find.text(_writer), findsOneWidget);
      expect(find.textContaining(_other), findsNothing);
      await _press(t, 'live-practice-read-echo');
      _masked();
      await _press(t, 'live-thread-back');
      api.hideMember = true;
      await _refresh(t);
      expect(find.textContaining(_peerResult), findsNothing);
      expect(find.textContaining(_first), findsNothing);
      expect(key('live-profile-practice'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
