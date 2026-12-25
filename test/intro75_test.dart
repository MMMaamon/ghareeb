import 'dart:convert';

import 'package:flutter/material.dart';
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

/// The fixture only backs the HTTP server. The app has no playground,
/// account switcher, local client, or access to this world.
class _Server {
  final world = LocalWorld.seeded();
  final writes = <Json>[];

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final data = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      expect(request.headers['X-Ghareeb'], '1');
      expect(data['viewer'], world.viewer);
      world.mutate(data);
      writes.add(data);
      return http.Response('{"ok":true}', 200);
    }
    final data = world.feed();
    data['safety67'] = {'admin': false, 'cases': <Json>[]};
    data['extended72'] = true;
    data['posts'] = <Json>[];
    data['following'] = <String>[];
    data['picks'] = <Json>[];
    data['activity'] = <Json>[];
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<void> _launch(
  WidgetTester t,
  _Server api,
  Size size,
  double scale,
) async {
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
      ],
      child: const LiveNetwork(),
    ),
  );
  await t.pumpAndSettle();
  expect(key('live-home'), findsOneWidget);
}

Future<void> _tap(WidgetTester t, String id) async {
  final target = key(id);
  expect(target, findsOneWidget, reason: id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .4);
    await t.pumpAndSettle();
  }
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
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
      'First session skips without writes and opens the exact official round at ${size.width}',
      (t) async {
        final api = _Server();
        await _launch(t, api, size, scale);
        expect(key('first91'), findsOneWidget);
        expect(key('live-create'), findsOneWidget);
        expect(find.text('شارك رابط شخصيتي'), findsNothing);
        // The introduction waits in Explore, with the other questions.
        expect(key('intro75'), findsNothing);
        await _tap(t, 'nav-discover67');
        expect(key('intro75'), findsNothing);
        await _tap(t, 'questions91-door');
        expect(key('place-home69'), findsNothing);
        await _tap(t, 'intro75-skip');
        expect(key('intro75'), findsNothing);
        expect(key('place-home69'), findsOneWidget);
        expect(api.writes, isEmpty);
        await _tap(t, 'place-home69');
        expect(key('place69'), findsOneWidget);
        expect(key('place-poll69'), findsNothing);
        expect(api.writes, isEmpty);
        await _finish(t);
      },
    );
  }
  testWidgets(
    'Interest is saved, comparison requires a committed answer and no follow is automatic',
    (t) async {
      final api = _Server();
      await _launch(t, api, const Size(390, 844), 1);
      // The invitation goes straight to a question. Topics stay in Explore.
      await _tap(t, 'nav-discover67');
      await _tap(t, 'questions91-door');
      await _tap(t, 'intro75-start');
      expect(key('place-choice69-0'), findsOneWidget);
      expect(api.writes, isEmpty);
      await _back(t);
      await _tap(t, 'discover69-welcome');
      await _tap(t, 'welcome69-next');
      expect(key('welcome69-topic-work'), findsOneWidget);
      await _tap(t, 'welcome69-topic-work');
      await _tap(t, 'welcome69-next');
      for (final id in ['friend', 'work', 'trust']) {
        expect(key('welcome69-round-$id'), findsOneWidget);
        expect(key('intro75-compare-$id'), findsNothing);
      }
      await _tap(t, 'welcome69-round-friend');
      await _tap(t, 'place-choice69-0');
      await _tap(t, 'place-vote81');
      expect(key('place-poll69'), findsOneWidget);
      await _tap(t, 'place-write81');
      await t.enterText(
        key('place-action69'),
        'هوصّله وأقعد معاه بعد ما يخلص.',
      );
      await t.enterText(
        key('place-why69'),
        'عشان أقدر أسمع منه من غير ما نستعجل.',
      );
      await t.pumpAndSettle();
      await _tap(t, 'place-preview69');
      expect(api.writes.map((w) => w['task']), ['topic', 'vote']);
      await _tap(t, 'place-send69');
      expect(key('place-poll69'), findsOneWidget);
      await _back(t);
      expect(key('intro75-compare-friend'), findsOneWidget);
      expect(key('intro75-compare-work'), findsNothing);
      await _tap(t, 'intro75-compare-friend');
      expect(key('perspectives71'), findsOneWidget);
      expect(api.writes.map((w) => w['task']), ['topic', 'vote', 'answer']);
      await _back(t);
      await _tap(t, 'welcome69-finish');
      expect(find.text('جاوبت على ١ من ٣'), findsOneWidget);
      await _finish(t);
    },
  );
}
