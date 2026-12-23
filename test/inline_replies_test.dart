import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);
  final toggle = key('replies-toggle-t0');
  final panel = key('inline-replies-t0');
  final full = key('replies-full-t0');
  final first = key('inline-reply-t0-r2');
  final second = key('inline-reply-t0-r1');
  final third = key('inline-reply-t0-r0');

  testWidgets(
    'Inline replies reveal the latest three and jump to the exact reply',
    (t) async {
      await launch(t, 390);
      // The full daily prompt precedes the discussion and its reply preview.
      await t.ensureVisible(toggle);
      await t.pumpAndSettle();
      expect(toggle.hitTestable(), findsOneWidget);
      expect(t.getSize(toggle).shortestSide, greaterThanOrEqualTo(48));
      expect(panel, findsNothing);
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(find.byType(ThreadPage), findsNothing);
      expect(t.getTopLeft(first).dy, lessThan(t.getTopLeft(second).dy));
      expect(t.getTopLeft(second).dy, lessThan(t.getTopLeft(third).dy));
      expect(
        find.descendant(of: panel, matching: find.text('صاحب النقاش')),
        findsOneWidget,
      );
      expect(first.hitTestable(), findsOneWidget);
      // All three replies have their own signature and response action.
      // The discussion link follows the last reply below the fold.
      await t.ensureVisible(full);
      await t.pumpAndSettle();
      expect(full.hitTestable(), findsOneWidget);
      await press(t, second);
      final page = t.widget<ThreadPage>(find.byType(ThreadPage));
      expect(page.id, 't0');
      expect(page.focusReplyId, 't0-r1');
      await press(t, find.byType(BackButton));
      expect(panel, findsOneWidget);
      await press(t, toggle);
      expect(panel, findsNothing);
      expect(key('reader-reply-t0-r1'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'New and hidden responses update the open preview without stale taps',
    (t) async {
      await launch(t, 1280);
      final session = ProviderScope.containerOf(
        t.element(toggle),
        listen: false,
      );
      final notifier = session.read(communityProvider.notifier);
      await press(t, toggle);
      final stale = t.widget<InkWell>(second).onTap!;
      await notifier.publish(
        'work',
        'reply',
        'ممكن تبدأ بحاجة صغيرة وتجرب معاها.',
        parent: 't0',
      );
      await t.pumpAndSettle();
      final latest = session
          .read(communityProvider)
          .requireValue
          .replies['t0']!
          .last;
      expect(key('inline-reply-${latest.id}'), findsOneWidget);
      expect(second, findsOneWidget);
      expect(third, findsNothing);
      await notifier.block('m5', true);
      await t.pumpAndSettle();
      expect(second, findsNothing);
      expect(third, findsOneWidget);
      stale();
      await t.pumpAndSettle();
      expect(find.byType(ThreadPage), findsNothing);
      await notifier.block('m1', true);
      await t.pumpAndSettle();
      expect(panel, findsNothing);
      expect(toggle, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'A reader at 200% on a narrow dark screen can open the entire conversation',
    (t) async {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await launch(t, 320, scale: 2);
      await press(t, toggle);
      expect(toggle.hitTestable(), findsOneWidget);
      expect(first.hitTestable(), findsOneWidget);
      expect(Directionality.of(t.element(first)), TextDirection.rtl);
      await press(t, full);
      final page = t.widget<ThreadPage>(find.byType(ThreadPage));
      expect(page.id, 't0');
      expect(page.focusReplyId, isNull);
      expect(t.takeException(), isNull);
    },
  );
}
