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
  await _open(t, 'nav-discover67');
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
      'Discovery keeps public words anonymous and reversible at $variant',
      (t) async {
        final w = await _mount(t, size: size, scale: scale, dark: dark);
        expect(key('discover67-daily'), findsOneWidget);
        expect(key('discover67-card-${w.viewer}'), findsNothing);
        final board = _scope(t).read(liveProvider).board!;
        for (final m in board.members.values.where((m) => m.id != w.viewer)) {
          expect(find.textContaining(m.name), findsNothing);
        }
        await saveReview(t, 'local-discover67-$variant');
        await _open(t, 'discover67-reason-shared');
        final person = w.examples.firstWhere(
          (id) => key('discover67-card-$id').evaluate().isNotEmpty,
        );
        expect(person, isNot(w.viewer));
        final visible = board.entries.values
            .where(
              (e) =>
                  e.authorId == person &&
                  key('discover67-thread-${e.id}').evaluate().isNotEmpty,
            )
            .single;
        expect(visible.parent, isNotNull);
        expect(
          board.entries.values.any(
            (mine) =>
                mine.authorId == w.viewer &&
                mine.parent == visible.parent &&
                mine.replyTo == visible.replyTo,
          ),
          isTrue,
        );
        await _open(t, 'discover67-dismiss-$person');
        expect(key('discover67-card-$person'), findsNothing);
        expect(w.blocked(person, w.viewer), isFalse);
        await _open(t, 'discover67-reset');
        expect(key('discover67-card-$person'), findsOneWidget);
        await _open(t, 'discover67-week');
        expect(t.takeException(), isNull);
        await _finish(t);
      },
    );
  }

  testWidgets(
    'Blocked voices do not reappear under another reason or on reset',
    (t) async {
      final w = await _mount(t);
      await _open(t, 'discover67-reason-conversation');
      final other = w.examples.firstWhere(
        (id) => key('discover67-card-$id').evaluate().isNotEmpty,
      );
      await _open(t, 'discover67-dismiss-$other');
      await _scope(t).read(liveProvider.notifier).send('block', {
        'member': other,
        'enabled': true,
      });
      await t.pumpAndSettle();
      expect(w.blocked(other, w.viewer), isTrue);
      await _open(t, 'discover67-reset');
      for (final reason in [
        'shared',
        'difference',
        'experience',
        'conversation',
        'impact',
      ]) {
        await _open(t, 'discover67-reason-$reason');
        expect(key('discover67-card-$other'), findsNothing);
      }
      await _finish(t);
    },
  );

  testWidgets(
    'Discovery opens a masked profile, exact discussion and another situation',
    (t) async {
      final w = await _mount(t);
      await _open(t, 'discover67-circle');
      expect(key('circle-discovery'), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      await _open(t, 'discover67-reason-conversation');
      final other = w.examples.firstWhere(
        (id) => key('discover67-card-$id').evaluate().isNotEmpty,
      );
      final board = _scope(t).read(liveProvider).board!;
      await _open(t, 'discover67-profile-$other');
      expect(key('live-profile'), findsOneWidget);
      expect(find.textContaining(board.members[other]!.name), findsNothing);
      await t.tap(find.byType(BackButtonIcon));
      await t.pumpAndSettle();
      final e = board.entries.values.singleWhere(
        (e) =>
            e.authorId == other &&
            key('discover67-thread-${e.id}').evaluate().isNotEmpty,
      );
      await _open(t, 'discover67-thread-${e.id}');
      expect(key('live-thread'), findsOneWidget);
      expect(key('live-thread-entry-${e.id}'), findsOneWidget);
      await _finish(t);
    },
  );

  testWidgets('Topics and waiting links return to filtered home timeline', (
    t,
  ) async {
    await _mount(t);
    await _open(t, 'communities94');
    await _open(t, 'discover67-topic-relations');
    expect(key('discover67-daily'), findsNothing);
    await _open(t, 'nav-discover67');
    await _open(t, 'questions91-door');
    await _open(t, 'discover67-waiting');
    expect(key('discover67-daily'), findsNothing);
    await _finish(t);
  });
}
