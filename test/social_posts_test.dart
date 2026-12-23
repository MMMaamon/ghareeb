import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets(
    'Home reply opens its exact contribution, follows blocking and stays out of search',
    (t) async {
      await launch(t, 1280);
      final latest = key('reader-reply-t0-r1');
      final previous = key('reader-reply-t0-r0');
      expect(latest, findsOneWidget);
      expect(previous, findsNothing);
      expect(t.getSize(latest).shortestSide, greaterThanOrEqualTo(48));
      final scope = ProviderScope.containerOf(t.element(latest), listen: false);
      await press(t, latest);
      final page = t.widget<ThreadPage>(find.byType(ThreadPage));
      expect(page.id, 't0');
      expect(page.focusReplyId, 't0-r1');
      expect(latest, findsNothing);
      await press(t, find.byType(BackButton));
      await scope.read(communityProvider.notifier).block('m5', true);
      await t.pumpAndSettle();
      expect(latest, findsNothing);
      expect(previous, findsOneWidget);
      await t.enterText(key('search'), 'مجالي');
      await t.pumpAndSettle();
      expect(key('feed-surface-t0'), findsOneWidget);
      expect(previous, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'The discussion stack and count update after a participant is blocked',
    (t) async {
      await launch(t, 390);
      final link = key('discussion-link-t0');
      await t.ensureVisible(link);
      await t.pumpAndSettle();
      expect(key('feed-surface-t0'), findsOneWidget);
      expect(key('participant-t0-m0'), findsOneWidget);
      expect(key('participant-t0-m1'), findsOneWidget);
      expect(key('participant-t0-m5'), findsOneWidget);
      final scope = ProviderScope.containerOf(t.element(link), listen: false);
      await scope.read(communityProvider.notifier).block('m0', true);
      await t.pumpAndSettle();
      expect(key('participant-t0-m0'), findsNothing);
      expect(key('participant-t0-m5'), findsOneWidget);
      expect(
        find.descendant(of: link, matching: find.text('الردود  2')),
        findsOneWidget,
      );
      await press(t, link);
      expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't0');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Opening a post portrait reaches its author, not the reply action',
    (t) async {
      await launch(t, 1280);
      final portrait = key('post-author-t0');
      expect(t.getSize(portrait).shortestSide, greaterThanOrEqualTo(48));
      await press(t, portrait);
      expect(key('author-page'), findsOneWidget);
      await press(t, key('author-entry-t0'));
      expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't0');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Large text keeps compact appreciation and save controls accessible',
    (t) async {
      await launch(t, 320, scale: 1.35);
      await press(t, key('impact-post:t0'));
      await press(t, key('impact-choice-understood'));
      final impact = key('impact-post:t0');
      expect(
        find.descendant(of: impact, matching: find.text('حسّيت إنك فاهمني')),
        findsOneWidget,
      );
      for (final control in [
        impact,
        key('discussion-link-t0'),
        key('bookmark-t0'),
      ]) {
        await t.ensureVisible(control);
        await t.pumpAndSettle();
        expect(control.hitTestable(), findsOneWidget);
        expect(t.getSize(control).shortestSide, greaterThanOrEqualTo(48));
        expect(Directionality.of(t.element(control)), TextDirection.rtl);
      }
      await press(t, key('bookmark-t0'));
      expect(find.byTooltip('إزالة من المحفوظات'), findsWidgets);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Desktop recent conversations open the exact visible reply and respect privacy',
    (t) async {
      await launch(t, 1280);
      final rail = key('recent-replies');
      final scope = ProviderScope.containerOf(t.element(rail), listen: false);
      final last = scope
          .read(communityProvider)
          .requireValue
          .replies['t0']!
          .last;
      final link = key('recent-reply-${last.id}');
      await press(t, link);
      final page = t.widget<ThreadPage>(find.byType(ThreadPage));
      expect(page.id, 't0');
      expect(page.focusReplyId, last.id);
      await press(t, find.byType(BackButton));
      await t.enterText(key('search'), 'مجالي');
      await t.pumpAndSettle();
      expect(rail, findsNothing);
      await t.enterText(key('search'), '');
      await t.pumpAndSettle();
      expect(link, findsOneWidget);
      await scope.read(communityProvider.notifier).block(last.authorId, true);
      await t.pumpAndSettle();
      expect(link, findsNothing);
      expect(rail, findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Mobile shortcuts start a question or a story in place', (
    t,
  ) async {
    await launch(t, 390);
    for (final mode in ['question', 'story']) {
      await press(t, key('quick-$mode'));
      expect(key('post-body'), findsOneWidget);
      expect(key('publish'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('post-body'), findsNothing);
    }
  });

  testWidgets(
    'Opening the same discussion via its portrait keeps one Back step',
    (t) async {
      await launch(t, 390);
      final link = key('discussion-link-t0');
      final originalPosition = t.getCenter(link);
      await t.tap(link);
      await t.pumpAndSettle();
      final discussion = t.state(find.byType(ThreadPage));
      await press(t, key('post-author-t0'));
      expect(key('author-page'), findsOneWidget);
      await press(t, key('author-entry-t0'));
      expect(t.state(find.byType(ThreadPage)), same(discussion));
      await press(t, find.byType(BackButton));
      expect(find.byType(ThreadPage), findsNothing);
      expect(key('highlight-m1').hitTestable(), findsOneWidget);
      expect(t.getCenter(link), originalPosition);
    },
  );
}
