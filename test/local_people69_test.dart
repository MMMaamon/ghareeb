import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/community/circle.dart';
import 'package:ghareeb/community/people69.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

Future<void> _open(WidgetTester t, String name) async {
  final button = key(name);
  expect(button, findsOneWidget, reason: name);
  if (button.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(button), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(button.hitTestable(), findsOneWidget, reason: name);
  await t.tap(button);
  await t.pumpAndSettle();
}

Future<LocalWorld> _mount(
  WidgetTester t, {
  Size size = const Size(390, 844),
  double scale = 1,
  bool dark = false,
}) async {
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
  final w = LocalWorld.seeded();
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(
        nameless: true,
        temporary: true,
        world: w,
        vault: (op) async => switch (op['op']) {
          'create' => {
            'local': w.uuid(),
            'vault': {'pub': w.uuid()},
          },
          'open' => {'body': 'اختبار رد فوري مستقل'},
          'seal' => {'box': 'bc' * 62},
          _ => throw StateError('unexpected action'),
        },
      ),
    ),
  );
  await t.pumpAndSettle();

  return w;
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('live-home')), listen: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  test(
    'shared records have independent sessions, access controls and gated decisions',
    () {
      final (a, b) = LocalWorld.pair69();
      final who = a.viewer, peer = b.viewer;
      expect(peer, isNot(who));
      a.mutate({
        'op': 'place69',
        'scenario': 'friend',
        'task': 'answer',
        'vote': 1,
        'action': 'هكلمه الأول قبل ما أتحرك.',
        'why': 'لازم أفهم هو زعلان مني ليه.',
      });
      expect(a.placeView69()['answered'], contains('friend'));
      expect(b.placeView69()['answered'], isNot(contains('friend')));
      expect(
        () => b.mutate({'op': 'avatar69', 'viewer': who, 'avatar': 2}),
        throwsA(isA<CommunityError>()),
      );
      final previous = b.members[who]!['name'];
      a.mutate({'op': 'avatar69', 'avatar': 7});
      expect(b.members[who]!['avatar'], 7);
      expect(b.members[who]!['name'], previous);
      expect(
        () => a.mutate({'op': 'avatar69', 'avatar': -1}),
        throwsA(isA<CommunityError>()),
      );
      a.mutate({'op': 'block', 'member': peer, 'enabled': true});
      expect(
        LiveState.fromJson(b.snapshot()).board!.members.containsKey(who),
        isFalse,
      );
      expect(a.viewer, who);
      expect(b.viewer, peer);
    },
  );
  test(
    'two protected local accounts share social records but not sessions or passwords',
    () {
      final (a, b) = LocalWorld.pair69();
      a.leave();
      b.leave();
      Json input(String name) => {
        'op': 'register',
        'username': name,
        'password': '1' * 64,
        'vault': {
          'pub': 'key-$name',
          'wrapped': 'sealed',
          'backup': 'test',
          'proof': 'a' * 64,
        },
      };
      a.accountAction(input('someone'));
      a.join({'adult': true, 'avatar': 1});
      expect(
        () => b.accountAction({...input('someone'), 'op': 'login'}),
        throwsA(isA<CommunityError>()),
      );
      b.accountAction(input('elsewhere'));
      b.join({'adult': true, 'avatar': 2});
      final left = a.viewer;
      final right = b.viewer;
      expect(left, isNot(right));
      a.mutate({'op': 'follow', 'member': right, 'enabled': true});
      b.mutate({'op': 'follow', 'member': left, 'enabled': true});
      expect(a.mutual(left, right), isTrue);
      expect(b.mutual(right, left), isTrue);
      final channel = a.direct(right)['channel'];
      void send(LocalWorld from, LocalWorld to) => from.direct(
        to.viewer,
        write: {
          'op': 'send',
          'channel': channel,
          'member': to.viewer,
          'viewer': from.viewer,
          'id': from.uuid(),
          'box': 'a2' * 60,
        },
      );
      send(a, b);
      send(b, a);
      expect(b.direct(left)['messages'], hasLength(2));
      expect(a.direct(right)['messages'], hasLength(2));
      a.leave();
      expect(b.viewer, right);
      expect(a.snapshot()['signedIn'], false);
      expect(b.snapshot()['signedIn'], true);
    },
  );
  test(
    'only current public turns support a suggestion; ranking keeps all entries',
    () {
      final w = LocalWorld.seeded();
      final b = LiveState.fromJson(w.snapshot()).board!;
      final rows = meetings(b, CircleIndex(b));
      expect(rows, isNotEmpty);
      for (final m in rows) {
        expect(m.theirs.authorId, m.person);
        expect(m.person, isNot(w.viewer));
        if (m.earlier != null) {
          expect(
            m.earlier!.parent ?? m.earlier!.id,
            isNot(m.theirs.parent ?? m.theirs.id),
          );
        }
        if (m.mine != null) expect(m.mine!.authorId, w.viewer);
      }
      final threads = b.threads.toList();
      final ranked = rankHome69(threads, b, {threads.last.topic});
      expect(ranked, unorderedEquals(threads));
      expect(ranked.first.topic, threads.last.topic);
      expect(rankHome69(threads, b, {}).first, threads.first);
      w.mutate({'op': 'block', 'member': rows.first.person, 'enabled': true});
      final next = LiveState.fromJson(w.snapshot()).board!;
      expect(
        meetings(
          next,
          CircleIndex(next),
        ).any((e) => e.person == rows.first.person),
        isFalse,
      );
    },
  );
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Public examples stay masked, contextual and reversible $variant',
      (t) async {
        final world = await _mount(t, size: size, scale: scale, dark: dark);
        final state = _scope(t).read(liveProvider);
        final b = state.board!;
        await _open(t, 'nav-discover67');
        await _open(t, 'discover69-people');
        void masked() {
          for (final m in b.members.values) {
            expect(find.textContaining(m.name), findsNothing);
          }
        }

        masked();
        await _open(t, 'discover74-lens-differentPeople');
        final original = world.examples.singleWhere(
          (id) => key('evidence74-$id').evaluate().isNotEmpty,
        );
        final source = b.entries.values.singleWhere(
          (e) =>
              e.authorId == original &&
              key('discover74-turn-${e.id}').evaluate().isNotEmpty,
        );
        await _open(t, 'discover74-why');
        expect(key('discover74-details'), findsOneWidget);
        await _open(t, 'discover74-other');
        expect(key('discover74-details'), findsNothing);
        final later = b.entries.values.singleWhere(
          (e) =>
              e.authorId == original &&
              key('discover74-turn-${e.id}').evaluate().isNotEmpty,
        );
        expect(later.parent, isNot(source.parent));
        final circle = CircleIndex(b);
        expect(
          circle.contextFor(later)!.authorId,
          isNot(circle.contextFor(source)!.authorId),
        );
        await _open(t, 'discover74-other');
        await _open(t, 'discover74-skip');
        expect(key('evidence74-$original'), findsNothing);
        expect(world.blocked(original, world.viewer), isFalse);
        await _open(t, 'discover74-undo');
        expect(key('discover74-turn-${source.id}'), findsOneWidget);
        masked();
        await _open(t, 'people69-toggle');
        expect(find.textContaining(b.members[original]!.name), findsWidgets);
        await _open(t, 'people69-toggle');
        masked();
        Navigator.of(t.element(key('people69'))).pop();
        await t.pumpAndSettle();
        await _finish(t);
      },
    );
    testWidgets(
      'Compare people and test simultaneous independent sessions $variant',
      (t) async {
        final w = await _mount(t, size: size, scale: scale, dark: dark);
        final id = _scope(t).read(liveProvider).me!.id;
        await _open(t, 'nav-discover67');
        await _open(t, 'discover69-people');
        expect(key('people69'), findsOneWidget);
        await saveReview(t, 'local-people69-$variant');
        Navigator.of(t.element(key('people69'))).pop();
        await t.pumpAndSettle();
        await _open(t, 'local-picker');
        await _open(t, 'local-dual69');
        expect(key('dual69'), findsOneWidget);
        expect(t.takeException(), isNull);
        await saveReview(t, 'local-dual69-$variant');
        if (size.width < 800) {
          final a = _scope(t).read(liveProvider).me!.id;
          expect(a, isNot(id));
          await _open(t, 'dual69-side-1');
          expect(_scope(t).read(liveProvider).me!.id, isNot(a));
          await _open(t, 'dual69-side-0');
          expect(_scope(t).read(liveProvider).me!.id, a);
        } else {
          final contexts = key('live-home')
              .evaluate()
              .map((e) => ProviderScope.containerOf(e, listen: false))
              .toList();
          expect(contexts, hasLength(2));
          final a = contexts.first.read(liveProvider).me!.id;
          final b = contexts.last.read(liveProvider).me!.id;
          expect(a, isNot(b));
          final future = contexts.first.read(liveProvider.notifier).send(
            'avatar69',
            {'avatar': 4},
          );
          await t.pumpAndSettle();
          await future;
          expect(contexts.last.read(liveProvider).board!.members[a]!.avatar, 4);
          for (final entry in ['live-direct-$b', 'live-direct-$a']) {
            final nav = key('live-tab-3');
            await t.tap(entry.endsWith(b) ? nav.first : nav.last);
            await t.pumpAndSettle();
            await _open(t, entry);
          }
          await t.enterText(
            key('live-chat-body').first,
            'اختبار رد فوري مستقل',
          );
          await t.pumpAndSettle();
          await t.tap(key('live-chat-send').first);
          await t.pumpAndSettle();
          expect(find.text('اختبار رد فوري مستقل'), findsNWidgets(2));
        }
        await _open(t, 'dual69-exit');
        await _open(t, 'live-confirm');
        expect(_scope(t).read(liveProvider).me!.id, id);
        expect(w.viewer, id);
        await _finish(t);
      },
    );
  }
}
