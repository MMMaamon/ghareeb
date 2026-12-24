import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:ghareeb/styles/palette.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

Future<(SharedPreferences, List<Json>)> _start(
  WidgetTester t,
  Size size, {
  double scale = 1,
  Map<String, Object> saved = const {},
}) async {
  t.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues(saved);
  final prefs = await SharedPreferences.getInstance();
  final world = LocalWorld.seeded(), sent = <Json>[];
  final client = MockClient((request) async {
    if (request.method == 'POST') {
      sent.add(jsonDecode(utf8.decode(request.bodyBytes)) as Json);
      return http.Response('{"ok":true}', 200);
    }
    final feed = world.feed();
    feed['extended72'] = true;
    feed['safety67'] = {'admin': false, 'cases': <Json>[], 'queue': <Json>[]};
    return http.Response.bytes(utf8.encode(jsonEncode(feed)), 200);
  });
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
  return (prefs, sent);
}

ColorScheme _colors(WidgetTester t) =>
    Theme.of(t.element(key('live-home'))).colorScheme;

Future<void> _tap(WidgetTester t, String id) async {
  await t.ensureVisible(key(id));
  await t.pumpAndSettle();
  await t.tap(key(id));
  await t.pumpAndSettle();
  expect(t.takeException(), isNull, reason: id);
}

void main() {
  setUpAll(loadReviewFonts);

  testWidgets('Colour and brightness change at once and stay on this device', (
    t,
  ) async {
    final (prefs, sent) = await _start(t, const Size(1280, 900));
    expect(_colors(t).primary, AppPalette.violet.accent(false));
    await _tap(t, 'rail-look85');
    await _tap(t, 'look85-teal');
    expect(_colors(t).primary, AppPalette.teal.accent(false));
    // The sheet stays open so both can be tried together.
    await _tap(t, 'look85-dark');
    expect(_colors(t).brightness, Brightness.dark);
    expect(_colors(t).primary, AppPalette.teal.accent(true));
    expect(prefs.getString('ghareeb.palette'), 'teal');
    expect(prefs.getString('ghareeb.appearance'), 'dark');
    expect(jsonEncode(sent), isNot(contains('teal')));
    await _tap(t, 'look85-system');
    expect(_colors(t).brightness, Brightness.light);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('A saved choice is there from the first screen', (t) async {
    await _start(
      t,
      const Size(390, 844),
      saved: {'ghareeb.palette': 'berry', 'ghareeb.appearance': 'dark'},
    );
    expect(_colors(t).primary, AppPalette.berry.accent(true));
    await t.tap(key('live-tab-4'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      key('look85-open'),
      160,
      scrollable: find
          .descendant(
            of: find.byKey(const PageStorageKey('live-account')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('داكن · توت دافئ'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final (size, scale) in const [
    (Size(320, 640), 1.0),
    (Size(320, 640), 2.0),
    (Size(390, 844), 1.0),
  ]) {
    testWidgets('Six choices fit ${size.width} at ${scale}x', (t) async {
      await _start(t, size, scale: scale);
      await t.tap(key('live-tab-4'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        key('look85-open'),
        160,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey('live-account')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await _tap(t, 'look85-open');
      for (final id in ['system', 'light', 'dark', 'violet', 'berry', 'teal']) {
        await _tap(t, 'look85-$id');
      }
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
