import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

/// A connected community where nobody has written anything yet.
class _Server {
  _Server({this.signed = true, this.posts = 0});
  final world = LocalWorld.seeded();
  final writes = <Json>[], accounts = <String>[];
  final int posts;
  bool signed;

  Future<http.Response> handle(http.Request request) async {
    if (request.url.path == '/api/account') {
      final data = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      // The marked choice stays in the tab until the member confirms it.
      expect(data.keys, isNot(contains('vote')));
      accounts.add(data['op'] as String);
      return http.Response(
        jsonEncode({
          'ok': true,
          'token': 'a' * 64,
          'vault': {'pub': 'test', 'wrapped': 'test'},
        }),
        200,
      );
    }
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final data = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      writes.add(data);
      if (data['op'] == 'join') {
        expect(data.keys, isNot(contains('vote')));
        signed = true;
      } else {
        world.mutate(data);
      }
      return http.Response('{"ok":true}', 200);
    }
    if (!signed) {
      return http.Response(jsonEncode({'signedIn': accounts.isNotEmpty}), 200);
    }
    final data = world.feed();
    data['safety67'] = {'admin': false, 'cases': <Json>[]};
    data['extended72'] = true;
    final roots = (data['posts'] as List).cast<Json>().where(
      (p) => p['parent_id'] == null && p['author_id'] != world.viewer,
    );
    data['posts'] = roots.take(posts).toList();
    for (final name in ['following', 'mutual', 'picks', 'activity']) {
      data[name] = <Json>[];
    }
    data['impacts'] = <Json>[];
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<void> _launch(
  WidgetTester t,
  _Server api, {
  String link = '/',
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final client = MockClient(api.handle);
  addTearDown(client.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(prefs),
        liveHttpProvider.overrideWithValue(client),
        liveLocationProvider.overrideWithValue(Uri.parse(link)),
        liveVaultProvider.overrideWithValue(
          (input) async => {
            'password': '1' * 64,
            'vault': {'pub': 'test', 'wrapped': 'test'},
            'local': 'test',
            'code': 'abcde-12345-abcde-12345-abcde-12345-abcde-12345',
          },
        ),
      ],
      child: const LiveNetwork(),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String id) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final page = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    // The list drops what has scrolled away, above as well as below.
    t.state<ScrollableState>(page).position.jumpTo(0);
    await t.pumpAndSettle();
    if (target.evaluate().isEmpty) {
      await t.scrollUntilVisible(target, 160, scrollable: page);
    }
    await t.pumpAndSettle();
  }
  expect(target, findsOneWidget, reason: id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .4);
    await t.pumpAndSettle();
  }
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

String? _clip;
void _watchClipboard() {
  _clip = null;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      _clip = (call.arguments as Map)['text'] as String;
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  for (final (size, scale) in const [
    (Size(320, 640), 1.35),
    (Size(390, 844), 1.0),
    (Size(1280, 900), 1.0),
  ]) {
    testWidgets(
      'A friend’s question is answered first and counted only after joining ${size.width}',
      (t) async {
        final api = _Server(signed: false);
        await _launch(
          t,
          api,
          link: scenarioLink75('friend'),
          size: size,
          scale: scale,
        );
        final round = placeRounds69['friend']!;
        expect(find.text(round.prompt), findsOneWidget);
        // The page's own sample question makes way for the shared one.
        expect(find.textContaining('حد حاول يتكلّم مرتين'), findsNothing);
        // Following a link from a friend starts a new account.
        expect(key('live-register'), findsOneWidget);
        for (var i = 0; i < 4; i++) {
          expect(key('guest82-$i'), findsOneWidget);
        }
        await _tap(t, 'guest82-1');
        expect(key('guest82-0'), findsNothing);
        expect(
          find.textContaining('اختيارك «${round.choices[1]}» مستنيك'),
          findsOneWidget,
        );
        await _tap(t, 'guest82-change');
        await _tap(t, 'guest82-2');
        expect(api.accounts, isEmpty);

        await t.enterText(key('live-username'), 'first_friend');
        await t.enterText(key('live-password'), 'ordinaryStrongTest');
        await _tap(t, 'live-adult');
        await _tap(t, 'live-register');
        await _tap(t, 'live-reveal-code');
        await _tap(t, 'live-code-saved');
        await _tap(t, 'live-code-done');

        // The same question opens with the choice marked, not submitted.
        expect(key('place69'), findsOneWidget);
        expect(api.writes.map((w) => w['op']), ['join']);
        expect(key('place-poll69'), findsNothing);
        await _tap(t, 'place-vote81');
        expect(api.writes.last['task'], 'vote');
        expect(api.writes.last['vote'], 2);
        expect(key('place-poll69'), findsOneWidget);
        await _finish(t);
      },
    );

    testWidgets(
      'An empty community has questions to answer and a friend to bring ${size.width}',
      (t) async {
        _watchClipboard();
        final api = _Server();
        await _launch(t, api, size: size, scale: scale);
        final today = dailyRound75(DateTime.now());
        expect(key('daily75-first'), findsOneWidget);
        await _tap(t, 'invite82');
        // Only the public question and its link leave the app.
        expect(
          _clip,
          'لو كنت مكاني\n${placeRounds69[today]!.prompt}\n${scenarioLink75(today)}',
        );
        expect(api.writes, isEmpty);
        await t.pump(const Duration(seconds: 4));
        await t.pumpAndSettle();

        await _tap(t, 'round82-$today-1');
        expect(key('place69'), findsOneWidget);
        expect(api.writes, isEmpty, reason: 'A tap only marks the choice');
        await _tap(t, 'place-vote81');
        expect(api.writes.single['vote'], 1);
        expect(api.writes.single['scenario'], today);
        _clip = null;
        await _tap(t, 'place-invite82');
        expect(_clip, endsWith(scenarioLink75(today)));
        expect(_clip, isNot(contains(placeRounds69[today]!.choices[1])));
        await t.pump(const Duration(seconds: 4));
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(key('daily75-open'), findsOneWidget);
        expect(key('round82-$today-1'), findsNothing);
        await _finish(t);
      },
    );
  }

  testWidgets('Empty places name a next step and hide empty tools', (t) async {
    final api = _Server();
    await _launch(t, api);
    // A newcomer has one feed. Tabs arrive with the first follow or post.
    expect(key('live-following'), findsNothing);
    expect(key('live-feed-options'), findsNothing);
    expect(key('invite82'), findsOneWidget);
    await _tap(t, 'nav-discover67');
    expect(key('discover67-reason-all'), findsNothing);
    expect(key('discover67-waiting'), findsNothing);
    expect(key('discover67-week'), findsNothing);
    expect(key('invite82'), findsOneWidget);
    expect(api.writes, isEmpty);
    await _finish(t);
  });

  testWidgets('A short feed ends with an invitation, a full one does not', (
    t,
  ) async {
    await _launch(t, _Server(posts: 2), size: const Size(390, 2600));
    expect(key('daily75-first'), findsNothing);
    expect(key('invite82'), findsOneWidget);
    // Questions have their own place in Explore.
    expect(key('daily75-more'), findsNothing);
    await _finish(t);
    await _launch(t, _Server(posts: 6), size: const Size(390, 6000));
    expect(key('invite82'), findsNothing);
    await _finish(t);
  });

  testWidgets('An invitation link fills its own code in', (t) async {
    await _launch(
      t,
      _Server(signed: false),
      link: '/?invite=abcdef0123456789abcdef01',
    );
    final code = key('register75-code');
    if (code.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        code,
        160,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
    }
    expect(
      t.widget<TextField>(code).controller!.text,
      'abcdef0123456789abcdef01',
    );
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    expect(t.takeException(), isNull);
  });
}
