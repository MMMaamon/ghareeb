import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/identity/avatar.dart';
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
      'Read one exact branch, switch at fork, revoke on block $variant',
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
        SharedPreferences.setMockInitialValues({});
        final world = LocalWorld.seeded();
        await t.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('review-screen'),
            child: LocalPlayground(temporary: true, world: world),
          ),
        );
        await t.pumpAndSettle();
        final scope = ProviderScope.containerOf(
          t.element(key('live-home')),
          listen: false,
        );
        final board = scope.read(liveProvider).board!;
        final booking = board.entries.values.singleWhere(
          (e) => e.body.contains('أعزمه إزاي'),
        );
        final question = booking.id;
        final answer = board.entries.values.singleWhere(
          (e) => e.body.contains('وحشني تعليقك'),
        );
        final suggestion = answer.replyTo!;
        final other = board.entries.values.singleWhere(
          (e) => e.replyTo == question && e.id != suggestion,
        );
        if (key('opinion-home').evaluate().isEmpty) {
          await t.scrollUntilVisible(
            key('opinion-home'),
            140,
            scrollable: find
                .descendant(
                  of: find.byType(RefreshIndicator),
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w is Scrollable &&
                        w.axisDirection == AxisDirection.down,
                  ),
                )
                .first,
            maxScrolls: 15,
          );
          await t.pumpAndSettle();
        }
        await _tap(t, 'opinion-home');
        await _tap(t, 'opinion-open-$question');
        await _tap(t, 'opinion-thread-$question');
        await _tap(t, 'branch-open-$question');
        expect(key('branch-reader'), findsOneWidget);
        expect(key('branch-step-${booking.parent}'), findsOneWidget);
        expect(key('branch-step-$question'), findsOneWidget);
        expect(
          find.textContaining(board.members[booking.authorId]!.name),
          findsNothing,
        );
        await Scrollable.ensureVisible(
          t.element(key('branch-fork-$question')),
          alignment: size.width < 350 ? .52 : .42,
        );
        await t.pumpAndSettle();
        expect(key('branch-step-$suggestion'), findsOneWidget);
        expect(key('branch-step-${other.id}'), findsNothing);
        expect(key('live-reply-$suggestion'), findsOneWidget);
        await saveReview(t, 'local-branch68-$variant');
        await _tap(t, 'branch-person-$suggestion');
        expect(key('live-profile'), findsOneWidget);
        expect(key('live-profile-name'), findsNothing);
        await t.tap(find.byType(BackButtonIcon));
        await t.pumpAndSettle();
        await _tap(t, 'branch-fork-$question');
        expect(key('branch-choices'), findsOneWidget);
        await _tap(t, 'branch-choose-${other.id}');
        expect(key('branch-step-${other.id}'), findsOneWidget);
        expect(key('branch-step-$suggestion'), findsNothing);
        expect(key('branch-step-${answer.id}'), findsNothing);
        if (size.width > 900) {
          // Reply to a non-leaf. The new words should take the reader down
          // that path even when an older sibling already has a follow-up.
          await _tap(t, 'live-reply-$question');
          await t.ensureVisible(key('live-body'));
          const words =
              'هفتكر آخر مرة لعبنا سوا وأبعت له أول حاجة ضحكتنا يومها.';
          await t.enterText(key('live-body'), words);
          await t.pumpAndSettle();
          await _tap(t, 'live-review');
          expect(world.posts.values.where((e) => e['body'] == words), isEmpty);
          await _tap(t, 'live-publish');
          final own = scope
              .read(liveProvider)
              .board!
              .entries
              .values
              .singleWhere((e) => e.body == words);
          expect(own.replyTo, question);
          expect(key('branch-step-${own.id}'), findsOneWidget);
          expect(key('branch-step-${other.id}'), findsNothing);
          expect(key('branch-step-$suggestion'), findsNothing);
        }
        await scope.read(liveProvider.notifier).send('block', {
          'member': booking.authorId,
          'enabled': true,
        });
        await t.pumpAndSettle();
        expect(key('branch-unavailable'), findsOneWidget);
        expect(find.text(booking.body), findsNothing);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
        expect(t.takeException(), isNull);
      },
    );
  }
}
