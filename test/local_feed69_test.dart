import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/identity/avatar.dart';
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
      child: LocalPlayground(nameless: true, temporary: true, world: w),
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
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';

    testWidgets(
      'The new home routes by intent and keeps questions blind $variant',
      (t) async {
        final w = await _mount(t, size: size, scale: scale, dark: dark);
        final board = _scope(t).read(liveProvider).board!;
        expect(find.text(placeRounds69['friend']!.prompt), findsOneWidget);
        expect(key('place-home69'), findsOneWidget);
        // Exploring has its own place in the navigation bar, and the box for
        // writing stays a single action.
        expect(key('welcome-home69'), findsNothing);
        expect(key('feed-discover69'), findsNothing);
        for (final id in ['live-all', 'live-following']) {
          expect(key(id), findsOneWidget);
        }
        expect(key('feed-waiting69'), findsNothing);
        expect(find.textContaining('هوصّله وفي طريق الرجوع'), findsNothing);
        for (final m in board.members.values.where((m) => m.id != w.viewer)) {
          expect(find.textContaining(m.name), findsNothing);
        }
        await saveReview(t, 'local-foryou69-$variant');
        await _open(t, 'live-feed-options');
        await _open(t, 'live-select-advice');
        // The open section keeps a tab, so there is always a way back.
        expect(key('feed-waiting69'), findsOneWidget);
        expect(key('place-home69'), findsNothing);
        expect(key('live-card-${board.threads.first.id}'), findsNothing);
        expect(key('live-card-${board.threads[1].id}'), findsOneWidget);
        await saveReview(t, 'local-waiting69-$variant');
        await _open(t, 'live-feed-options');
        expect(key('live-select-newest'), findsOneWidget);
        expect(key('live-select-recent'), findsOneWidget);
        await saveReview(t, 'local-filters69-$variant');
        await _open(t, 'live-select-newest');
        expect(key('live-scope-newest'), findsOneWidget);
        expect(key('live-card-${board.threads.first.id}'), findsOneWidget);
        await _open(t, 'live-following');
        expect(key('circle-filter-all'), findsOneWidget);
        await _open(t, 'live-all');
        expect(key('place-home69'), findsOneWidget);
        await _open(t, 'nav-discover67');
        if (key('discover67-daily').evaluate().isEmpty) {
          await t.scrollUntilVisible(
            key('discover67-daily'),
            200,
            scrollable: find
                .descendant(
                  of: find.byKey(const PageStorageKey('discover67')),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        expect(key('discover67-daily'), findsOneWidget);
        await _finish(t);
      },
    );
  }
}
