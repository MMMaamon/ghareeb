import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/circle.dart';
import 'package:ghareeb/community/home74.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key, nameless91;

Json _user(String id) => {
  'id': id,
  'name': 'اسم $id',
  'avatar': 0,
  'points': 0,
  'created_at': DateTime.utc(2025).toIso8601String(),
};
Json _entry(
  int id,
  String by, {
  int? root,
  int? target,
  String? intent,
  String topic = 'work',
  bool ask = false,
  bool answered = false,
}) => {
  'id': '$id',
  'author_id': by,
  'topic': topic,
  'body': 'كلام في الموقف $id',
  'kind': root == null ? (ask ? 'ask' : 'story') : 'reply',
  if (root != null) 'parent_id': '$root',
  if (target != null) 'reply_to': '$target',
  'intent': intent,
  'has_peer_reply': answered,
  'created_at': DateTime.utc(2026, 1, 1, 0, id).toIso8601String(),
  'helpful': 0,
  'voted': false,
};
Community _board(List<Json> entries, {String? blocked}) => Community.fromJson({
  'me': _user('viewer'),
  'members': [
    for (final id in ['a', 'b', 'c', 'd']) _user(id),
  ],
  'blocked': [if (blocked != null) _user(blocked)],
  'posts': entries,
});
HomePlan74 _plan(Community b, [Set<String> topics = const {}]) =>
    rankHome74(b.threads, b, CircleIndex(b), topics, turns: b.entries.values);

Future<void> _tap(WidgetTester t, String id) async {
  final button = key(id);
  expect(button, findsOneWidget, reason: id);
  await Scrollable.ensureVisible(t.element(button), alignment: .5);
  await t.pumpAndSettle();
  await t.tap(button);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  test(
    'A closed loop links to the exact return and diversity never drops a thread',
    () {
      final rows = [
        _entry(1, 'a'),
        _entry(2, 'b', root: 1),
        _entry(3, 'a', root: 1, target: 2, intent: 'tried'),
        _entry(4, 'c', ask: true),
        _entry(5, 'd', ask: true, answered: true),
        _entry(6, 'd'),
        _entry(7, 'd'),
      ];
      final plan = _plan(_board(rows));
      expect(plan.entries.map((e) => e.id), ['7', '1', '4', '6', '5']);
      expect(plan.hints['1']?.reason, HomeReason74.outcome);
      expect(plan.hints['1']?.anchor.id, '3');
      expect(plan.hints['4']?.reason, HomeReason74.question);
      expect(plan.hints['5'], isNull);
      for (final row in rows) {
        row['helpful'] = 999;
        row['voted'] = true;
      }
      expect(
        _plan(_board(rows.reversed.toList())).entries.map((e) => e.id),
        plan.entries.map((e) => e.id),
      );
      expect(_plan(_board(rows, blocked: 'b')).hints['1'], isNull);
      rows[2].remove('reply_to');
      expect(_plan(_board(rows)).hints['1'], isNull);
    },
  );

  test(
    'Two different public conversations, independent of private activity, inform only new topics',
    () {
      final rows = [
        _entry(1, 'a'),
        _entry(2, 'viewer', root: 1),
        _entry(3, 'a'),
        _entry(4, 'viewer', root: 3),
        _entry(5, 'c'),
        _entry(6, 'c', topic: 'life'),
        _entry(7, 'd'),
      ];
      expect(_plan(_board(rows)).hints['5'], isNull);
      rows[2]['author_id'] = 'b';
      final plan = _plan(_board(rows), {'life'});
      expect(plan.entries.first.id, '6');
      expect(plan.hints['6']?.reason, HomeReason74.chosen);
      expect(plan.hints['5']?.reason, HomeReason74.familiar);
      expect(plan.hints['1'], isNull);
      expect(_plan(_board(rows, blocked: 'b')).hints['5'], isNull);
    },
  );

  test(
    'Large snapshots keep freshness boundaries and direct chains exclude siblings',
    () {
      final rows = [
        for (var i = 1; i <= 30; i++) _entry(i, i.isEven ? 'a' : 'b'),
        _entry(31, 'c', root: 2),
        _entry(32, 'd', root: 2, target: 31),
        _entry(33, 'c', root: 2, target: 32),
      ];
      final plan = _plan(_board(rows));
      expect(plan.entries.take(8).map((e) => e.id), [
        for (var i = 30; i >= 23; i--) '$i',
      ]);
      expect(plan.hints['2']?.reason, HomeReason74.exchange);
      expect(plan.hints['2']?.anchor.id, '33');
      expect(plan.entries.map((e) => e.id).toSet(), hasLength(30));
      rows[3]['quote_unavailable'] = true;
      rows.last['reply_to'] = '31';
      expect(_plan(_board(rows)).hints['2'], isNull);
    },
  );

  testWidgets(
    'Masked explanation opens the actual conversation and allows newest then For You',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      SharedPreferences.setMockInitialValues(nameless91);
      final (w, _) = LocalWorld.pair69();
      await t.pumpWidget(
        LocalPlayground(nameless: true, temporary: true, world: w),
      );
      await t.pumpAndSettle();
      final scope = ProviderScope.containerOf(
        t.element(key('live-home')),
        listen: false,
      );
      final board = scope.read(liveProvider).board!;
      final root = board.threads.singleWhere(
        (e) => e.body.contains('ماتش الخميس'),
      );
      final why = 'home74-why-${root.id}';
      for (var i = 0; i < 22 && key(why).evaluate().isEmpty; i++) {
        await t.drag(key('live-home'), const Offset(0, -315));
        await t.pumpAndSettle();
      }
      await _tap(t, why);
      expect(key('home74-open'), findsOneWidget);
      for (final m in board.members.values.where((m) => m.id != w.viewer)) {
        expect(find.textContaining(m.name), findsNothing);
      }
      await _tap(t, 'home74-open');
      expect(key('branch-reader'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await _tap(t, why);
      await _tap(t, 'home74-newest');
      expect(key('live-scope-newest'), findsOneWidget);
      expect(key(why), findsNothing);
      await _tap(t, 'live-all');
      expect(key('live-scope-newest'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
      expect(t.takeException(), isNull);
    },
  );
}
