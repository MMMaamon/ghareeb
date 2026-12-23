import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/reply_style.dart';
import 'package:ghareeb/identity/avatar.dart';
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
    testWidgets(
      'Inline reply to the exact comment, preview and post $variant',
      (t) async {
        final w = await _mount(t, size, scale, dark);
        final count = w.posts.length;
        final b = _read(t).board!;
        final root = b.threads.first;
        final comment = b.replies[root.id]!.single;
        await _press(t, 'inline-open-${comment.id}');
        expect(key('inline-editor-${root.id}'), findsOneWidget);
        expect(
          find.descendant(
            of: key('inline-editor-${root.id}'),
            matching: find.text(comment.body),
          ),
          findsOneWidget,
        );
        await _press(t, 'inline-style-ask');
        const words = 'إيه اللي خلّاك تغيّر رأيك في الإلحاح عليه؟';
        await t.enterText(key('inline-words'), words);
        await t.pumpAndSettle();
        await saveReview(t, 'local-inline68-$variant');
        await _press(t, 'inline-check');
        expect(w.posts, hasLength(count));
        expect(t.widget<Text>(key('inline-preview')).data, words);
        await saveReview(t, 'local-reply-preview68-$variant');
        await _press(t, 'inline-edit');
        expect(
          t.widget<TextField>(key('inline-words')).controller!.text,
          words,
        );
        await _press(t, 'inline-check');
        await _press(t, 'inline-publish');
        expect(w.posts, hasLength(count + 1));
        final reply = _read(
          t,
        ).board!.replies[root.id]!.singleWhere((r) => r.body == words);
        expect(reply.replyTo, comment.id);
        expect(reply.replyStyle, ReplyStyle.ask);
        expect(reply.authorId, w.viewer);
        expect(key('inline-sent-${root.id}'), findsOneWidget);
        await _finish(t);
      },
    );
  }
  testWidgets(
    'Inline post reply screens contacts and preserves target when edited',
    (t) async {
      final w = await _mount(t, const Size(390, 844), 1, false);
      final root = _read(t).board!.threads.first;
      final count = w.posts.length;
      await _press(t, 'inline-open-${root.id}');
      await t.enterText(key('inline-words'), 'رقمي ٠١٢٣٤٥٦٧٨٩');
      await t.pumpAndSettle();
      await _press(t, 'inline-check');
      expect(key('inline-warning'), findsOneWidget);
      expect(key('inline-publish'), findsNothing);
      expect(w.posts, hasLength(count));
      const words = 'اللي عجبني إنك سبت له حرية الاختيار.';
      await t.enterText(key('inline-words'), words);
      await t.pumpAndSettle();
      await _press(t, 'inline-check');
      await _press(t, 'inline-publish');
      final reply = _read(
        t,
      ).board!.replies[root.id]!.singleWhere((r) => r.body == words);
      expect(reply.replyTo, isNull);
      expect(reply.replyStyle, isNull);
      expect(reply.authorId, w.viewer);
      expect(w.posts, hasLength(count + 1));
      await _finish(t);
    },
  );
  testWidgets(
    'A withdrawn sample never redirects an inline draft to its post',
    (t) async {
      final w = await _mount(t, const Size(390, 844), 1, false);
      final b = _read(t).board!;
      final root = b.threads.first;
      final comment = b.replies[root.id]!.single;
      await _press(t, 'inline-open-${comment.id}');
      const words = 'هو أنت كنت بتفكّر في إيه ساعتها؟';
      await t.enterText(key('inline-words'), words);
      await t.pumpAndSettle();
      await _press(t, 'inline-check');
      expect(key('inline-publish'), findsOneWidget);
      final owner = w.viewer;
      w.useExample(comment.authorId);
      w.mutate({'op': 'withdraw', 'viewer': w.viewer, 'post': comment.id});
      w.useExample(owner);
      await ProviderScope.containerOf(
        t.element(key('live-home')),
        listen: false,
      ).read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('inline-publish'), findsNothing);
      expect(find.text(words), findsNothing);
      expect(w.posts.values.where((p) => p['body'] == words), isEmpty);
      await _finish(t);
    },
  );
}
