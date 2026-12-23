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

const _ticket = '0f102030405060708090aabbccddeeff';
const _revision = '100244668898abcdef12345678910123';
const _content = 'محتوى تجريبي للمراجعة بعد الضغط على زر العرض.';

class _ReviewApi {
  final world = LocalWorld.seeded();
  final writes = <Json>[];
  bool allowed = true, inspected = false, resolved = false;
  String filter = 'all';
  bool measure = false;
  Json? retention;

  Json dashboard() {
    final open = resolved ? 0 : 1;
    final visible = !resolved && {'all', 'overdue', 'privacy'}.contains(filter);
    return {
      'admin': allowed,
      'paused': false,
      'measure': measure,
      // The permission gate must also hide stale dashboard data on revocation.
      if (retention != null) 'retention74': retention,
      'cases': <Json>[],
      'queue': [
        if (allowed && visible)
          {
            'post': _ticket,
            'version': _revision,
            'status': 'referred',
            'age': 27,
            'reason': 'privacy',
            'reasons': ['privacy'],
            'reports': 2,
            if (inspected) ...{
              'body': _content,
              'previewUntil': DateTime.now()
                  .add(const Duration(minutes: 2))
                  .toUtc()
                  .toIso8601String(),
            },
          },
      ],
      if (allowed)
        'review73': {
          'page': 0,
          'pages': 1,
          'filter': filter,
          'counts': {
            'all': open,
            'overdue': open,
            'privacy': open,
            'abuse': 0,
            'spam': 0,
            'appeals': 0,
          },
          'stats': {
            'open': open,
            'overdue': open,
            'appeals': 0,
            'blocked': 4,
            'paused': 1 - open,
            'hidden': 1 - open,
            'restored': 2,
            'closed': 3,
            'abuse': 0,
            'defense': {'abuse': 1, 'copy': 3, 'reach': 2, 'signup': 4},
            'audit': [
              {'choice': 'pause', 'hours': 72, 'age': 3},
              {'choice': 'restore', 'age': 4},
            ],
          },
        },
    };
  }

  Future<http.Response> handle(http.Request req) async {
    expect(req.url.path, '/api/community');
    if (req.method == 'POST') {
      final data = jsonDecode(utf8.decode(req.bodyBytes)) as Json;
      expect(req.headers['X-Ghareeb'], '1');
      expect(data['viewer'], world.viewer);
      expect(data['op'], 'safety67');
      expect(allowed, isTrue);
      expect(data.containsKey('admin'), isFalse);
      expect(data.containsKey('body'), isFalse);
      if (data['choice'] == 'measure') {
        measure = data['enabled'] as bool;
      } else if (data['choice'] == 'reviewFilter') {
        filter = data['filter'] as String;
        expect(data['page'], 0);
      } else {
        expect(data['post'], _ticket);
        expect(data['version'], _revision);
        expect(data['phase'], 'referred');
        if (data['choice'] == 'inspect') {
          inspected = true;
        } else {
          expect(inspected, isTrue);
          expect(data['choice'], 'pause');
          expect(data['hours'], 1);
          resolved = true;
        }
      }
      writes.add(data);
      return http.Response('{"ok":true}', 200);
    }
    final feed = world.feed();
    feed['extended72'] = true;
    feed['safety67'] = dashboard();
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
      'Return metrics require consent and admin rights at ${size.width}',
      (t) async {
        final api = _ReviewApi()
          ..retention = {
            'minimum': 10,
            'total': [
              {'day': 1, 'returned': 7, 'eligible': 20},
              {'day': 7, 'returned': 3, 'eligible': 5},
            ],
            'cohorts': [
              {
                'start': '2026-01-12',
                'rows': [
                  {'day': 1, 'returned': 4, 'eligible': 10},
                ],
              },
            ],
          };
        await _open(t, size, api);
        final scope = ProviderScope.containerOf(
          t.element(key('manage72')),
          listen: false,
        );
        await _tap(t, 'manage72-measure');
        expect(api.measure, isTrue);
        await _tap(t, 'manage72-measure');
        expect(api.measure, isFalse);
        await _tap(t, 'manage74-retention');
        final fmt = MaterialLocalizations.of(
          t.element(key('manage72')),
        ).formatDecimal;
        expect(find.text('${fmt(35)}%'), findsOneWidget);
        expect(find.text('${fmt(60)}%'), findsNothing);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        await _tap(t, 'retention74-period');
        await t.tap(find.textContaining('أسبوع الموافقة من').last);
        await t.pumpAndSettle();
        expect(find.text('${fmt(40)}%'), findsOneWidget);
        api.retention = {'minimum': 10, 'total': <Json>[], 'cohorts': <Json>[]};
        await scope.read(liveProvider.notifier).refresh();
        await t.pumpAndSettle();
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.text('لسّه مفيش عيّنة كافية'), findsOneWidget);
        api.allowed = false;
        await scope.read(liveProvider.notifier).refresh();
        await t.pumpAndSettle();
        expect(key('manage74-retention'), findsNothing);
        expect(key('retention74'), findsNothing);
        await _finish(t);
      },
    );
    testWidgets(
      'Admin queue filters, masked inspection and duration confirmation at ${size.width}',
      (t) async {
        final api = _ReviewApi();
        await _open(t, size, api);
        await _tap(t, 'manage72-review');
        expect(find.text(_content), findsNothing);
        await _tap(t, 'manage73-filter-appeals');
        expect(api.filter, 'appeals');
        expect(key('manage72-inspect-$_ticket'), findsNothing);
        await _tap(t, 'manage73-filter-overdue');
        expect(api.filter, 'overdue');
        expect(
          t.widget<ChoiceChip>(key('manage73-filter-overdue')).selected,
          isTrue,
        );
        expect(find.text(_content), findsNothing);
        await _tap(t, 'manage72-inspect-$_ticket');
        expect(find.text(_content), findsOneWidget);
        await _tap(t, 'manage72-pause-$_ticket');
        expect(key('manage73-hours-72'), findsOneWidget);
        await _tap(t, 'manage73-hours-1');
        expect(api.resolved, isFalse);
        await _tap(t, 'live-confirm');
        expect(api.resolved, isTrue);
        expect(find.text(_content), findsNothing);
        expect(api.writes.map((e) => e['choice']), [
          'reviewFilter',
          'reviewFilter',
          'inspect',
          'pause',
        ]);
        await _tap(t, 'manage73-stats');
        expect(api.writes, hasLength(4));
        await _finish(t);
      },
    );
    testWidgets(
      'Losing moderator access removes previews and review controls at ${size.width}',
      (t) async {
        final api = _ReviewApi();
        await _open(t, size, api);
        final scope = ProviderScope.containerOf(
          t.element(key('manage72')),
          listen: false,
        );
        await _tap(t, 'manage72-review');
        await _tap(t, 'manage72-inspect-$_ticket');
        expect(find.text(_content), findsOneWidget);
        api.allowed = false;
        await scope.read(liveProvider.notifier).refresh();
        await t.pumpAndSettle();
        expect(key('manage72-review'), findsNothing);
        expect(key('manage73-stats'), findsNothing);
        expect(key('manage72-pause-$_ticket'), findsNothing);
        expect(find.text(_content), findsNothing);
        expect(api.writes, hasLength(1));
        await _finish(t);
      },
    );
  }
}
