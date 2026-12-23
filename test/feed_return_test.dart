import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_helpers.dart';

Future<ScrollController> _feed(WidgetTester t, double width) async {
  await launch(t, width, scale: width == 320 ? 2 : 1);
  t.view.physicalSize = Size(width, 640);
  await t.pumpAndSettle();
  final list = find.byKey(const PageStorageKey('reading'));
  final scroll = t.widget<ListView>(list).controller!;
  expect(key('feed-to-top'), findsNothing);
  scroll.jumpTo(scroll.position.viewportDimension * 1.55);
  await t.pumpAndSettle();
  expect(key('feed-to-top').hitTestable(), findsOneWidget);
  return scroll;
}

void main() {
  setUpAll(loadFonts);
  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets('The feed top shortcut is reversible at $width', (t) async {
      final scroll = await _feed(t, width);
      final before = scroll.offset;
      final up = key('feed-to-top');
      expect(t.getSize(up).shortestSide, greaterThanOrEqualTo(48));
      expect(Directionality.of(t.element(up)), TextDirection.rtl);
      await press(t, up);
      expect(scroll.offset, 0);
      expect(key('daily-question').hitTestable(), findsOneWidget);
      if (width > 320) {
        expect(key('highlight-m1').hitTestable(), findsOneWidget);
      }
      await press(t, key('feed-go-back'));
      expect(scroll.offset, closeTo(before, 1));
      expect(key('feed-go-back'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Manual scroll drops the stored return point', (t) async {
    final scroll = await _feed(t, 390);
    await press(t, key('feed-to-top'));
    expect(key('feed-go-back'), findsOneWidget);
    scroll.jumpTo(120);
    await t.pumpAndSettle();
    scroll.jumpTo(0);
    await t.pumpAndSettle();
    expect(key('feed-go-back'), findsNothing);
    expect(key('feed-to-top'), findsNothing);
  });

  testWidgets('Search never inherits a feed return point', (t) async {
    await _feed(t, 1280);
    await press(t, key('feed-to-top'));
    await t.enterText(key('search'), 'منيو شيف');
    await t.pumpAndSettle();
    expect(key('feed-go-back'), findsNothing);
    expect(key('reply-match-t0-r0'), findsOneWidget);
    await t.enterText(key('search'), '');
    await t.pumpAndSettle();
    expect(key('feed-go-back'), findsNothing);
  });

  testWidgets('Reduced motion jumps instantly and hides during typing', (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final scroll = await _feed(t, 390);
    await t.tap(key('feed-to-top'));
    await t.pump();
    expect(scroll.offset, 0);
    await t.pumpAndSettle();
    expect(key('feed-go-back'), findsOneWidget);
    addTearDown(t.view.resetViewInsets);
    t.view.viewInsets = const FakeViewPadding(bottom: 180);
    await t.pumpAndSettle();
    expect(key('feed-go-back'), findsNothing);
  });
}
