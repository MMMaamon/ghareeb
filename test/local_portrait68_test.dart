import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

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
      'A portrait combines handpicked moments with distinct public replies $variant',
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
        SharedPreferences.setMockInitialValues(nameless91);
        final world = LocalWorld.seeded();
        await t.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('review-screen'),
            child: LocalPlayground(
              nameless: true,
              temporary: true,
              world: world,
            ),
          ),
        );
        await t.pumpAndSettle();
        final booking = world.posts.values.singleWhere(
          (e) => (e['body'] as String).contains('أعزمه إزاي'),
        );
        final id = booking['id'];
        final owner = world.members[booking['author_id']]!;
        if (captureReview) {
          final context = t.element(key('nav-portrait67'));
          await t.runAsync(() async {
            final face = world.members[world.viewer]!['avatar'];
            await precacheImage(
              AssetImage('branding/characters/face-$face.webp'),
              context,
            );
          });
          await t.pumpAndSettle();
        }
        await _tap(t, 'nav-portrait67');
        await _tap(t, 'person91-more');
        final selfStory = 'profile-story-${world.viewer}';
        expect(key(selfStory), findsOneWidget);
        expect(find.textContaining('من اختياراتي'), findsNothing);
        await saveReview(t, 'local-own68-$variant');
        await _tap(t, selfStory);
        expect(key('story-add'), findsOneWidget);
        await _tap(t, 'story-manage-back');
        for (var i = 0; i < 2; i++) {
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
        }
        // With large text the first conversation is outside the lazy
        // viewport. Scroll the feed until its shortcuts have been built.
        await _tap(t, 'nav-discover67');
        await _tap(t, 'communities94');
        await _tap(t, 'opinion-home');
        await _tap(t, 'opinion-open-$id');
        await _tap(t, 'opinion-profile-$id');
        expect(key('live-profile'), findsOneWidget);
        expect(key('live-profile-name'), findsNothing);
        expect(key('portrait-friendship'), findsNothing);
        expect(find.textContaining(owner['name'] as String), findsNothing);
        final person = owner['id'];
        final picks = world.picks.where((p) => p['author'] == person).toList();
        final first = picks.first;
        final opening = 'spotlight-open-${first['post']}';
        expect(key(opening), findsOneWidget);
        expect(find.text(first['note'] as String), findsOneWidget);
        final seen = {first['post'] as String};
        for (var i = 1; i <= 2; i++) {
          await _tap(t, 'spotlight-tab-$i');
          expect(key(opening), findsNothing);
          const prefix = 'spotlight-open-';
          final open = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value.startsWith(prefix),
          );
          final shown = (t.widget(open).key! as ValueKey<String>).value;
          final entry = world.posts[shown.substring(prefix.length)]!;
          expect(entry['author_id'], person);
          expect(seen.add(entry['parent_id'] as String), isTrue);
          final target = world.posts[entry['reply_to'] ?? entry['parent_id']]!;
          expect(target['author_id'], isNot(person));
          for (final e in [target, entry]) {
            expect(
              find.descendant(
                of: key(shown),
                matching: find.text(
                  (e['body'] as String).replaceAll(RegExp(r'\s+'), ' '),
                ),
              ),
              findsOneWidget,
            );
          }
          expect(find.textContaining(owner['name'] as String), findsNothing);
          if (i == 1) {
            await saveReview(t, 'local-spotlight68-$variant');
            await _tap(t, shown);
            expect(key('live-thread-entry-${entry['id']}'), findsOneWidget);
            await _tap(t, 'live-thread-back');
            expect(key(shown), findsOneWidget);
          }
        }
        await t.drag(key('spotlight-tab-1'), const Offset(-120, 0));
        await t.pumpAndSettle();
        await t.drag(key('spotlight-tab-1'), const Offset(-120, 0));
        await t.pumpAndSettle();
        expect(key(opening), findsOneWidget);
        await _tap(t, 'profile-story-$person');
        expect(key('story-reader'), findsOneWidget);
        expect(key('story-profile'), findsNothing);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
        expect(t.takeException(), isNull);
      },
    );
  }
}
