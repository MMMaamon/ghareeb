import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  for (final (size, scale) in const [
    (Size(320, 640), 1.35),
    (Size(1280, 900), 1.0),
  ]) {
    void resize(WidgetTester t) {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    }

    testWidgets(
      'Public profile examples use the exact speech and discussion at ${size.width}',
      (t) async {
        resize(t);
        final w = LocalWorld.seeded();
        await _mount(t, w);
        final scope = ProviderScope.containerOf(
          t.element(key('live-home')),
          listen: false,
        );
        final b = scope.read(liveProvider).board!;
        await _tap(t, 'nav-portrait67');
        await _tap(t, 'person91-more');
        expect(key('portrait-common75'), findsNothing);
        await _tap(t, 'portrait-proof75');
        await _tap(t, 'proof75-filter-clarify');
        final shown = b.entries.values.firstWhere(
          (entry) => key('proof75-example-${entry.id}').evaluate().isNotEmpty,
        );
        expect(shown.authorId, w.viewer);
        expect(w.posts[shown.id]?['intent'], 'echoCheck');
        expect(find.text(shown.body), findsOneWidget);
        final original = b.entries[shown.replyTo ?? shown.parent]!;
        expect(find.text(original.body), findsWidgets);
        for (final other in b.members.values) {
          expect(find.textContaining(other.name), findsNothing);
        }
        await _tap(t, 'proof75-open-${shown.id}');
        expect(find.text(shown.body), findsWidgets);
        await _finish(t);
      },
    );

    testWidgets(
      'Different free-form choices never imply agreement and a block revokes the shared screen at ${size.width}',
      (t) async {
        resize(t);
        final w = LocalWorld.seeded();
        w.mutate({
          'op': 'place69',
          'task': 'answer',
          'scenario': 'friend',
          'vote': 3,
          'action': 'هطلب له عربية وأتصل بيه بالليل.',
          'why': 'عشان ألحق معاده وأفضل واخد وقتي.',
        });
        await _mount(t, w);
        final scope = ProviderScope.containerOf(
          t.element(key('live-home')),
          listen: false,
        );
        final other = w.examples[3];
        final alias = scope.read(liveProvider).board!.members[other]!.name;
        await _tap(t, 'nav-discover67');
        await _tap(t, 'discover69-people');
        await _tap(t, 'people71-friend-${w.examples[2]}');
        await _tap(t, 'pair71-open');
        await _tap(t, 'place-person69-$other');
        await _tap(t, 'portrait-common75');
        expect(key('common75-free-filter'), findsOneWidget);
        expect(key('common75-same-filter'), findsNothing);
        expect(find.textContaining(alias), findsNothing);
        await _tap(t, 'common75-compare-friend');
        expect(key('pair71-peer-first'), findsOneWidget);
        Navigator.of(t.element(key('perspectives71'))).pop();
        await t.pumpAndSettle();
        w.mutate({'op': 'block', 'member': other, 'enabled': true});
        await scope.read(liveProvider.notifier).refresh();
        await t.pumpAndSettle();
        expect(key('proof75-gone'), findsOneWidget);
        expect(key('common75-compare-friend'), findsNothing);
        await _finish(t);
      },
    );
  }
  testWidgets(
    'Following up opens the author editor without publishing anything',
    (t) async {
      final w = LocalWorld.seeded();
      await _mount(t, w);
      final n = w.posts.length;
      await _tap(t, 'nav-portrait67');
      await _tap(t, 'person91-more');
      await _tap(t, 'portrait-return75');
      expect(key('live-outcome-repaired'), findsOneWidget);
      expect(w.posts.length, n);
      await _finish(t);
    },
  );
}
