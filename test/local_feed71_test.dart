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

/// Conversations are one of the sections behind the options button.
Future<void> _talks(WidgetTester t) async {
  await _open(t, 'live-feed-options');
  await _open(t, 'live-select-dialogues');
  expect(key('feed-talks71').hitTestable(), findsOneWidget);
}

Future<(LocalWorld, LocalWorld)> _mount(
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
  final (w, peer) = LocalWorld.pair69();
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(nameless: true, temporary: true, world: w),
    ),
  );
  await t.pumpAndSettle();

  return (w, peer);
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('live-home')), listen: false);

Future<void> _scrollTo(WidgetTester t, String id) async {
  final feed = find
      .ancestor(of: key('live-all'), matching: find.byType(ListView))
      .first;
  final element = t.element(feed);
  for (var i = 0; i < 26 && key(id).evaluate().isEmpty; i++) {
    await t.drag(
      find.byElementPredicate((candidate) => candidate == element),
      const Offset(0, -340),
    );
    await t.pumpAndSettle();
  }
  expect(key(id), findsOneWidget);
  await Scrollable.ensureVisible(t.element(key(id)), alignment: .47);
  await t.pumpAndSettle();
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
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Profile opens on the chosen turn and only its direct follow-up $variant',
      (t) async {
        final (w, _) = await _mount(t, size: size, scale: scale, dark: dark);
        final scope = _scope(t);
        final board = scope.read(liveProvider).board!;
        final root = board.threads.singleWhere(
          (e) => e.body.contains('ماتش الخميس'),
        );
        final replies = board.replies[root.id]!;
        final first = replies.first, last = replies.last;
        final middle = replies.singleWhere((e) => e.id == last.replyTo);
        final peer = board.members[middle.authorId]!;
        final owner = board.members[first.authorId]!;
        await _talks(t);
        await _open(t, 'talks71-person-${first.id}');
        expect(key('spotlight-open-${first.id}'), findsOneWidget);
        expect(key('after78-line-${middle.id}'), findsNothing);
        expect(key('live-profile-name'), findsNothing);
        final opener = key('spotlight-open-${first.id}');
        for (final e in [root, first]) {
          expect(
            find.descendant(of: opener, matching: find.text(e.body)),
            findsOneWidget,
          );
        }
        await _open(t, 'after78-toggle-${first.id}');
        for (final e in [middle, last]) {
          final bubble = key('after78-line-${e.id}');
          expect(bubble, findsOneWidget);
          expect(
            find.descendant(of: bubble, matching: find.text(e.body)),
            findsOneWidget,
          );
        }
        expect(key('after78-line-${replies[1].id}'), findsNothing);
        for (final member in [owner, peer]) {
          expect(find.textContaining(member.name), findsNothing);
        }
        await saveReview(t, 'profile78-$variant');
        if (size.width == 390 && !dark) {
          await _open(t, 'after78-line-${middle.id}');
          expect(key('live-thread-entry-${middle.id}'), findsOneWidget);
          expect(find.textContaining(peer.name), findsNothing);
          await _open(t, 'live-thread-back');
          expect(key('after78-line-${last.id}'), findsOneWidget);
          await _open(t, 'live-profile-reveal');
          expect(find.text(owner.name), findsOneWidget);
          expect(find.textContaining(peer.name), findsNothing);
          await _open(t, 'live-profile-reveal');
          await _open(t, 'after78-toggle-${first.id}');
          expect(key('after78-line-${last.id}'), findsNothing);
          await _open(t, 'spotlight-tab-1');
          expect(opener, findsNothing);
          await _open(t, 'spotlight-tab-0');
          expect(opener, findsOneWidget);
          expect(key('after78-line-${last.id}'), findsNothing);
          await _open(t, 'after78-toggle-${first.id}');
          w.posts.remove(last.id);
          await scope.read(liveProvider.notifier).refresh();
          await t.pumpAndSettle();
          expect(key('after78-line-${last.id}'), findsNothing);
          w.posts.remove(first.id);
          await scope.read(liveProvider.notifier).refresh();
          await t.pumpAndSettle();
          expect(opener, findsNothing);
          expect(find.text('المشاركات دي مبقتش متاحة.'), findsOneWidget);
        }
        await _finish(t);
      },
    );
    testWidgets('Nested conversation and exact participants $variant', (
      t,
    ) async {
      final (w, _) = await _mount(t, size: size, scale: scale, dark: dark);
      final scope = _scope(t);
      final board = scope.read(liveProvider).board!;
      final root = board.threads.singleWhere(
        (e) => e.body.contains('ماتش الخميس'),
      );
      final rows = board.replies[root.id]!;
      final first = rows.first;
      final last = rows.last;
      final middle = rows.singleWhere((e) => e.id == last.replyTo);
      expect(first.authorId, last.authorId);
      expect(middle.replyTo, first.id);
      expect(middle.authorId, isNot(first.authorId));
      expect(key('feed-talks71'), findsNothing);
      await _talks(t);
      expect(key('live-dialogue-card-${last.id}'), findsOneWidget);
      for (final item in [first, middle, last]) {
        expect(key('live-dialogue-turn-${item.id}'), findsOneWidget);
      }
      expect(key('live-dialogue-turn-${rows[1].id}'), findsNothing);
      for (final m in board.members.values.where((m) => m.id != w.viewer)) {
        expect(find.textContaining(m.name), findsNothing);
      }
      await saveReview(t, 'local-talks71-$variant');
      await _open(t, 'talks71-watch-${root.id}');
      expect(scope.read(liveProvider).watched, contains(root.id));
      await _open(t, 'talks71-watch-${root.id}');
      expect(scope.read(liveProvider).watched, isNot(contains(root.id)));
      await _open(t, 'talks71-person-${first.id}');
      expect(key('live-profile'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await _open(t, 'talks71-reply-${middle.id}');
      expect(key('live-composer'), findsOneWidget);
      expect(
        find.descendant(
          of: key('live-composer'),
          matching: find.textContaining(middle.body.substring(0, 15)),
        ),
        findsOneWidget,
      );
      await _open(t, 'live-compose-close');
      await _open(t, 'talks71-more-${root.id}');
      expect(key('live-dialogue-card-${middle.id}'), findsOneWidget);
      expect(key('live-dialogue-turn-${last.id}'), findsNothing);
      await _open(t, 'live-dialogue-context-${middle.id}');
      expect(key('live-thread-entry-${root.id}'), findsOneWidget);
      await _open(t, 'live-thread-back');
      // The controls at the end of the first card can be farther than the
      // cached header at large font sizes. Return to the tab strip first.
      for (var i = 0; i < 5 && key('live-all').evaluate().isEmpty; i++) {
        await t.drag(key('live-home'), const Offset(0, 330));
        await t.pumpAndSettle();
      }
      await _open(t, 'live-all');
      await _scrollTo(t, 'feed71-words-${root.id}');
      expect(key('feed71-person-${last.id}'), findsOneWidget);
      await saveReview(t, 'local-inline71-$variant');
      await _open(t, 'talks71-more-${root.id}');
      expect(key('feed71-person-${last.id}'), findsNothing);
      await _finish(t);
    });
  }

  testWidgets('No fabricated siblings or stale participants after a block', (
    t,
  ) async {
    final (me, peer) = await _mount(t);
    final scope = _scope(t);
    final control = scope.read(liveProvider.notifier);
    final board = scope.read(liveProvider).board!;
    final root = board.threads.first;
    final other = board.replies[root.id]!.single;
    expect(root.authorId, peer.viewer);
    String post(LocalWorld person, String text, String? to) {
      final id = person.uuid();
      person.mutate({
        'op': 'publish',
        'kind': 'reply',
        'topic': root.topic,
        'body': text,
        'id': id,
        'parent': root.id,
        if (to != null) 'replyTo': to,
      });
      return id;
    }

    final fromMe = post(me, 'طب إيه اللي خلّاك تسأله عن المحطة؟', null);
    final sibling = post(peer, 'كملنا الكلام وإحنا بنمشي للمحطة.', other.id);
    await control.refresh();
    await t.pumpAndSettle();
    await _talks(t);
    expect(key('live-dialogue-card-$sibling'), findsOneWidget);
    expect(key('live-dialogue-turn-$fromMe'), findsNothing);
    final direct = post(peer, 'حسّيت إنه لسه حابب يكمل كلامه.', fromMe);
    await control.refresh();
    await t.pumpAndSettle();
    expect(key('live-dialogue-card-$direct'), findsOneWidget);
    expect(key('live-dialogue-turn-$fromMe'), findsOneWidget);
    expect(key('live-dialogue-turn-$sibling'), findsNothing);
    expect(key('talks71-reply-$fromMe'), findsNothing);
    peer.mutate({'op': 'block', 'member': me.viewer, 'enabled': true});
    await control.refresh();
    await t.pumpAndSettle();
    expect(key('talks71-row-${root.id}'), findsNothing);
    expect(find.textContaining('حسّيت إنه لسه'), findsNothing);
    await _finish(t);
  });
}
