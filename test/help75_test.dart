// All transport, tickets and review data in this test are in memory.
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

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

class _ReviewApi {
  final world = LocalWorld.seeded();
  final history = <Json>[];
  bool allowed = true;
  static const ticket = 'ab82fe99-10a8-4b86-9983-7ba279ebf5b3';
  Future<http.Response> handle(http.Request req) async {
    if (req.method == 'POST') {
      final data = jsonDecode(utf8.decode(req.bodyBytes)) as Json;
      expect(data['choice'], 'help75');
      expect(data['viewer'], world.viewer);
      history.add(data);
      final response = <String, dynamic>{
        'ok': true,
        'staffed': false,
        if (data['task'] == 'list')
          'items': [
            if (history.any((m) => m['task'] == 'create'))
              {
                'id': ticket,
                'scope': 'support',
                'reason': 'technical',
                'closed': false,
                'at': DateTime.now().toUtc().toIso8601String(),
              },
          ],
        if (data['task'] == 'read') ...{
          'scope': 'support',
          'reason': 'technical',
          'closed': false,
          'note': 'تعذّر فتح الملف',
        },
      };
      return http.Response.bytes(utf8.encode(jsonEncode(response)), 200);
    }
    final feed = world.feed();
    feed['extended72'] = true;
    feed['safety67'] = {'admin': allowed, 'cases': <Json>[], 'queue': <Json>[]};
    return http.Response.bytes(utf8.encode(jsonEncode(feed)), 200);
  }
}

Future<void> _tap(WidgetTester t, String id) async {
  final f = key(id);
  if (f.evaluate().isEmpty && id.startsWith('manage')) {
    final scroll = find
        .descendant(of: key('manage72'), matching: find.byType(Scrollable))
        .first;
    await t.scrollUntilVisible(
      f,
      id == 'manage74-retention' ? -160 : 160,
      maxScrolls: 12,
      scrollable: scroll,
    );
    await t.pumpAndSettle();
  }
  expect(f, findsOneWidget, reason: id);
  if (f.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(f), alignment: .4);
    await t.pumpAndSettle();
  }
  await t.tap(f);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull, reason: id);
}

Future<void> _open(WidgetTester t, Size size, _ReviewApi api) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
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
  await _tap(t, 'live-tab-4');
  if (key('account-safety67').evaluate().isEmpty) {
    await t.scrollUntilVisible(
      key('account-safety67'),
      180,
      scrollable: find
          .descendant(
            of: find.byKey(const PageStorageKey('live-account')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.pumpAndSettle();
  }
  await _tap(t, 'account-safety67');
  expect(key('manage72'), findsOneWidget);
  expect(key('safety67-screen'), findsNothing);
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(loadReviewFonts);
  for (final size in const [Size(390, 844), Size(1280, 900)]) {
    testWidgets(
      'Support requests are opt-in and reveal no private conversation on ${size.width}',
      (t) async {
        final api = _ReviewApi();
        await _open(t, size, api);
        await _tap(t, 'manage75-help');
        expect(key('help75'), findsOneWidget);
        expect(find.textContaining('مفيش مشرف متاح'), findsOneWidget);
        await _tap(t, 'help75-new');
        await t.enterText(key('help75-text'), 'تعذّر فتح الملف');
        await t.pumpAndSettle();
        await _tap(t, 'help75-send');
        final sent = api.history.singleWhere((h) => h['task'] == 'create');
        expect(sent['note'], 'تعذّر فتح الملف');
        expect(sent['scope'], 'support');
        expect(sent.containsKey('copy'), isFalse);
        await _tap(t, 'help75-item-${_ReviewApi.ticket}');
        expect(find.text('تعذّر فتح الملف'), findsOneWidget);
        await _finish(t);
      },
    );
  }
}
