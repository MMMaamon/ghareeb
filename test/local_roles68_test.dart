import 'package:ghareeb/community/circle.dart';
import 'package:ghareeb/community/role_pairs.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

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
}

Json _member(String id) => {
  'id': id,
  'name': 'unsearchable-$id',
  'avatar': 2,
  'points': 0,
  'created_at': '2026-12-19T00:00:00Z',
};

Json _row(
  String id,
  String author,
  int minute, {
  String? parent,
  String? to,
  String? quote,
  String? body,
  String topic = 'work',
}) => {
  'id': id,
  'author_id': author,
  'parent_id': parent,
  'reply_to': to,
  'quote_id': quote,
  'topic': topic,
  'kind': parent == null ? 'story' : 'reply',
  'body': body ?? 'Words of $id',
  'created_at': DateTime.utc(2026, 12, 20, 8, minute).toIso8601String(),
  'helpful': 0,
  'voted': false,
};

Community _board(List<Json> entries, {String? blocked, bool signedIn = true}) =>
    Community.fromJson({
      if (signedIn) 'me': _member('me'),
      'members': [
        for (final id in ['host', 'peer', 'writer']) _member(id),
      ],
      if (blocked != null) 'blocked': [_member(blocked)],
      'posts': entries,
    });

void main() {
  List<RolePair> pairs(Community b) => rolePairs(b, CircleIndex(b));
  final rows = [
    _row('post', 'host', 1),
    _row('re', 'peer', 2, parent: 'post'),
    _row('other', 'writer', 3, parent: 'post'),
    _row('no', 'host', 4, parent: 'post', to: 'other'),
    _row('back', 'host', 5, parent: 'post', to: 're'),
    _row('their', 'peer', 6),
    _row('reply', 'host', 7, parent: 'their'),
  ];
  test(
    'same pair, two distinct hosts, only an exact follow-up and deterministic order',
    () {
      final match = pairs(_board(rows.reversed.toList())).single.focus('host');
      expect(match.started.root.id, 'post');
      expect(match.started.response.id, 're');
      expect(match.started.followUp?.id, 'back');
      expect(match.answered.response.id, 'reply');
      expect(match.answered.followUp, isNull);
      expect(match.id, match.focus('peer').id);
    },
  );
  test(
    'replies to someone else do not create a second encounter with the host',
    () {
      final entries = [
        ...rows.take(6),
        _row('nested', 'writer', 7, parent: 'their'),
        _row('misleading', 'host', 8, parent: 'their', to: 'nested'),
        _row('same', 'host', 10, parent: 'post'),
      ];
      expect(pairs(_board(entries)), isEmpty);
    },
  );
  test(
    'an unavailable link, revoked account or blocked participant removes the pair',
    () {
      for (final b in [
        _board(rows, blocked: 'peer'),
        _board(rows, signedIn: false),
        _board([
          ...rows.take(6),
          {...rows.last, 'reply_target_unavailable': true},
        ]),
        _board([
          ...rows.take(6),
          {...rows.last, 'topic': 'money'},
        ]),
        _board(rows.where((r) => r['id'] != 'post').toList()),
      ]) {
        expect(pairs(b), isEmpty);
      }
    },
  );
  test(
    'a reload builds a new read-only projection for each of the four people',
    () {
      final w = LocalWorld.decode(LocalWorld.seeded().encode());
      for (final id in w.examples) {
        w.useExample(id);
        final matches = pairs(Community.fromJson(w.feed()));
        expect(matches.where((p) => p.includes(id)), isNotEmpty);
        expect(matches.map((p) => p.id).toSet(), hasLength(matches.length));
      }
    },
  );

  setUpAll(loadReviewFonts);
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Two stories, role switch, alias choice, profile and exact reply branch $variant',
      (t) async {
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
        final world = LocalWorld.seeded();
        await t.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('review-screen'),
            child: LocalPlayground(
              nameless: true,
              temporary: true,
              world: world,
            ),
          ),
        );
        await t.pumpAndSettle();
        final scope = ProviderScope.containerOf(
          t.element(key('live-home')),
          listen: false,
        );

        final board = scope.read(liveProvider).board!;
        final rows = pairs(board);
        final first = rows.first;
        final root = first.started.root;
        final other = first.answered.root;
        await _tap(t, 'nav-discover67');
        await _tap(t, 'communities94');
        await _tap(t, 'roles68-discover');
        expect(key('roles68'), findsOneWidget);
        expect(key('roles68-words-${root.id}'), findsOneWidget);
        expect(key('roles68-words-${other.id}'), findsOneWidget);
        final otherUser = first.first == world.viewer
            ? first.second
            : first.first;
        expect(find.text(board.members[otherUser]!.name), findsNothing);
        await saveReview(t, 'local-roles68-$variant');
        await _tap(t, 'roles68-mask');
        expect(find.text(board.members[otherUser]!.name), findsWidgets);
        await _tap(t, 'roles68-mask');
        await _tap(t, 'roles68-swap');
        expect(find.text(board.members[otherUser]!.name), findsNothing);
        final one = t.getCenter(key('roles68-words-${root.id}'));
        final two = t.getCenter(key('roles68-words-${other.id}'));
        expect(size.width > 1000 ? two.dx > one.dx : two.dy < one.dy, isTrue);
        await _tap(t, 'roles68-path-${first.answered.response.id}');
        expect(key('branch-reader'), findsOneWidget);
        final answerStep = key('branch-step-${first.answered.response.id}');
        if (answerStep.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            answerStep,
            190,
            scrollable: find
                .descendant(
                  of: key('branch-reader'),
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w is Scrollable &&
                        w.axisDirection == AxisDirection.down,
                  ),
                )
                .first,
            maxScrolls: 8,
          );
          await t.pumpAndSettle();
        }
        expect(answerStep, findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await _tap(t, 'roles68-next');
        expect(key('roles68-words-${rows[1].started.root.id}'), findsOneWidget);
        await _tap(t, 'roles68-filter-true');
        expect(find.text('أنت'), findsWidgets);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await _tap(t, 'live-tab-2');
        final actor = scope.read(liveProvider).activity.first['actor'];
        final alias = board.members[actor]!.name;
        expect(find.textContaining(alias), findsNothing);
        await _tap(t, 'social-mask68');
        expect(find.textContaining(alias), findsWidgets);
        expect(key('social-mask68'), findsNothing);
        // Hiding them again is a choice beside the colours.
        await _tap(t, 'live-tab-4');
        await t.scrollUntilVisible(
          key('look85-open'),
          200,
          scrollable: find
              .descendant(
                of: find.byKey(const PageStorageKey('live-account')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await _tap(t, 'look85-open');
        await _tap(t, 'names91');
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await _tap(t, 'live-tab-2');
        expect(find.textContaining(alias), findsNothing);
        if (size.width < 1200) await _tap(t, 'live-activity-reply');
        expect(key('continue68'), findsOneWidget);
        await _tap(t, 'continue68-next');
        await saveReview(t, 'local-continue68-$variant');
        await _tap(t, 'continue68-person');
        expect(key('live-profile'), findsOneWidget);
        expect(key('live-profile-name'), findsNothing);
        await _tap(t, 'roles68-profile');
        expect(key('roles68-filter-true'), findsNothing);
        expect(key('roles68'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
        expect(t.takeException(), isNull);
      },
    );
  }
}
