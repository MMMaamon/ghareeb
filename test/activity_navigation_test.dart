import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/activity_state.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

Future<ProviderContainer> _inbox(
  WidgetTester t,
  double width, {
  int saved = 1,
  double scale = 1,
}) async {
  await launch(t, width, scale: scale);
  final scope = ProviderScope.containerOf(
    t.element(key('create')),
    listen: false,
  );
  for (var i = 0; i < saved; i++) {
    await scope.read(savedProvider.notifier).toggle('t$i');
  }
  await t.pumpAndSettle();
  await press(t, find.byTooltip('النشاط'));
  return scope;
}

void main() {
  setUpAll(loadFonts);

  for (final width in [320.0, 1280.0]) {
    testWidgets(
      'Portrait, read control and focused reply have separate actions at $width',
      (t) async {
        final scope = await _inbox(t, width, scale: width == 320 ? 2 : 1);
        final portrait = key('activity-author-t0-r2');
        final read = key('activity-read-t0-r2');
        expect(t.getSize(portrait).shortestSide, greaterThanOrEqualTo(48));
        expect(t.getSize(read).shortestSide, greaterThanOrEqualTo(48));

        await press(t, portrait);
        expect(key('author-page'), findsOneWidget);
        expect(scope.read(readRepliesProvider), isEmpty);
        await press(t, key('author-close'));
        expect(portrait, findsOneWidget);

        await press(t, read);
        expect(find.byType(ThreadPage), findsNothing);
        expect(scope.read(readRepliesProvider), {'t0-r2'});
        expect(find.text('غير المقروءة (2)'), findsOneWidget);
        await press(t, read);
        expect(scope.read(readRepliesProvider), isEmpty);
        expect(find.text('غير المقروءة (3)'), findsOneWidget);
        await press(t, key('activity-t0-r2'));
        final page = t.widget<ThreadPage>(find.byType(ThreadPage));
        expect(page.focusReplyId, 't0-r2');
        expect(scope.read(readRepliesProvider), {'t0-r2'});
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(read, findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Filters retain independent offsets and Back returns from unread to all',
    (t) async {
      await _inbox(t, 390, saved: 6);
      Finder list(String tab) => find.byKey(PageStorageKey('inbox-$tab'));
      double offset(String tab) => t
          .state<ScrollableState>(
            find
                .descendant(of: list(tab), matching: find.byType(Scrollable))
                .first,
          )
          .position
          .pixels;

      await t.drag(list('all'), const Offset(0, -370));
      await t.pumpAndSettle();
      final all = offset('all');
      expect(all, greaterThan(0));
      await press(t, key('activity-unread'));
      expect(offset('unread'), 0);
      await t.drag(list('unread'), const Offset(0, -210));
      await t.pumpAndSettle();
      final unread = offset('unread');
      expect(unread, greaterThan(0));
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(offset('all'), closeTo(all, 1));
      await press(t, key('activity-unread'));
      expect(offset('unread'), closeTo(unread, 1));
      await press(t, find.byType(BackButton));
      expect(offset('all'), closeTo(all, 1));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('activity-all'), findsNothing);
      expect(key('create'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Receipts follow tap order and a stale unsaved reply cannot mark or open',
    (t) async {
      final scope = await _inbox(t, 390);
      final receipts = scope.read(readRepliesProvider.notifier);
      await Future.wait([
        receipts.mark(['t0-r1', 't0-r2']),
        receipts.markUnread('t0-r2'),
      ]);
      await t.pumpAndSettle();
      expect(scope.read(readRepliesProvider), {'t0-r1'});
      final tap = t
          .widget<InkWell>(
            find
                .descendant(
                  of: key('activity-t0-r2'),
                  matching: find.byType(InkWell),
                )
                .first,
          )
          .onTap!;
      await scope.read(savedProvider.notifier).toggle('t0');
      await t.pumpAndSettle();
      expect(key('activity-t0-r2'), findsNothing);
      tap();
      await t.pumpAndSettle();
      expect(scope.read(readRepliesProvider), {'t0-r1'});
      expect(find.byType(ThreadPage), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
