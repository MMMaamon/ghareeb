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
  final queries = <Map<String, String>>[];
  bool extended = true, care = false;
  Json? totals;

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final data = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      expect(request.headers['X-Ghareeb'], '1');
      expect(data['viewer'], world.viewer);
      world.mutate(data);
      writes.add(data);
      return http.Response(jsonEncode({'ok': true, 'care': care}), 200);
    }
    final data = world.feed();
    data['safety67'] = {'admin': false, 'cases': <Json>[]};
    if (extended) data['extended72'] = true;
    if (totals != null) (data['place69'] as Json)['totals'] = totals;
    queries.add(request.url.queryParameters);
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<void> _launch(WidgetTester t, _Server api) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(700, 1800);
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
  setUpAll(loadReviewFonts);

  testWidgets(
    'Connected advanced feed keeps account features and never offers demo personas',
    (t) async {
      final api = _Server();
      await _launch(t, api);
      // The home page is for what people wrote. Explore keeps the questions.
      expect(key('place-home69'), findsNothing);
      await _tap(t, 'nav-publish67');
      expect(key('post-start-free'), findsOneWidget);
      await _tap(t, 'post-start-close');
      await _tap(t, 'nav-portrait67');
      expect(key('profile-share72'), findsOneWidget);
      await _tap(t, 'person91-more');
      expect(key('portrait-all'), findsOneWidget);
      await _back(t);
      expect(key('person91-more'), findsOneWidget);
      await _back(t);
      await _tap(t, 'nav-discover67');
      expect(key('place-home69'), findsNothing);
      await _tap(t, 'questions91-door');
      expect(key('place-home69'), findsOneWidget);
      await _back(t);
      await _tap(t, 'communities94');
      await _tap(t, 'discover67-topic-work');
      await _tap(t, 'topic-follow67');
      expect(api.writes.any((data) => data['op'] == 'daily67'), isTrue);
      await _tap(t, 'live-tab-4');
      for (final id in [
        'account-friends67',
        'account-groups67',
        'account-safety67',
        'live-invite',
        'live-recovery-settings',
      ]) {
        expect(key(id), findsOneWidget, reason: id);
      }
      expect(key('local-picker'), findsNothing);
      expect(key('local-reset'), findsNothing);
      expect(find.text('بدّل الشخصية'), findsNothing);
      await _tap(t, 'account-safety67');
      expect(key('manage72'), findsOneWidget);
      expect(key('manage72-review'), findsNothing);
      expect(key('safety67-screen'), findsNothing);
      await _back(t);
      await _tap(t, 'account-friends67');
      expect(key('ties-tab-1'), findsOneWidget);
      await _back(t);
      await _tap(t, 'account-groups67');
      expect(find.textContaining('تجربة محلية.'), findsNothing);
      await _finish(t);
    },
  );

  testWidgets(
    'Daily story and blind answer are committed via authenticated HTTP before displaying results',
    (t) async {
      final api = _Server();
      await _launch(t, api);
      await _tap(t, 'daily67');
      const words = 'فضلت أسمعه من غير ما أقاطعه، وبعدها سألته محتاج مني إيه.';
      await t.enterText(key('daily67-body'), words);
      await t.pumpAndSettle();
      await _tap(t, 'daily67-publish');
      expect(find.text(words), findsOneWidget);
      await _tap(t, 'daily67-remove');
      expect(find.text(words), findsNothing);
      expect(
        api.writes.map((e) => e['task']),
        containsAllInOrder(['post', 'delete']),
      );
      await _back(t);
      await _tap(t, 'nav-discover67');
      await _tap(t, 'questions91-door');
      await _tap(t, 'place-home69');
      expect(key('place-poll69'), findsNothing);
      await _tap(t, 'place-choice69-0');
      expect(api.writes.any((e) => e['op'] == 'place69'), isFalse);
      await _tap(t, 'place-vote81');
      expect(api.writes.last['task'], 'vote');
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
      expect(api.writes.last['task'], 'vote');
      api.care = true;
      api.totals = {
        for (final id in placeRounds69.keys)
          id: {
            'answers': 400,
            'counts': [100, 120, 90, 90],
          },
      };
      await _tap(t, 'place-send69');
      expect(key('place-poll69'), findsOneWidget);
      expect(api.writes.last['op'], 'place69');
      expect(api.writes.last['task'], 'answer');
      expect(key('care-offer'), findsOneWidget);
      await t.tap(key('care-close'));
      await t.pumpAndSettle();
      expect(key('care-offer'), findsNothing);
      expect(find.textContaining('اختاروا زيك'), findsOneWidget);
      expect(key('place-share80'), findsOneWidget);
      await _tap(t, 'place-more-answers');
      expect(api.queries.last['take'], '60');
      await _finish(t);
    },
  );

  testWidgets(
    'Friends can join a group but a connected session without a vault cannot send plaintext',
    (t) async {
      final api = _Server();
      final w = api.world;
      final a = w.examples.first, b = w.examples[1];
      w.useExample(a);
      await _launch(t, api);
      await _tap(t, 'live-tab-4');
      await _tap(t, 'account-friends67');
      await _tap(t, 'ties-request-$b');
      expect(api.writes.last['action'], 'request');
      await _finish(t);

      w.useExample(b);
      await _launch(t, api);
      expect(t.widget<Badge>(key('live-badge-4')).isLabelVisible, isTrue);
      await _tap(t, 'live-tab-2');
      await _tap(t, 'activity-friends67');
      await _tap(t, 'ties-accept-$a');
      await _tap(t, 'ties-tab-1');
      await _tap(t, 'ties-create');
      await t.enterText(key('ties-text'), 'بعد الماتش');
      await t.pumpAndSettle();
      await _tap(t, 'ties-pick-$a');
      await _tap(t, 'ties-submit');
      final id = api.writes.last['id'] as String;
      expect(key('room-privacy72'), findsOneWidget);
      // These mock HTTP sessions have neither a browser vault nor a roster of
      // keys. Only the isolated demo is allowed to send a plaintext body.
      void expectLockedGroup() {
        expect(t.widget<TextField>(key('ties-message')).enabled, isFalse);
        expect(t.widget<IconButton>(key('ties-send')).onPressed, isNull);
        expect(api.writes.where((w) => w['action'] == 'send'), isEmpty);
      }

      expectLockedGroup();
      expect(api.writes.last['action'], 'create');
      await _finish(t);

      w.useExample(a);
      await _launch(t, api);
      await _tap(t, 'live-tab-2');
      await _tap(t, 'activity-friends67');
      expect(key('ties-message'), findsNothing);
      await _tap(t, 'ties-join-$id');
      expectLockedGroup();
      expect(api.writes.last['viewer'], a);
      expect(api.writes.last['action'], 'join');
      await _finish(t);
    },
  );

  testWidgets(
    'A watched reply notification refreshes before opening the exact branch',
    (t) async {
      final api = _Server();
      final w = api.world;
      final owner = w.examples.first,
          peer = w.examples[1],
          third = w.examples[2];
      final root = w.uuid(), branch = w.uuid(), target = w.uuid();
      w.useExample(owner);
      w.mutate({
        'op': 'publish',
        'kind': 'story',
        'topic': 'relations',
        'id': root,
        'body': 'صاحبي تعبان ومش عايز يتكلم دلوقتي. أقدر أساعده إزاي؟',
        'intent': 'perspective',
      });
      w.useExample(peer);
      w.mutate({
        'op': 'publish',
        'kind': 'reply',
        'topic': 'relations',
        'id': branch,
        'parent': root,
        'body': 'هسيبه يرتاح وأطمن عليه بعدين.',
      });
      w.useExample(owner);
      w.mutate({'op': 'watch71', 'post': branch, 'enabled': true});
      w.useExample(third);
      w.mutate({
        'op': 'publish',
        'kind': 'reply',
        'topic': 'relations',
        'id': target,
        'parent': root,
        'replyTo': branch,
        'body': 'ممكن تسأله حابب نتمشى سوا؟ من غير ضغط عليه.',
      });
      w.useExample(owner);
      await _launch(t, api);
      await _tap(t, 'live-tab-2');
      expect(key('watch71-anchor-$target'), findsOneWidget);
      await _tap(t, 'live-event-$target');
      expect(key('live-thread-entry-$target'), findsOneWidget);
      await _tap(t, 'live-thread-back');
      await _tap(t, 'watch71-manage');
      await _tap(t, 'watch71-mute-$branch');
      expect(api.writes.last['op'], 'watch71');
      expect(api.writes.last['choice'], 'mute');
      await _finish(t);
    },
  );

  testWidgets(
    'Older connected servers do not infer support from community-shaped fields',
    (t) async {
      final api = _Server()..extended = false;
      await _launch(t, api);
      expect(key('nav-discover67'), findsNothing);
      expect(key('place-home69'), findsNothing);
      await _tap(t, 'live-tab-4');
      expect(key('live-invite'), findsOneWidget);
      expect(key('account-friends67'), findsNothing);
      expect(key('account-safety67'), findsNothing);
      expect(api.writes, isEmpty);
      await _finish(t);
    },
  );
}
