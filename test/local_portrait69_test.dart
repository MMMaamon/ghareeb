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

Future<void> _mount(WidgetTester t, LocalWorld world) async {
  SharedPreferences.setMockInitialValues(nameless91);
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(nameless: true, temporary: true, world: world),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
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
      'Portrait shows real repair, extra conversations and masked follow $variant',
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
        final repair = w.posts.values.singleWhere(
          (p) => p['intent'] == 'repaired',
        );
        expect(repair['author_id'], w.viewer);
        final id = repair['id'];
        final source = w.posts[repair['reply_to']]!;
        final root = w.posts[repair['parent_id']]!;
        await _tap(t, 'nav-portrait67');
        await _tap(t, 'person91-more');
        await _tap(t, 'portrait-scope-repair');
        for (final (slot, entry) in [
          ('earlier', root),
          ('before', source),
          ('own', repair),
        ]) {
          expect(
            find.descendant(
              of: key('portrait-$slot-$id'),
              matching: find.text(entry['body'] as String),
            ),
            findsOneWidget,
          );
        }
        if (size.width < 360) {
          await Scrollable.ensureVisible(
            t.element(key('portrait-earlier-$id')),
            alignment: .08,
          );
          await t.pumpAndSettle();
        }
        await saveReview(t, 'local-repair69-$variant');
        await _tap(t, 'portrait-branch69-$id');
        expect(key('branch-reader'), findsOneWidget);
        if (key('branch-step-$id').evaluate().isEmpty) {
          await t.scrollUntilVisible(
            key('branch-step-$id'),
            230,
            scrollable: find
                .descendant(
                  of: key('branch-reader'),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await t.pumpAndSettle();
        }
        expect(key('branch-step-$id'), findsOneWidget);
        for (var i = 0; i < 3; i++) {
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
        }
        final booking = w.posts.values.singleWhere(
          (p) => (p['body'] as String).contains('أعزمه إزاي'),
        );
        final profile = booking['author_id'] as String;
        final name = w.members[profile]!['name'] as String;
        await _tap(t, 'nav-discover67');
        await _tap(t, 'communities94');
        await _tap(t, 'opinion-home');
        await _tap(t, 'opinion-open-${booking['id']}');
        await _tap(t, 'opinion-profile-${booking['id']}');
        // When a new post or follow-up is chosen, its entire conversation
        // must not be labelled as a separate independent example.
        expect(key('portrait-caption69-stories'), findsOneWidget);
        final chosenRoots = {
          for (final p in w.picks.where((p) => p['author'] == profile))
            w.posts[p['post']]!['parent_id'] ?? p['post'],
        };
        final cards = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('portrait-own-'),
        );
        expect(cards, findsWidgets);
        for (final item in t.widgetList(cards)) {
          final post = (item.key as ValueKey<String>).value.substring(
            'portrait-own-'.length,
          );
          expect(w.posts[post]!['author_id'], profile);
          expect(
            chosenRoots.contains(w.posts[post]!['parent_id'] ?? post),
            isFalse,
          );
        }
        expect(key('portrait-scope-repair'), findsNothing);
        expect(find.textContaining(name), findsNothing);
        await Scrollable.ensureVisible(
          t.element(key('portrait-caption69-stories')),
          alignment: .11,
        );
        await t.pumpAndSettle();
        await saveReview(t, 'local-response69-$variant');
        await _tap(t, 'portrait-follow69-$profile');
        expect(key('circle-confirm'), findsOneWidget);
        expect(find.textContaining('هيقدر يشوف لقبك'), findsOneWidget);
        expect(find.textContaining(name), findsNothing);
        await saveReview(t, 'local-follow69-$variant');
        await _tap(t, 'circle-cancel');
        expect(w.followsMember(w.viewer, profile), isFalse);
        await _tap(t, 'portrait-follow69-$profile');
        await _tap(t, 'circle-confirm');
        expect(w.followsMember(w.viewer, profile), isTrue);
        expect(key('live-profile-name'), findsNothing);
        expect(find.textContaining(name), findsNothing);
        await _finish(t);
      },
    );
  }
  testWidgets(
    'A private reaction cannot become a public support or impact claim',
    (t) async {
      final w = LocalWorld.seeded();
      // Strip every explicit acknowledgement but keep the private signals.
      w.posts.removeWhere(
        (_, p) =>
            p['intent'].toString().startsWith('effect') ||
            const {
              'repaired',
              'tried',
              'changed',
              'didRethink',
              'didTry',
              'didAdjust',
              'support',
              'careAsk',
              'careUpdate',
            }.contains(p['intent']),
      );
      expect(
        w.impacts.any(
          (p) =>
              p['kind'] == 'support' &&
              w.posts[p['post']]?['author_id'] == w.viewer,
        ),
        isTrue,
      );
      await _mount(t, w);
      await _tap(t, 'nav-portrait67');
      await _tap(t, 'person91-more');
      expect(key('portrait-scope-support'), findsNothing);
      expect(key('portrait-scope-impact'), findsNothing);
      expect(key('portrait-scope-repair'), findsNothing);
      await _finish(t);
    },
  );
  testWidgets(
    'Support conversation follows the exact check-in, not a sibling',
    (t) async {
      final w = LocalWorld.seeded();
      final check = w.posts.values.singleWhere(
        (p) => p['author_id'] == w.viewer && p['intent'] == 'careAsk',
      );
      final answer = w.posts.values.singleWhere(
        (p) => p['reply_to'] == check['id'] && p['intent'] == 'careUpdate',
      );
      await _mount(t, w);
      await _tap(t, 'nav-portrait67');
      await _tap(t, 'person91-more');
      await _tap(t, 'portrait-scope-support');
      expect(
        find.descendant(
          of: key('portrait-after-${check['id']}'),
          matching: find.text(answer['body'] as String),
        ),
        findsOneWidget,
      );
      await _finish(t);
    },
  );
  testWidgets('A new author can start from the optional welcome', (t) async {
    final w = LocalWorld.seeded();
    w.viewer = w.addMember(4);
    await _mount(t, w);
    await _tap(t, 'nav-portrait67');
    await _tap(t, 'person91-more');
    await _tap(t, 'portrait-start69');
    expect(key('welcome69'), findsOneWidget);
    await _finish(t);
  });
  testWidgets(
    'An explicit host pin appears with attribution on the reply writer’s impact tab',
    (t) async {
      final w = LocalWorld.seeded();
      final reply = w.posts.values.singleWhere(
        (e) => (e['body'] as String).contains('مش محتاج أعتذر'),
      );
      final root = w.posts[reply['parent_id']]!;
      final actor = w.viewer;
      expect(reply['author_id'], actor);
      w.useExample(root['author_id'] as String);
      w.mutate({
        'op': 'post69',
        'root': root['id'],
        'reply': reply['id'],
        'enabled': true,
        'previous': null,
      });
      w.useExample(actor);
      await _mount(t, w);
      await _tap(t, 'nav-portrait67');
      await _tap(t, 'person91-more');
      await _tap(t, 'portrait-scope-impact');
      expect(key('pinned69-${reply['id']}'), findsOneWidget);
      expect(key('portrait-own-${reply['id']}'), findsOneWidget);
      await _finish(t);
    },
  );
}
