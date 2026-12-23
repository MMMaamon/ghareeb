import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Visits {
  final world = LocalWorld.seeded();
  final writes = <Json>[];
  bool opted = true, fail = false;
  String? ticket;

  Future<http.Response> handle(http.Request req) async {
    if (req.method == 'POST') {
      writes.add(jsonDecode(utf8.decode(req.bodyBytes)) as Json);
      if (fail) throw http.ClientException('Offline');
      return http.Response('{"ok":true}', 200);
    }
    final feed = world.feed();
    feed['extended72'] = true;
    feed['safety67'] = {'measure': opted, 'visit74': ticket};
    return http.Response.bytes(utf8.encode(jsonEncode(feed)), 200);
  }

  ProviderContainer open(WidgetTester t) {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final client = MockClient(handle);
    addTearDown(client.close);
    final scope = ProviderContainer(
      overrides: [liveHttpProvider.overrideWithValue(client)],
    );
    addTearDown(scope.dispose);
    return scope;
  }
}

void main() {
  testWidgets('Foreground only, no midnight polling or duplicate visits', (
    t,
  ) async {
    final api = _Visits();
    final scope = api.open(t);
    final live = scope.read(liveProvider.notifier);
    await t.pump();
    expect(scope.read(liveProvider).me?.id, api.world.viewer);
    api.ticket = 'morning';
    await live.refresh();
    expect(api.writes, isEmpty);
    live.active(false);
    await live.refresh();
    expect(api.writes, isEmpty);
    live.active(true);
    await t.pump();
    expect(api.writes, [
      {
        'op': 'safety67',
        'choice': 'visit',
        'viewer': api.world.viewer,
        'ticket': 'morning',
      },
    ]);
    live.active(false);
    live.active(true);
    await t.pump();
    expect(api.writes, hasLength(1));
    api.ticket = 'evening';
    api.opted = false;
    live.active(false);
    live.active(true);
    await t.pump();
    expect(api.writes, hasLength(1));
    live.active(false);
  });

  testWidgets(
    'Visit delivery never stalls a feed, retries only after reopening',
    (t) async {
      final api = _Visits()
        ..ticket = 'today'
        ..fail = true;
      final scope = api.open(t);
      final live = scope.read(liveProvider.notifier);
      await t.pump();
      expect(api.writes, hasLength(1));
      expect(scope.read(liveProvider).offline, isFalse);
      expect(scope.read(liveProvider).busy, isFalse);
      api.fail = false;
      await live.refresh();
      expect(api.writes, hasLength(1));
      live.active(false);
      live.active(true);
      await t.pump();
      expect(api.writes, hasLength(2));
      api.world.useExample(api.world.examples[1]);
      api.ticket = 'someone-else';
      await live.refresh();
      await t.pump();
      expect(api.writes, hasLength(3));
      expect(api.writes.last['viewer'], api.world.viewer);
      expect(api.writes.last['ticket'], 'someone-else');
      live.active(false);
    },
  );
}
