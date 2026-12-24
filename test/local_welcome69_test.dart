import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/identity/look.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

Future<void> _tap(WidgetTester t, String name) async {
  final target = key(name);
  expect(target, findsOneWidget, reason: name);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .5);
    await t.pumpAndSettle();
  }
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<LocalWorld> _start(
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
      for (int i = 0; i < 8; i++) {
        if (!context.mounted) return;
        await precacheImage(
          AssetImage(PersonaAvatar.characterAsset(i)),
          context,
        );
      }
    });
  }
  SharedPreferences.setMockInitialValues({});
  final world = LocalWorld.seeded();
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(temporary: true, world: world),
    ),
  );
  await t.pumpAndSettle();
  await _tap(t, 'nav-discover67');
  await _tap(t, 'discover69-welcome');
  return world;
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

LiveState _current(WidgetTester t) => ProviderScope.containerOf(
  t.element(key('welcome69')),
  listen: false,
).read(liveProvider);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  test(
    'Local character drawings are bounded and scoped to the current viewer',
    () {
      final world = LocalWorld.seeded();
      final viewer = world.viewer;
      final other = world.examples.firstWhere((id) => id != viewer);
      final oldPeer = {...world.members[other]!};
      final original = LiveState.fromJson(world.snapshot()).me!;
      void change(String member, Object? index) =>
          world.mutate({'op': 'avatar69', 'viewer': member, 'avatar': index});
      for (final value in [-1, Look.count, '1', null, 1.2]) {
        expect(() => change(viewer, value), throwsA(isA<CommunityError>()));
      }
      expect(() => change(other, 3), throwsA(isA<CommunityError>()));
      expect(world.members[other], oldPeer);
      expect(world.members[viewer]!['avatar'], original.avatar);
      change(viewer, 5);
      change(viewer, 2);
      final current = LiveState.fromJson(
        LocalWorld.decode(world.encode()).snapshot(),
      ).me!;
      expect(current.avatar, 2);
      expect(current.id, viewer);
      expect(current.name, original.name);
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
      'Optional welcome saves only the active drawing and topics at $variant',
      (t) async {
        final w = await _start(t, size: size, scale: scale, dark: dark);
        final me = _current(t).me!;
        final entries = w.posts.keys.toSet();
        final following = w.follows.length;
        final images = (me.avatar + 4) % 8;
        await _tap(t, 'welcome69-avatar-$images');
        expect(_current(t).me!.avatar, me.avatar);
        await saveReview(t, 'local-welcome69-$variant');
        await _tap(t, 'welcome69-next');
        expect(_current(t).me!.avatar, images);
        expect(_current(t).me!.name, me.name);
        await _tap(t, 'welcome69-topic-work');
        await _tap(t, 'welcome69-topic-life');
        await saveReview(t, 'local-interests69-$variant');
        await _tap(t, 'welcome69-topic-work');
        expect(_current(t).daily67['topics'], ['life']);
        await _tap(t, 'welcome69-next');
        for (final id in ['friend', 'work', 'trust']) {
          expect(key('welcome69-round-$id'), findsOneWidget);
        }
        await saveReview(t, 'local-start69-$variant');
        await _tap(t, 'welcome69-back');
        expect(_current(t).daily67['topics'], ['life']);
        await _tap(t, 'welcome69-next');
        await _tap(t, 'welcome69-finish');
        expect(key('welcome69'), findsNothing);
        expect(w.posts.keys.toSet(), entries);
        expect(w.follows.length, following);
        final restored = LocalWorld.decode(w.encode());
        expect(restored.dailyView67()['topics'], ['life']);
        restored.useExample(restored.examples.firstWhere((id) => id != me.id));
        expect(restored.dailyView67()['topics'], isEmpty);
        await _finish(t);
      },
    );
  }

  testWidgets('Closing the optional welcome leaves the drawing as it was', (
    t,
  ) async {
    final w = await _start(t);
    final avatar = _current(t).me!.avatar;
    await _tap(t, 'welcome69-avatar-${(avatar + 1) % 8}');
    await _tap(t, 'welcome69-close');
    expect(w.members[w.viewer]!['avatar'], avatar);
    await _tap(t, 'discover69-place');
    expect(key('place69'), findsOneWidget);
    await _finish(t);
  });

  testWidgets(
    'A newcomer can skip topics and enter one specific round before seeing anyone’s answer',
    (t) async {
      await _start(t);
      await _tap(t, 'welcome69-next');
      await _tap(t, 'welcome69-next');
      expect(_current(t).daily67['topics'], isEmpty);
      expect(_current(t).place69['answered'], isEmpty);
      await _tap(t, 'welcome69-round-trust');
      expect(key('place69'), findsOneWidget);
      expect(find.text(placeRounds69['trust']!.prompt), findsWidgets);
      await _finish(t);
    },
  );

  testWidgets(
    'Skipping all three questions still allows meeting other people',
    (t) async {
      final w = await _start(t);
      final before = w.placeView69()['answered'];
      await _tap(t, 'welcome69-next');
      await _tap(t, 'welcome69-next');
      await _tap(t, 'welcome69-people');
      expect(key('people69'), findsOneWidget);
      expect(w.placeView69()['answered'], before);
      expect(w.dailyView67()['topics'], isEmpty);
      await _finish(t);
    },
  );
}
