import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/highlights.dart';
import 'package:ghareeb/identity/avatar.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('Five portraits fit at 390 with another visible on the left', (
    t,
  ) async {
    await launch(t, 390);
    final strip = find.byType(CommunityHighlights);
    final bounds = t.getRect(strip);
    final tiles = find.descendant(
      of: strip,
      matching: find.byType(HighlightPortrait),
    );
    final rects = [
      for (var i = 0; i < tiles.evaluate().length; i++) t.getRect(tiles.at(i)),
    ];
    expect(
      rects.where((r) => r.left >= bounds.left && r.right <= bounds.right),
      hasLength(5),
    );
    expect(
      rects.where((r) => r.left < bounds.left && r.right > bounds.left),
      hasLength(1),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('A tap on the plane opens the scenario at 320 with 2× type', (
    t,
  ) async {
    await launch(t, 320, scale: 2);
    final plane = key('scenario-plane');
    final fox = find.descendant(
      of: key('highlight-m1'),
      matching: find.byType(PersonaAvatar),
    );
    expect(t.getTopLeft(plane).dy, lessThan(t.getTopLeft(fox).dy));
    expect(t.getSize(plane).shortestSide, greaterThanOrEqualTo(48));
    expect(key('scenario-skip'), findsOneWidget);
    expect(key('highlight-m2'), findsOneWidget);
    await t.tapAt(t.getCenter(plane));
    await t.pumpAndSettle();
    expect(key('scenario-note'), findsOneWidget);
    expect(key('scenario-back'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
