import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/identity/expression.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

LiveState _read(WidgetTester t) => ProviderScope.containerOf(
  t.element(find.byKey(const ValueKey('live-home'), skipOffstage: false)),
  listen: false,
).read(liveProvider);

Future<LocalWorld> _mount(
  WidgetTester t,
  Size size,
  double scale,
  bool dark,
) async {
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
    final c = t.element(find.byType(SizedBox));
    await t.runAsync(() async {
      for (final expression in Expression.values) {
        if (c.mounted) await precacheImage(AssetImage(expression.asset), c);
      }
      for (var i = 0; i < 8 && c.mounted; i++) {
        await precacheImage(AssetImage(PersonaAvatar.characterAsset(i)), c);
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
  return world;
}

Future<void> _press(WidgetTester t, String id, {bool hold = false}) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final scroll = find.descendant(
      of: find.byType(RefreshIndicator),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await t.scrollUntilVisible(
      target,
      140,
      scrollable: scroll.first,
      maxScrolls: 15,
    );
    await t.pumpAndSettle();
  }
  expect(target, findsOneWidget, reason: id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .45);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  if (hold) {
    await t.longPress(target);
  } else {
    await t.tap(target);
  }
  await t.pumpAndSettle();
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';

    testWidgets(
      'Quick post reactions are private, replaceable and reversible $variant',
      (t) async {
        final world = await _mount(t, size, scale, dark);
        final post = _read(t).board!.threads.first;
        final before = world.posts.length;
        final trigger = 'live-impact-${post.id}';
        await _press(t, trigger, hold: true);
        expect(key('quick-impact-${post.id}'), findsOneWidget);
        expect(t.widget<Text>(key('quick-impact-source')).data, post.body);
        expect(key('reply-cue-apologize-${post.id}'), findsNothing);
        for (final kind in ImpactKind.values) {
          expect(key('live-effect-${kind.name}'), findsOneWidget);
        }
        await _press(t, 'live-effect-understood');
        expect(
          _read(t).board!.myImpacts['post:${post.id}'],
          ImpactKind.understood,
        );
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        await _press(t, trigger, hold: true);
        expect(key('live-effect-clear'), findsOneWidget);
        await saveReview(t, 'local-quick-reaction68-$variant');
        await _press(t, 'live-effect-support');
        expect(
          _read(t).board!.myImpacts['post:${post.id}'],
          ImpactKind.support,
        );
        expect(
          world.impacts.where(
            (i) => i['post'] == post.id && i['actor'] == world.viewer,
          ),
          hasLength(1),
        );
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        await _press(t, trigger, hold: true);
        await _press(t, 'live-effect-clear');
        expect(
          _read(t).board!.myImpacts.containsKey('post:${post.id}'),
          isFalse,
        );
        expect(world.posts, hasLength(before));
        await _finish(t);
      },
    );
  }
  testWidgets(
    'Long press on an inline reply keeps its own target, tap opens full writer',
    (t) async {
      final world = await _mount(t, const Size(1280, 1200), 1, false);
      final board = _read(t).board!;
      final root = board.threads.first;
      final reply = board.replies[root.id]!.firstWhere(
        (r) => r.authorId != world.viewer,
      );
      await _press(t, 'live-open-${root.id}');
      final trigger = 'live-impact-${reply.id}';
      await _press(t, trigger, hold: true);
      expect(find.text('تفاعل خاص على الردّ'), findsOneWidget);
      expect(t.widget<Text>(key('quick-impact-source')).data, reply.body);
      await _press(t, 'live-effect-perspective');
      final after = _read(t).board!;
      expect(after.myImpacts['reply:${reply.id}'], ImpactKind.perspective);
      expect(
        after.myImpacts['post:${root.id}'],
        board.myImpacts['post:${root.id}'],
      );
      await _press(t, trigger);
      await _press(t, 'react-more81-${reply.id}');
      expect(key('reply-cue-empathize-${reply.id}'), findsOneWidget);
      expect(key('quick-impact-source'), findsNothing);
      await _press(t, 'live-effect-close');
      await _finish(t);
    },
  );
  testWidgets(
    'A newer signal invalidates the private picker before another tap',
    (t) async {
      final world = await _mount(t, const Size(390, 844), 1, false);
      final post = _read(t).board!.threads.first;
      await _press(t, 'live-impact-${post.id}', hold: true);
      final scope = ProviderScope.containerOf(
        t.element(key('live-home')),
        listen: false,
      );
      world.socialAction({'op': 'impact', 'post': post.id, 'kind': 'relief'});
      await scope.read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('quick-impact-source'), findsNothing);
      expect(key('live-effect-support'), findsNothing);
      await _press(t, 'live-effect-close');
      expect(_read(t).board!.myImpacts['post:${post.id}'], ImpactKind.relief);
      await _finish(t);
    },
  );

  testWidgets(
    'Shift Enter opens a private preview. A changed target cannot receive the signal',
    (t) async {
      final world = await _mount(t, const Size(1280, 900), 1, false);
      final post = _read(t).board!.threads.first;
      final trigger = key('live-impact-${post.id}');
      final content = find.descendant(of: trigger, matching: find.byType(Icon));
      final button = Focus.of(t.element(content.first));
      button.requestFocus();
      await t.pumpAndSettle();
      expect(button.hasPrimaryFocus, isTrue);
      await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.pumpAndSettle();
      expect(key('quick-impact-source'), findsOneWidget);
      final scope = ProviderScope.containerOf(
        t.element(key('live-home')),
        listen: false,
      );
      world.posts[post.id]!['body'] = 'الموقف اتغيّر. محتاج أسمع رأي جديد.';
      await scope.read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('quick-impact-source'), findsNothing);
      expect(key('live-effect-understood'), findsNothing);
      await _press(t, 'live-effect-close');
      expect(_read(t).board!.myImpacts['post:${post.id}'], isNull);
      await _finish(t);
    },
  );
}
