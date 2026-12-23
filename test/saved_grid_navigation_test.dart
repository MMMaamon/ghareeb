import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/activity_state.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

Future<ProviderContainer> _grid(WidgetTester t, double width) async {
  await launch(t, width, scale: width == 320 ? 2 : 1);
  final tab = find.text('المحفوظات').first;
  final scope = ProviderScope.containerOf(t.element(tab), listen: false);
  await scope.read(savedProvider.notifier).toggle('t0');
  await t.pumpAndSettle();
  await press(t, tab);
  await press(t, key('saved-grid'));
  return scope;
}

void main() {
  setUpAll(loadFonts);
  for (final width in [320.0, 1280.0]) {
    testWidgets('Saved card and newest unread are independent at $width', (
      t,
    ) async {
      final scope = await _grid(t, width);
      final tile = key('saved-tile-t0');
      final jump = key('saved-replies-t0');
      expect(t.getSize(jump).shortestSide, greaterThanOrEqualTo(48));
      expect(
        t.getSize(key('grid-bookmark-t0')).shortestSide,
        greaterThanOrEqualTo(48),
      );
      await press(t, tile);
      final page = find.byType(ThreadPage);
      expect(t.widget<ThreadPage>(page).focusReplyId, isNull);
      expect(scope.read(readRepliesProvider), isEmpty);
      await press(t, find.byType(BackButton));

      await press(t, jump);
      expect(t.widget<ThreadPage>(page).focusReplyId, 't0-r2');
      expect(scope.read(readRepliesProvider), {'t0-r2'});
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(tile, findsOneWidget);
      await press(t, jump);
      expect(t.widget<ThreadPage>(page).focusReplyId, 't0-r1');
      expect(scope.read(readRepliesProvider), {'t0-r2', 't0-r1'});
      await press(t, find.byType(BackButton));
      await scope.read(readRepliesProvider.notifier).mark(['t0-r0']);
      await t.pumpAndSettle();
      await press(t, jump);
      expect(t.widget<ThreadPage>(page).focusReplyId, 't0-r2');
      expect(scope.read(readRepliesProvider), {'t0-r2', 't0-r1', 't0-r0'});
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('An old saved reply button cannot read a replaced target', (
    t,
  ) async {
    final scope = await _grid(t, 390);
    final stale = t.widget<InkWell>(key('saved-replies-t0')).onTap!;
    await scope.read(readRepliesProvider.notifier).mark(['t0-r2']);
    await t.pumpAndSettle();
    stale();
    await t.pumpAndSettle();
    expect(find.byType(ThreadPage), findsNothing);
    expect(scope.read(readRepliesProvider), {'t0-r2'});
    expect(t.takeException(), isNull);
  });

  testWidgets('Removing and restoring a card never opens its thread', (
    t,
  ) async {
    final scope = await _grid(t, 390);
    await press(t, key('grid-bookmark-t0'));
    expect(scope.read(savedProvider), isEmpty);
    expect(key('saved-tile-t0'), findsNothing);
    await press(t, key('bookmark-undo'));
    expect(scope.read(savedProvider), {'t0'});
    expect(key('saved-tile-t0'), findsOneWidget);
    expect(scope.read(readRepliesProvider), isEmpty);
    expect(find.byType(ThreadPage), findsNothing);
    expect(t.takeException(), isNull);
  });
}
