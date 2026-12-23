import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

ProviderContainer _state(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('create')), listen: false);

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

Future<void> _visit(WidgetTester t, String id) async {
  final state = _state(t);
  final post = state.read(communityProvider).requireValue.entries[id]!;
  unawaited(ThreadPage.openEntry(t.element(key('create')), post));
  await t.pumpAndSettle();
  await press(t, key('thread-latest'));
  await _back(t);
  expect(state.read(readingTrailProvider).first, id);
}

void main() {
  setUpAll(loadFonts);
  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets(
      'Reading sheet opens, restores and clears without changing saved at $width',
      (t) async {
        await launch(t, width, scale: width == 320 ? 2 : 1);
        t.view.physicalSize = Size(width, 660);
        final state = _state(t);
        await state.read(savedProvider.notifier).setSaved('t0', true);
        await t.pumpAndSettle();
        expect(key('reading-open'), findsNothing);
        await _visit(t, 't0');
        if (width == 1280) {
          await press(t, key('reading-rail-t0'));
          expect(find.byType(ThreadPage), findsOneWidget);
          expect(key('thread-continue'), findsNothing);
          await _back(t);
        }
        await press(t, key('reading-open'));
        expect(key('reading-sheet'), findsOneWidget);
        await press(t, key('reading-resume-t0'));
        expect(find.byType(ThreadPage), findsOneWidget);
        expect(key('thread-continue'), findsNothing);
        final list = find
            .descendant(
              of: find.byType(ThreadPage),
              matching: find.byType(ListView),
            )
            .first;
        expect(t.widget<ListView>(list).controller!.offset, greaterThan(64));
        await _back(t);
        expect(key('reading-sheet'), findsOneWidget);
        // At 200% text the last row is beyond the lazy viewport.
        final sheet = find.descendant(
          of: key('reading-sheet'),
          matching: find.byType(ListView),
        );
        await t.dragUntilVisible(
          key('reading-clear'),
          sheet,
          const Offset(0, -150),
        );
        await t.pumpAndSettle();
        await press(t, key('reading-clear'));
        await press(t, find.text('إلغاء'));
        expect(state.read(readingTrailProvider), ['t0']);
        await press(t, key('reading-clear'));
        await press(t, key('reading-confirm-clear'));
        expect(key('reading-sheet'), findsNothing);
        expect(key('reading-open'), findsNothing);
        expect(state.read(savedProvider), {'t0'});
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Discarding an item leaves the rest open and a block hides the next row',
    (t) async {
      await launch(t, 320, scale: 1.5);
      final state = _state(t);
      await _visit(t, 't0');
      await _visit(t, 't1');
      await press(t, key('reading-open'));
      await press(t, key('reading-forget-t1'));
      expect(key('reading-row-t1'), findsNothing);
      expect(key('reading-row-t0'), findsOneWidget);
      await state.read(communityProvider.notifier).block('m1', true);
      await t.pumpAndSettle();
      expect(key('reading-row-t0'), findsNothing);
      await press(t, key('reading-close'));
      expect(key('reading-open'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
