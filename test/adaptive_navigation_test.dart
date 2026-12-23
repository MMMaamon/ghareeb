import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('Save prompt leads back to a usable feed', (t) async {
    await launch(t, 390);
    await press(t, find.text('المحفوظات'));
    await press(t, find.text('تصفّح النقاشات'));
    expect(find.byType(EntryCard), findsWidgets);
    await press(t, find.byTooltip('حفظ'));
    await press(t, find.text('المحفوظات'));
    expect(find.text('تصفّح النقاشات'), findsNothing);
    expect(find.byType(EntryCard), findsOneWidget);
  });

  testWidgets('Keyboard search returns to the board without losing location', (
    t,
  ) async {
    await launch(t, 1280);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyK);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(key('search')).focusNode!.hasFocus, isTrue);
    await t.enterText(key('search'), 'منيو شيف');
    await t.pumpAndSettle();
    expect(key('reply-match-t0-r0'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(key('search')).controller!.text, isEmpty);
    expect(key('scenario-open'), findsOneWidget);
  });

  testWidgets('Compact search survives resize and respects Back', (t) async {
    await launch(t, 390);
    await press(t, find.byTooltip('بحث'));
    await t.enterText(key('search'), 'منيو شيف');
    await t.pumpAndSettle();
    for (final size in const [
      Size(844, 390),
      Size(880, 760),
      Size(1150, 740),
      Size(360, 780),
    ]) {
      t.view.physicalSize = size;
      await t.pumpAndSettle();
      expect(t.widget<TextField>(key('search')).controller!.text, 'منيو شيف');
      expect(key('reply-match-t0-r0'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(key('search'), findsNothing);
    expect(key('scenario-open'), findsOneWidget);
  });
}
