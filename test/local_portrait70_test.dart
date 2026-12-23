import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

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

Future<void> _mount(WidgetTester t, LocalWorld world) async {
  SharedPreferences.setMockInitialValues({});
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(temporary: true, world: world),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

Future<void> _profileOf(WidgetTester t, String question) async {
  if (key('opinion-home').evaluate().isEmpty) {
    await t.scrollUntilVisible(
      key('opinion-home'),
      140,
      scrollable: find
          .descendant(
            of: find.byType(RefreshIndicator),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first,
      maxScrolls: 18,
    );
    await t.pumpAndSettle();
  }
  await _tap(t, 'opinion-home');
  await _tap(t, 'opinion-open-$question');
  await _tap(t, 'opinion-profile-$question');
}

Future<void> _findLine(WidgetTester t, String id) async {
  final target = key('path70-line-$id');
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      180,
      scrollable: find
          .descendant(
            of: key('portrait-path70'),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first,
      maxScrolls: 20,
    );
    await t.pumpAndSettle();
  }
  expect(target, findsOneWidget);
}

void main() {
  setUpAll(loadReviewFonts);
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Read the same writer’s returns without mixing in siblings $variant',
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
        final w = LocalWorld.seeded();
        await _mount(t, w);
        final scope = ProviderScope.containerOf(
          t.element(key('live-home')),
          listen: false,
        );
        final board = scope.read(liveProvider).board!;
        final first = board.entries.values.singleWhere(
          (e) => e.body.contains('أعزمه إزاي'),
        );
        final writer = board.members[first.authorId]!;
        final last = board.entries.values.singleWhere(
          (e) => e.body.contains('وحشني تعليقك'),
        );
        final middle = board.entries[last.replyTo]!;
        final peer = board.members[middle.authorId]!;
        final sibling = board.entries.values.singleWhere(
          (e) => e.replyTo == first.id && e.id != middle.id,
        );
        expect(first.authorId, last.authorId);
        expect(middle.replyTo, first.id);
        expect(peer.id, isNot(writer.id));
        await _profileOf(t, first.id);
        expect(key('live-profile-name'), findsNothing);
        expect(find.textContaining(writer.name), findsNothing);
        await _tap(t, 'spotlight-tab-1');
        expect(key('spotlight-open-${last.id}'), findsOneWidget);
        await saveReview(t, 'local-cover70-$variant');
        // A reveal for this writer is scoped to this profile and should not
        // unmask the other speaker upon entering a conversation.
        await _tap(t, 'live-profile-reveal');
        expect(find.textContaining(writer.name), findsWidgets);
        await _tap(t, 'profile-path70');
        expect(key('portrait-path70'), findsOneWidget);
        expect(find.textContaining(writer.name), findsNothing);
        expect(find.textContaining(peer.name), findsNothing);
        expect(key('path70-line-${first.id}'), findsOneWidget);
        expect(key('path70-line-${sibling.id}'), findsNothing);
        await saveReview(t, 'local-exchange70-$variant');
        await _tap(t, 'path70-mask');
        expect(find.textContaining(writer.name), findsWidgets);
        expect(find.textContaining(peer.name), findsWidgets);
        await _tap(t, 'path70-next');
        expect(key('path70-line-${first.id}'), findsNothing);
        expect(find.textContaining(writer.name), findsNothing);
        expect(find.textContaining(peer.name), findsNothing);
        await saveReview(t, 'local-next70-$variant');
        await _tap(t, 'path70-previous');
        expect(key('path70-line-${first.id}'), findsOneWidget);
        await _findLine(t, middle.id);
        expect(key('path70-line-${sibling.id}'), findsNothing);
        await _tap(t, 'path70-author-${middle.id}');
        expect(key('live-profile'), findsOneWidget);
        expect(key('live-profile-name'), findsNothing);
        expect(key('portrait-follow69-${peer.id}'), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await _findLine(t, last.id);
        expect(key('path70-line-${sibling.id}'), findsNothing);
        expect(
          find.descendant(
            of: key('path70-line-${last.id}'),
            matching: find.text(last.body),
          ),
          findsOneWidget,
        );
        await _tap(t, 'path70-open-${last.id}');
        expect(key('live-thread-entry-${last.id}'), findsOneWidget);
        await _tap(t, 'live-thread-back');
        expect(key('portrait-path70'), findsOneWidget);
        await scope.read(liveProvider.notifier).send('block', {
          'member': peer.id,
          'enabled': true,
        });
        await t.pumpAndSettle();
        expect(key('path70-unavailable'), findsOneWidget);
        expect(find.text(last.body), findsNothing);
        expect(find.text(middle.body), findsNothing);
        await scope.read(liveProvider.notifier).send('block', {
          'member': peer.id,
          'enabled': false,
        });
        await t.pumpAndSettle();
        expect(key('path70-unavailable'), findsOneWidget);
        await _finish(t);
      },
    );
  }
  testWidgets('Parallel replies by the same writer are not an exchange', (
    t,
  ) async {
    final w = LocalWorld.seeded();
    final first = w.posts.values.singleWhere(
      (e) => (e['body'] as String).contains('أعزمه إزاي'),
    );
    final last = w.posts.values.singleWhere(
      (e) => (e['body'] as String).contains('وحشني تعليقك'),
    );
    final middle = w.posts[last['reply_to']]!;
    final root = w.posts[first['parent_id']]!;
    w.posts.removeWhere(
      (id, _) =>
          !{root['id'], first['id'], middle['id'], last['id']}.contains(id),
    );
    // Keep the author, topic, timestamps and text. Remove only the directed link.
    last['reply_to'] = null;
    w.useExample(first['author_id'] as String);
    await _mount(t, w);
    await _tap(t, 'nav-portrait67');
    expect(key('profile-path70'), findsNothing);
    expect(key('portrait-caption69-stories'), findsNothing);
    await _finish(t);
  });
  testWidgets('A third speaker cannot stand in for the other writer', (
    t,
  ) async {
    final w = LocalWorld.seeded();
    final first = w.posts.values.singleWhere(
      (e) => (e['body'] as String).contains('أعزمه إزاي'),
    );
    final last = w.posts.values.singleWhere(
      (e) => (e['body'] as String).contains('وحشني تعليقك'),
    );
    final middle = w.posts[last['reply_to']]!;
    final root = w.posts[first['parent_id']]!;
    w.posts.removeWhere(
      (id, _) =>
          !{root['id'], first['id'], middle['id'], last['id']}.contains(id),
    );
    // The reply is still shown in the discussion, but it now addresses the
    // host; the original speaker isn't a participant in that exchange.
    middle['reply_to'] = null;
    middle['author_id'] = w.viewer;
    w.useExample(first['author_id'] as String);
    await _mount(t, w);
    await _tap(t, 'nav-portrait67');
    expect(key('profile-path70'), findsNothing);
    await _finish(t);
  });
}
