import 'package:flutter/material.dart';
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
      'Portrait shows the writer’s changed words in context $variant',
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
        SharedPreferences.setMockInitialValues({});
        final world = LocalWorld.seeded();
        await t.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('review-screen'),
            child: LocalPlayground(temporary: true, world: world),
          ),
        );
        await t.pumpAndSettle();
        final booking = world.posts.values.singleWhere(
          (e) => (e['body'] as String).contains('أعزمه إزاي'),
        );
        final id = booking['id'];
        final owner = world.members[booking['author_id']]!;
        final next = world.posts.values.singleWhere(
          (e) => (e['body'] as String).contains('وحشني تعليقك'),
        );
        final direct = world.posts[next['reply_to']]!;
        expect(owner['id'], next['author_id']);
        expect(direct['reply_to'], id);
        // With large text the first conversation is outside the lazy
        // viewport. Scroll the feed until its shortcuts have been built.
        if (key('opinion-home').evaluate().isEmpty) {
          await t.drag(find.byType(Scaffold).last, const Offset(0, -220));
          await t.pumpAndSettle();
        }
        await _tap(t, 'opinion-home');
        await _tap(t, 'opinion-open-$id');
        await _tap(t, 'opinion-profile-$id');
        expect(key('live-profile'), findsOneWidget);
        expect(key('live-profile-name'), findsNothing);
        expect(key('portrait-friendship'), findsNothing);
        expect(find.textContaining(owner['name'] as String), findsNothing);
        await saveReview(t, 'local-portrait67-$variant');
        await _tap(t, 'portrait-scope-changes');
        final changedId = next['id'];
        expect(key('portrait-own-$changedId'), findsOneWidget);
        expect(
          find.descendant(
            of: key('portrait-before-$changedId'),
            matching: find.text(direct['body'] as String),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: key('portrait-own-$changedId'),
            matching: find.text(next['body'] as String),
          ),
          findsOneWidget,
        );
        expect(key('portrait-own-${direct['id']}'), findsNothing);
        if (size.width < 360) {
          await Scrollable.ensureVisible(
            t.element(key('portrait-before-$changedId')),
            alignment: .15,
          );
          await t.pumpAndSettle();
        }
        await saveReview(t, 'local-rethink67-$variant');
        await _tap(t, 'portrait-own-$changedId');
        expect(key('live-thread-entry-$changedId'), findsOneWidget);
        await _tap(t, 'live-thread-back');
        await _tap(t, 'live-profile-reveal');
        expect(key('live-profile-name'), findsOneWidget);
        expect(key('portrait-friendship'), findsOneWidget);
        await _tap(t, 'live-profile-reveal');
        expect(key('portrait-friendship'), findsNothing);
        await _tap(t, 'portrait-all');
        expect(key('live-profile-reveal'), findsOneWidget);
        expect(key('portrait-scope-changes'), findsNothing);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
        expect(t.takeException(), isNull);
      },
    );
  }
}
