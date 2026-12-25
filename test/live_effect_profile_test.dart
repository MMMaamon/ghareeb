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

const _plan = 'بعد الاجتماع استنيت لحد ما بقينا لوحدنا وسألته محتاج إيه.';
const _source = 'قبل ما أدي نصيحة، بسأل اللي قدامي تحب أسمعك ولا نفكر سوا؟';
const _mine = 'لما سألت صاحبي بالطريقة دي، قالي إنه كان محتاج حد يسمعه وبس.';
const _support = 'طلبت من الفريق نسمع اقتراح زميلنا لحد الآخر.';
const _theirs = 'لما رجعت لي الكلام قدرت أكمّل فكرتي من غير ما أتوتر.';
const _private = 'ضحّكتني';

class _Examples {
  bool asWriter = false;
  bool public = true;
  bool includeRoot = false;
  bool removeSource = false;
  bool removeThanks = false;
  bool blockPeer = false;
  bool blockWriter = false;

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
      'blocked': [if (blockPeer) other, if (blockWriter) author],
      'my_impacts': {'post:plan': 'laughter', 'reply:support': 'laughter'},
      'impact_summary': ['laughter'],
      'posts': [
        _entry('plan', 'writer', 10, _plan),
        if (includeRoot)
          _entry(
            'direct',
            'host',
            15,
            'قدرت أحكيلك اللي حصل من غير إحراج.',
            root: 'plan',
            style: 'effectRelief',
          ),
        _entry('team', 'host', 1, 'إيه اللي ممكن نعمله لما حد يقاطع زميلنا؟'),
        _entry('support', 'writer', 2, _support, root: 'team'),
        if (!removeThanks)
          _entry(
            'theirs',
            'other',
            3,
            _theirs,
            root: 'team',
            target: 'support',
            style: public ? 'effectSupport' : null,
          ),
        if (!removeSource) _entry('source', 'host', 11, _source, root: 'plan'),
        _entry(
          'mine',
          'writer',
          12,
          _mine,
          root: 'plan',
          target: 'source',
          style: public ? 'effectPerspective' : null,
        ),
        // A dialogue in the member's thread between two *other* people.
        if (public)
          _entry(
            'unrelated',
            'other',
            13,
            'افتكرت إني ممكن أطلب المساعدة.',
            root: 'plan',
            target: 'source',
            style: 'effectRelief',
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
  _Examples? example,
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
  final api = (example ?? _Examples())..asWriter = self;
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
}

Finder _card(String id) => key('live-profile-effect-$id');

Future<void> _refresh(WidgetTester t) async {
  await t.pump(const Duration(seconds: 13));
  await t.pumpAndSettle();
}

const _wide = Size(900, 2600);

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

    testWidgets('Masked profile separates the two directions at $variant', (
      t,
    ) async {
      await _launch(t, size, scale, dark);
      expect(
        t.widget<ChoiceChip>(key('live-profile-effects')).selected,
        isTrue,
      );
      expect(_card('mine'), findsOneWidget);
      expect(_card('theirs'), findsNothing);
      expect(_card('unrelated'), findsNothing);
      _masked();
      await _press(t, 'live-profile-effects-linked');
      expect(_card('theirs'), findsOneWidget);
      expect(_card('mine'), findsNothing);
      expect(_card('unrelated'), findsNothing);
      expect(find.textContaining(_theirs), findsOneWidget);
      expect(find.textContaining(_support), findsOneWidget);
      expect(find.textContaining(_private), findsNothing);
      _masked();
      if (captureReview) {
        if (size.width < 500) {
          await Scrollable.ensureVisible(
            t.element(_card('theirs')),
            alignment: size.width == 320 ? .6 : .55,
          );
          await t.pumpAndSettle();
        }
        await saveReview(t, 'live-effect-profile-$variant');
      }
      await _press(t, 'live-effect-reply-theirs');
      expect(key('live-thread-speaker-theirs').hitTestable(), findsOneWidget);
      for (final name in [_writer, _host, _other]) {
        expect(find.textContaining(name), findsNothing);
      }
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'A member who only received acknowledgements opens with that direction and exact sources',
    (t) async {
      final api = await _launch(
        t,
        _wide,
        1,
        false,
        example: _Examples()
          ..includeRoot = true
          ..removeSource = true,
      );
      expect(_card('mine'), findsNothing);
      expect(_card('direct'), findsOneWidget);
      expect(_card('theirs'), findsOneWidget);
      expect(find.textContaining(_plan), findsOneWidget);
      expect(
        t.getTopLeft(_card('direct')).dy,
        lessThan(t.getTopLeft(_card('theirs')).dy),
      );
      _masked();
      // A poll may add another direction, but may not replace the one being read.
      api.removeSource = false;
      await _refresh(t);
      expect(_card('mine'), findsNothing);
      expect(_card('direct'), findsOneWidget);
      await _press(t, 'live-profile-effects-own');
      expect(_card('mine'), findsOneWidget);
      expect(_card('direct'), findsNothing);
      _masked();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Private reactions and ordinary replies never create an effect section',
    (t) async {
      await _launch(t, _wide, 1, false, example: _Examples()..public = false);
      expect(key('live-profile-effects'), findsNothing);
      expect(_card('mine'), findsNothing);
      expect(_card('theirs'), findsNothing);
      expect(find.textContaining(_private), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Profile reveal does not expose the other speaker or a linked thread',
    (t) async {
      await _launch(t, _wide, 1, false);
      await _press(t, 'live-profile-reveal');
      expect(find.text(_writer), findsOneWidget);
      expect(find.textContaining(_host), findsNothing);
      await _press(t, 'live-effect-target-mine');
      expect(key('live-thread-speaker-source').hitTestable(), findsOneWidget);
      for (final name in [_writer, _host, _other]) {
        expect(find.textContaining(name), findsNothing);
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Withdrawn comments never reconnect to the root, and a blocked profile stays revoked',
    (t) async {
      final api = await _launch(t, _wide, 1, false);
      expect(find.textContaining(_source), findsOneWidget);
      expect(find.textContaining(_mine), findsOneWidget);
      api.removeSource = true;
      await _refresh(t);
      expect(_card('mine'), findsNothing);
      expect(_card('theirs'), findsNothing);
      expect(find.textContaining(_source), findsNothing);
      expect(find.textContaining(_mine), findsNothing);
      expect(find.text('مفيش ردود متاحة دلوقتي.'), findsOneWidget);
      await _press(t, 'live-profile-effects-linked');
      expect(_card('theirs'), findsOneWidget);
      api.blockPeer = true;
      await _refresh(t);
      expect(_card('theirs'), findsNothing);
      expect(find.textContaining(_theirs), findsNothing);
      expect(find.textContaining(_support), findsNothing);
      _masked();
      api.blockWriter = true;
      await _refresh(t);
      expect(find.text('المشاركات دي مبقتش متاحة.'), findsOneWidget);
      api.blockWriter = false;
      await _refresh(t);
      expect(find.text('المشاركات دي مبقتش متاحة.'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Self profile keeps private summaries separate, leaving the chosen direction empty on withdrawal',
    (t) async {
      final api = await _launch(t, _wide, 1, false, self: true);
      expect(find.text('كلام أثّر فيّ'), findsOneWidget);
      expect(find.text('أثر كلامي'), findsOneWidget);
      expect(find.text('أثرك في الناس'), findsNothing);
      expect(_card('mine'), findsOneWidget);
      await _press(t, 'live-profile-effects-linked');
      expect(_card('theirs'), findsOneWidget);
      api.removeThanks = true;
      await _refresh(t);
      expect(_card('mine'), findsNothing);
      expect(_card('theirs'), findsNothing);
      expect(find.text('مفيش ردود متاحة دلوقتي.'), findsOneWidget);
      await _press(t, 'live-profile-effects-own');
      expect(_card('mine'), findsOneWidget);
      expect(find.textContaining(_host), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'The ordinary replies list drops its effect label when context vanishes',
    (t) async {
      final api = await _launch(t, _wide, 1, false);
      await _press(t, 'live-profile-replies');
      expect(key('live-profile-effect-label-mine'), findsOneWidget);
      api.removeSource = true;
      await _refresh(t);
      expect(key('live-profile-effect-label-mine'), findsNothing);
      expect(key('live-profile-line-mine'), findsOneWidget);
      expect(find.textContaining(_source), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
