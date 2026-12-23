import 'package:flutter_test/flutter_test.dart';
import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);
  for (final width in [360.0, 375.0, 390.0, 430.0]) {
    testWidgets(
      'Daily question leads the feed and reading stays reachable at $width',
      (t) async {
        await launch(t, width);
        final story = key('highlight-m1');
        expect(t.getSize(story).height, greaterThan(t.getSize(story).width));
        expect(
          t.getCenter(key('daily-question')).dy,
          lessThan(t.getCenter(story).dy),
        );
        expect(key('topic-chip-following').hitTestable(), findsOneWidget);
        expect(key('scenario-open').hitTestable(), findsOneWidget);
        expect(t.getTopLeft(key('feed-surface-t0')).dy, lessThan(560));
        await t.ensureVisible(key('reader-reply-t0-r1'));
        await t.pumpAndSettle();
        expect(key('reader-reply-t0-r1').hitTestable(), findsOneWidget);
        // Return to the start of the feed without paging the horizontal tabs.
        await t.ensureVisible(key('daily-prompt'));
        await t.pumpAndSettle();
        expect(key('topic-chip-following').hitTestable(), findsOneWidget);
        await t.tap(key('topic-chip-following'));
        await t.pumpAndSettle();
        expect(key('save-topics'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('Desktop sidebar remains reachable while posts scroll', (
    t,
  ) async {
    await launch(t, 1280);
    final compose = key('create');
    final previous = t.getCenter(compose);
    final first = t.getCenter(key('feed-surface-t0'));
    expect(previous.dx, greaterThan(first.dx));
    await t.dragFrom(first, const Offset(0, -480));
    await t.pumpAndSettle();
    expect(t.getCenter(compose), previous);
    expect(key('search').hitTestable(), findsOneWidget);
    expect(find.byTooltip('النشاط').hitTestable(), findsOneWidget);
  });
}
