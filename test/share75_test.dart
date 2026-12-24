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

/// The fixture only backs the HTTP server. The app has no playground,
/// account switcher, local client, or access to this world.
class _Server {
  final world = LocalWorld.seeded();
  final writes = <Json>[];

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    expect(request.url.query, isEmpty);
    expect(request.url.fragment, isEmpty);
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
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<void> _launch(WidgetTester t, _Server api, String link) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(320, 680);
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
      ],
      child: const LiveNetwork(),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String id) async {
  final target = key(id);
  expect(target, findsOneWidget, reason: id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .4);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
  if (id == 'card75-link' || id == 'card75-text' || id == 'quiz75-link') {
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
  }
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
  test(
    'Only catalogued prompts are shared, not IDs, text, duplicates or destinations',
    () {
      expect(scenarioFocus75(Uri.parse(scenarioLink75('work'))), 'work');
      for (final link in [
        '/?scenario=custom',
        '/q/custom',
        '/q/work?post=me',
        '/?scenario=work&scenario=trust',
        '/?scenario=work&person=p',
        '/?post=me&scenario=friend',
        '/?scenario=street#guess=1.bad',
      ]) {
        expect(scenarioFocus75(Uri.parse(link)), isNull);
      }
      expect(() => scenarioLink75('custom'), throwsArgumentError);
    },
  );
  testWidgets(
    'Invitation opens the exact prompt and exporting the card never includes an alias or a draft',
    (t) async {
      final api = _Server();
      String? clip;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clip = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await _launch(t, api, scenarioLink75('work'));
      expect(key('place69'), findsOneWidget);
      await _tap(t, 'place-share75');
      expect(find.text(placeRounds69['work']!.prompt), findsOneWidget);
      await _tap(t, 'card75-link');
      expect(clip, scenarioLink75('work'));
      await _tap(t, 'card75-text');
      expect(
        clip,
        'لو كنت مكاني\n${placeRounds69['work']!.prompt}\n${scenarioLink75('work')}',
      );
      expect(api.writes, isEmpty);
      if (placeRounds69.length >= 5) {
        await _tap(t, 'card75-quiz');
        for (int i = 0; i < 5; i++) {
          await _tap(t, 'quiz75-option-1');
          await _tap(t, 'quiz75-next');
        }
        expect(t.widget<FilledButton>(key('quiz75-link')).onPressed, isNull);
        await _tap(t, 'quiz75-consent');
        await _tap(t, 'quiz75-link');
        final picks = challengeFocus75(Uri.parse(clip!))!;
        expect(picks.first.id, 'work');
        expect(picks.every((p) => p.vote == 1), isTrue);
        expect(api.writes, isEmpty);
        await _back(t);
      }
      await _back(t);
      await _back(t);
      expect(key('live-home'), findsOneWidget);
      await _finish(t);
    },
  );
  testWidgets(
    'Five guesses need deliberate reveal, stay offline and never affect community results',
    (t) async {
      final picks = [
        for (final key in placeRounds69.keys.take(5)) (id: key, vote: 0),
      ];
      final link = challengeLink75(picks);
      expect(challengeFocus75(Uri.parse(link)), picks);
      expect(challengeFocus75(Uri.parse('$link.extra-1')), isNull);
      expect(
        () => challengeLink75([...picks.take(4), picks.first]),
        throwsArgumentError,
      );
      expect(
        challengeFocus75(Uri.parse(link.replaceFirst('-0', '-9'))),
        isNull,
      );
      final api = _Server();
      await _launch(t, api, link);
      expect(key('quiz75'), findsOneWidget);
      expect(find.textContaining('الرابط فيه اختيارات'), findsOneWidget);
      for (int i = 0; i < 5; i++) {
        expect(key('quiz75-score'), findsNothing);
        await _tap(t, 'quiz75-option-${i == 4 ? 1 : 0}');
        await _tap(t, 'quiz75-next');
      }
      expect(key('quiz75-score'), findsNothing);
      await _tap(t, 'quiz75-reveal');
      expect(key('quiz75-score'), findsOneWidget);
      expect(find.textContaining('4'), findsWidgets);
      expect(api.writes, isEmpty);
      await _finish(t);
    },
  );
}
