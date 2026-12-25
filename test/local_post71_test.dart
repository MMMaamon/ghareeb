import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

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
  SharedPreferences.setMockInitialValues(nameless91);
  final world = LocalWorld.seeded();
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(nameless: true, temporary: true, world: world),
    ),
  );
  await t.pumpAndSettle();
  return world;
}

Future<void> _press(WidgetTester t, String id) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final scroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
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

Future<void> _ask(WidgetTester t, String id) async {
  await _press(t, 'live-menu-$id');
  await _press(t, 'ways81-$id');
  await _press(t, 'live-menu-ask-$id');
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
      'Ask the author of a reply, switch personas and return to that exact question $variant',
      (t) async {
        final world = await _mount(t, size, scale, dark);
        final b = _read(t).board!;
        final root = b.threads.first;
        final source = b.replies[root.id]!.single;
        final prior = world.posts.length;
        String input(String id, String part) => 'follow71-$id-inline-$part';
        await _press(t, 'live-open-${root.id}');
        await _ask(t, source.id);
        await _press(t, input(source.id, 'lens-choice'));
        final field = key(input(source.id, 'words'));
        expect(t.widget<TextField>(field).controller!.text, isEmpty);
        await _press(t, input(source.id, 'check'));
        expect(key(input(source.id, 'warning')), findsOneWidget);
        const ask =
            'لو كنت مكانه، كنت هتسأل تاني ولا تسيب له حرية يطلب المساعدة؟ وليه؟';
        await t.enterText(field, ask);
        await t.pumpAndSettle();
        await _press(t, input(source.id, 'lens-reason'));
        expect(t.widget<TextField>(field).controller!.text, ask);
        expect(world.posts.length, prior);
        await _press(t, input(source.id, 'check'));
        expect(key(input(source.id, 'preview')), findsOneWidget);
        expect(key('where71-${source.id}'), findsOneWidget);
        expect(
          find.textContaining(b.members[source.authorId]!.name),
          findsNothing,
        );
        await saveReview(t, 'local-ask71-$variant');
        await _press(t, input(source.id, 'publish'));
        final q = world.posts.values.singleWhere((v) => v['body'] == ask);
        expect(q['intent'], 'ask');
        expect(q['reply_to'], source.id);
        expect(q['parent_id'], root.id);
        expect(world.posts.length, prior + 1);
        final qid = q['id'] as String;
        await _press(t, 'live-thread-back');
        await _press(t, 'local-picker');
        await _press(t, 'local-person-${source.authorId}');
        expect(world.viewer, source.authorId);
        await _press(t, 'live-open-${root.id}');
        await _press(t, 'ask71-$qid');
        expect(key('where71-${source.id}'), findsOneWidget);
        expect(key('where71-$qid'), findsOneWidget);
        await _press(t, input(qid, 'lens-choice'));
        const answer =
            'كنت هقوله إني موجود لو احتاجني. مرّة أصرّيت أساعد حد فحسّ إني مش شايفه قادر يتصرّف.';
        await t.enterText(key(input(qid, 'words')), answer);
        await t.pumpAndSettle();
        await _press(t, input(qid, 'check'));
        await saveReview(t, 'local-answer71-$variant');
        await _press(t, input(qid, 'publish'));
        final a = world.posts.values.singleWhere((v) => v['body'] == answer);
        expect(a['author_id'], source.authorId);
        expect(a['reply_to'], qid);
        expect(a['parent_id'], root.id);
        expect(a['intent'], isNull);
        await _press(t, 'ask71-$qid');
        expect(key('live-thread-entry-${a['id']}'), findsOneWidget);
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        await saveReview(t, 'local-talk71-$variant');
        await _finish(t);
      },
    );
  }

  testWidgets('Post follow-up observes source edits before submission', (
    t,
  ) async {
    final world = await _mount(t, const Size(390, 844), 1, false);
    final root = _read(t).board!.threads.first;
    String item(String part) => 'follow71-${root.id}-inline-$part';
    await _ask(t, root.id);
    await _press(t, item('lens-next'));
    await t.enterText(key(item('words')), root.body);
    await t.pumpAndSettle();
    await _press(t, item('check'));
    expect(key(item('warning')), findsOneWidget);
    const question = 'لما نزلتوا من الأتوبيس، حكيتوا في إيه؟';
    await t.enterText(key(item('words')), question);
    await t.pumpAndSettle();
    await _press(t, item('check'));
    expect(key(item('publish')), findsOneWidget);
    final scope = ProviderScope.containerOf(
      t.element(key('live-home')),
      listen: false,
    );
    world.posts[root.id]!['body'] = 'افتكرت موقف تاني حصل لي النهارده.';
    await scope.read(liveProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(key(item('publish')), findsNothing);
    expect(world.posts.values.any((row) => row['body'] == question), isFalse);
    await _finish(t);
  });
}
