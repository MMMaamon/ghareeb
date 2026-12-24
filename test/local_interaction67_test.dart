import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/post_intent.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/identity/expression.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

LiveState _read(WidgetTester t) => ProviderScope.containerOf(
  t.element(key('live-home')),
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

Future<void> _press(WidgetTester t, String id) async {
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
  await t.tap(target);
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
    testWidgets('Local writing starters and response tray $variant', (t) async {
      final w = await _mount(t, size, scale, dark);
      final count = w.posts.length;
      final id = _read(t).board!.threads.first.id;
      await _press(t, 'live-impact-$id');
      await _press(t, 'react-more81-$id');
      for (final cue in [
        'empathize',
        'respect',
        'insight',
        'same',
        'disagree',
        'learn',
        'apologize',
      ]) {
        expect(key('reply-cue-$cue-$id'), findsOneWidget);
      }
      expect(key('care-react-$id'), findsOneWidget);
      await saveReview(t, 'local-response-tray-$variant');
      await _press(t, 'live-effect-close');
      // On small screens the previous tap scrolled the first card past
      // the composer. Rebuild the beginning of the lazy feed first.
      final feed = find.descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      t.state<ScrollableState>(feed.first).position.jumpTo(0);
      await t.pumpAndSettle();
      // The same list opens from the plus button. Phones have only that one.
      final phone = size.width < 600;
      expect(key('ideas67'), phone ? findsNothing : findsOneWidget);
      await _press(t, phone ? 'nav-publish67' : 'ideas67');
      await saveReview(t, 'local-post-starts-$variant');
      await _press(t, 'post-start-vent');
      expect(key('writing-cue'), findsOneWidget);
      expect(w.posts, hasLength(count));
      await _finish(t);
    });
  }
  testWidgets(
    'A public apology writes the person’s own words with no private reaction',
    (t) async {
      final w = await _mount(t, const Size(390, 844), 1, false);
      final root = _read(t).board!.threads.first;
      final count = w.posts.length;
      await _press(t, 'live-impact-${root.id}');
      await _press(t, 'react-more81-${root.id}');
      await _press(t, 'reply-cue-apologize-${root.id}');
      expect(key('writing-cue'), findsOneWidget);
      final body = key('live-body');
      expect(t.widget<TextField>(body).controller!.text, isEmpty);
      const words = 'كنت بقاطعك. المرة الجاية هسيبك تخلص الأول.';
      await t.enterText(body, words);
      await t.pumpAndSettle();
      await _press(t, 'live-review');
      expect(w.posts, hasLength(count));
      expect(t.widget<Text>(key('live-preview-text')).data, words);
      await _press(t, 'live-publish');
      final board = _read(t).board!;
      final reply = board.replies[root.id]!.singleWhere((e) => e.body == words);
      expect(reply.authorId, w.viewer);
      expect(reply.replyStyle, isNull);
      expect(board.myImpacts['post:${root.id}'], isNull);
      expect(w.posts, hasLength(count + 1));
      await _finish(t);
    },
  );
  testWidgets(
    'A draft survives changing prompts and warns about identity before preview',
    (t) async {
      final w = await _mount(t, const Size(390, 844), 1, false);
      final count = w.posts.length;
      await _press(t, 'live-create');
      final body = key('live-body');
      const identifying = 'عنواني شارع المدرسة';
      await t.enterText(body, identifying);
      await t.pumpAndSettle();
      expect(key('draft-warning'), findsOneWidget);
      await _press(t, 'post-ideas');
      await _press(t, 'post-start-vent');
      expect(t.widget<TextField>(body).controller!.text, identifying);
      const words = 'محتاج أحكي اللي حصل معايا من غير نصيحة.';
      await t.enterText(body, words);
      await t.pumpAndSettle();
      expect(key('draft-warning'), findsNothing);
      await _press(t, 'live-review');
      await _press(t, 'live-publish');
      final root = _read(t).board!.threads.singleWhere((e) => e.body == words);
      expect(root.intent, PostIntent.listen);
      expect(w.posts, hasLength(count + 1));
      await _finish(t);
    },
  );
}
