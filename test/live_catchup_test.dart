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

const _theirReply = 'ولو مش حابب يتكلم دلوقتي، هتعمل إيه؟';
const _onMyPost = 'كنت في مكانه قبل كده. السؤال على انفراد فرّق معايا.';
const _alias = 'ندى 652134';

String _date(int minute) =>
    DateTime.utc(2026, 6, 5, 12, minute).toIso8601String();

Json _person(String id, String alias, int avatar) => {
  'id': id,
  'name': alias,
  'avatar': avatar,
  'created_at': _date(0),
  'points': 0,
};

Json _entry(
  String id,
  String author,
  int time,
  String body, {
  String? root,
  String? target,
  String? style,
}) => {
  'id': id,
  'author_id': author,
  'kind': root == null ? 'story' : 'reply',
  'topic': 'work',
  'body': body,
  'created_at': _date(time),
  if (root != null) 'parent_id': root,
  if (target != null) 'reply_to': target,
  if (style != null) 'intent': style,
  'helpful': 0,
  'voted': false,
};

class _Conversations {
  final entries = [
    _entry('room', 'host', 1, 'زميلي خرج من الاجتماع من غير ما يتكلم.'),
    _entry('mine', 'me', 2, 'سألت زميلي لو حابب نكمّل الكلام على انفراد.'),
    _entry('answered', 'peer', 3, 'استأذنته الأول؟', root: 'mine'),
    _entry(
      'answer',
      'me',
      4,
      'آه، سيبت له الاختيار.',
      root: 'mine',
      target: 'answered',
    ),
    _entry(
      'side',
      'host',
      5,
      'أنا كمان كنت هسأل السؤال ده.',
      root: 'mine',
      target: 'answered',
    ),
    _entry('self', 'me', 6, 'توضيح صغير منّي.', root: 'mine'),
    _entry('offer', 'me', 7, 'هسأله لو محتاج حد يسمعه.', root: 'room'),
    _entry('first', 'peer', 8, _onMyPost, root: 'mine', style: 'relate'),
    _entry(
      'second',
      'peer',
      9,
      _theirReply,
      root: 'room',
      target: 'offer',
      style: 'ask',
    ),
    _entry(
      'broken',
      'me',
      10,
      'ردّ اختفى سؤاله.',
      root: 'room',
      target: 'withdrawn',
    ),
    _entry('lost', 'peer', 11, 'من غير سياق.', root: 'room', target: 'broken'),
    _entry('denied', 'blocked', 12, 'مش ظاهر.', root: 'mine'),
  ];
  final writes = <Json>[];

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final data = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      writes.add(data);
      if (data['op'] == 'publish') {
        entries.add(
          _entry(
            data['id'] as String,
            'me',
            20,
            data['body'] as String,
            root: data['parent'] as String?,
            target: data['replyTo'] as String?,
          ),
        );
      }
      return http.Response('{"ok":true}', 200);
    }
    final blocked = _person('blocked', 'شمس 124321', 2);
    final board = {
      'signedIn': true,
      'me': _person('me', 'بحر 675432', 4),
      'members': [
        _person('host', 'ليل 273416', 1),
        _person('peer', _alias, 5),
        blocked,
      ],
      'blocked': [blocked],
      'post_intents': true,
      'posts': entries.reversed.toList(),
      'activity': [
        {
          'id': 'effect1',
          'kind': 'impact',
          'actor': 'peer',
          'post': 'offer',
          'effect': 'support',
          'created_at': _date(14),
        },
        {
          'id': 'first',
          'kind': 'reply',
          'actor': 'peer',
          'post': 'first',
          'created_at': _date(8),
        },
      ],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(board)), 200);
  }
}

Future<_Conversations> _mount(
  WidgetTester t,
  Size size, {
  double scale = 1,
  bool dark = false,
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
      for (var i = 0; i < 8; i++) {
        if (!context.mounted) return;
        await precacheImage(
          AssetImage(PersonaAvatar.characterAsset(i)),
          context,
        );
      }
    });
  }
  SharedPreferences.setMockInitialValues(nameless91);
  final prefs = await SharedPreferences.getInstance();
  final api = _Conversations();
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
  expect(Directionality.of(t.element(key('live-home'))), TextDirection.rtl);
  return api;
}

Future<void> _tap(WidgetTester t, String id) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final scroll = find.descendant(
      of: find.byType(RefreshIndicator),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: scroll.first,
      maxScrolls: 12,
    );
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

void _checkQuote(String body) {
  expect(
    find.descendant(of: key('live-composer'), matching: find.text(body)),
    findsOneWidget,
  );
  expect(find.textContaining(_alias), findsNothing);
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
    testWidgets('A pending reply opens the exact conversation at $variant', (
      t,
    ) async {
      final api = await _mount(t, size, scale: scale, dark: dark);
      await _tap(t, 'live-feed-catchup');
      expect(key('live-catchup-second'), findsOneWidget);
      expect(find.textContaining(_alias), findsNothing);
      await saveReview(t, 'live-catchup-$variant');
      await _tap(t, 'live-reply-second');
      _checkQuote(_theirReply);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'Replying clears only the addressed item and withdrawal updates the queue',
    (t) async {
      final api = await _mount(t, const Size(1080, 2300));
      await _tap(t, 'live-feed-catchup');
      for (final id in ['first', 'second']) {
        expect(key('live-catchup-$id'), findsOneWidget);
      }
      for (final id in [
        'self',
        'answered',
        'answer',
        'side',
        'denied',
        'broken',
        'lost',
      ]) {
        expect(key('live-catchup-$id'), findsNothing);
      }
      await _tap(t, 'live-reply-second');
      _checkQuote(_theirReply);
      await t.enterText(key('live-body'), 'هحترم رغبته وأسيب له مساحة.');
      await t.pumpAndSettle();
      await _tap(t, 'live-review');
      await _tap(t, 'live-publish');
      expect(api.writes.single['parent'], 'room');
      expect(api.writes.single['replyTo'], 'second');
      expect(key('live-catchup-second'), findsNothing);
      expect(key('live-catchup-first'), findsOneWidget);
      api.entries.removeWhere((row) => row['id'] == 'first');
      await _tap(t, 'live-refresh');
      expect(key('live-catchup-first'), findsNothing);
      expect(find.text(_onMyPost), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'The activity filter keeps the specific incoming impact on the right reply',
    (t) async {
      await _mount(t, const Size(1280, 900));
      await _tap(t, 'live-tab-2');
      expect(find.textContaining(_onMyPost), findsOneWidget);
      await _tap(t, 'live-activity-impact');
      expect(find.textContaining('وقفت جنبي'), findsOneWidget);
      expect(find.textContaining('هسأله لو محتاج حد يسمعه.'), findsOneWidget);
      expect(find.textContaining(_onMyPost), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Waiting prioritizes a first response, never a self clarification',
    (t) async {
      final api = await _mount(t, const Size(390, 844));
      api.entries.addAll([
        _entry('waiting', 'host', 20, 'كنت محتاج نصيحة من حد جرّب ده.'),
        _entry(
          'clarify',
          'host',
          21,
          'نسيت أقول إن حصل بيننا خلاف.',
          root: 'waiting',
        ),
      ]);
      await _tap(t, 'live-refresh');
      await _tap(t, 'live-feed-waiting');
      expect(key('live-card-waiting'), findsOneWidget);
      expect(key('live-card-mine'), findsNothing);
      api.entries.add({
        ..._entry('older', 'host', 23, 'ردّ قديم خارج الصفحة.'),
        'has_peer_reply': true,
      });
      await _tap(t, 'live-refresh');
      expect(key('live-card-older'), findsNothing);
      api.entries.add(
        _entry(
          'voice',
          'peer',
          22,
          'طب جرّبت تسأل قبل ما تقرر؟',
          root: 'waiting',
        ),
      );
      await _tap(t, 'live-refresh');
      expect(key('live-card-waiting'), findsNothing);
      expect(find.text('كل المواقف الظاهرة وصلها ردّ.'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'Intent browser opens the chosen reply in context and follows withdrawals',
    (t) async {
      final api = await _mount(t, const Size(390, 844));
      await _tap(t, 'live-open-mine');
      await _tap(t, 'live-thread-browse');
      expect(key('live-style-open-first'), findsOneWidget);
      expect(key('live-style-open-answered'), findsOneWidget);
      await _tap(t, 'live-style-filter-relate');
      expect(key('live-style-open-answered'), findsNothing);
      expect(find.textContaining(_alias), findsNothing);
      await _tap(t, 'live-style-open-first');
      expect(key('live-thread-body-first').hitTestable(), findsOneWidget);
      await _tap(t, 'live-thread-top');
      await _tap(t, 'live-thread-browse');
      api.entries.removeWhere((e) => e['id'] == 'first');
      await ProviderScope.containerOf(
        t.element(find.byType(LiveNetwork)),
        listen: false,
      ).read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('live-style-open-first'), findsNothing);
      expect(find.text(_onMyPost), findsNothing);
      await _tap(t, 'live-style-close');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final size in const [Size(320, 640), Size(1280, 900)]) {
    testWidgets(
      'Preview lets a reader react or answer directly at ${size.width}',
      (t) async {
        final api = await _mount(t, size);
        await _tap(t, 'live-impact-first');
        expect(key('live-effect-support'), findsOneWidget);
        await _tap(t, 'live-effect-close');
        await _tap(t, 'live-reply-first');
        _checkQuote(_onMyPost);
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
