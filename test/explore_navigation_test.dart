import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/explore.dart';
import 'package:ghareeb/community/navigation.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

Future<ProviderContainer> _explore(
  WidgetTester t,
  double width, {
  double scale = 1,
}) async {
  await launch(t, width, scale: scale);
  final open = key('explore-open');
  final scope = ProviderScope.containerOf(t.element(open), listen: false);
  await press(t, open);
  return scope;
}

void main() {
  setUpAll(loadFonts);

  for (final width in [390.0, 1280.0]) {
    testWidgets(
      'Browse by kind, open a featured post and step back at $width',
      (t) async {
        await _explore(t, width);
        await press(t, key('explore-tab-questions'));
        expect(key('explore-result-t0'), findsOneWidget);
        expect(key('explore-result-t1'), findsNothing);
        await press(t, key('explore-tab-stories'));
        expect(key('explore-result-t0'), findsNothing);
        await press(t, key('explore-result-t1'));
        expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't1');
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(key('explore-result-t1').hitTestable(), findsOneWidget);
        await press(t, find.byType(BackButton));
        expect(key('explore-entry-t0'), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.byType(ExploreView), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('Large text keeps community shortcuts reachable in RTL', (
    t,
  ) async {
    final scope = await _explore(t, 320, scale: 2);
    await press(t, key('explore-tab-stories'));
    expect(key('explore-result-t1'), findsOneWidget);
    await press(t, key('explore-tab-communities'));
    expect(key('explore-entry-t0'), findsNothing);
    expect(key('explore-manage'), findsOneWidget);
    await press(t, key('explore-topic-life'));
    expect(scope.read(navigationProvider).topic, 'life');
    expect(find.byType(ExploreView), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Switching sections preserves the overview scroll on Escape', (
    t,
  ) async {
    await _explore(t, 390);
    await press(t, key('explore-next'));
    final second = key('explore-entry-t1');
    final horizontal = t.getTopLeft(second).dx;
    final gallery = key('explore-topic-work');
    await t.drag(gallery, const Offset(0, -210));
    await t.pumpAndSettle();
    final before = t.getTopLeft(gallery);
    await press(t, key('explore-tab-questions'));
    expect(gallery, findsNothing);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(t.getTopLeft(gallery), before);
    expect(t.getTopLeft(second).dx, closeTo(horizontal, 1));
    expect(t.widget<IconButton>(key('explore-previous')).onPressed, isNotNull);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'A blocked author disappears from the active section and overview',
    (t) async {
      final scope = await _explore(t, 390);
      await press(t, key('explore-tab-questions'));
      expect(key('explore-result-t0'), findsOneWidget);
      final board = scope.read(communityProvider).requireValue;
      await scope
          .read(communityProvider.notifier)
          .block(board.entries['t0']!.authorId, true);
      await t.pumpAndSettle();
      expect(key('explore-result-t0'), findsNothing);
      expect(key('explore-result-t2'), findsOneWidget);
      await press(t, key('explore-tab-all'));
      expect(key('explore-entry-t0'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
