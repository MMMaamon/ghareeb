import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/activity_state.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/saved_unread.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  Future<ProviderContainer> open(WidgetTester t, double width) async {
    await launch(t, width, scale: width == 320 ? 2 : 1);
    final tab = find.text('المحفوظات').first;
    final scope = ProviderScope.containerOf(t.element(tab), listen: false);
    final saved = scope.read(savedProvider.notifier);
    for (final id in ['t0', 't1', 't3']) {
      await saved.toggle(id);
    }
    await t.pumpAndSettle();
    await press(t, tab);
    return scope;
  }

  for (final width in [320.0, 1280.0]) {
    testWidgets(
      'Sorting bookmarks retains the selected mode and topic at $width',
      (t) async {
        final scope = await open(t, width);
        String firstId() =>
            t.widget<EntryCard>(find.byType(EntryCard).first).post.id;
        expect(firstId(), 't0');
        await press(t, find.byTooltip('ترتيب النقاشات'));
        await press(t, find.text('آخر حفظ'));
        expect(firstId(), 't3');
        await press(t, key('saved-grid'));
        expect(key('saved-tile-t3'), findsOneWidget);
        await press(t, key('saved-topic-work'));
        expect(key('saved-tile-t0'), findsOneWidget);
        expect(key('saved-tile-t3'), findsNothing);
        await press(t, key('saved-topic-all'));
        await press(t, key('saved-list'));
        expect(firstId(), 't3');
        final saved = scope.read(savedProvider.notifier);
        await saved.toggle('t0');
        await saved.toggle('t0');
        await t.pumpAndSettle();
        expect(firstId(), 't0');
        expect(t.takeException(), isNull);
      },
    );
    testWidgets(
      'Only unread bookmarks, remove last unread, restore list at $width',
      (t) async {
        final scope = await open(t, width);
        final read = scope.read(readRepliesProvider.notifier);
        await read.mark(
          scope
              .read(activityProvider)
              .where((row) => row.thread.id != 't0')
              .map((row) => row.reply.id),
        );
        await t.pumpAndSettle();
        await press(t, key('saved-grid'));
        await press(t, key('saved-unread'));
        expect(scope.read(savedUnreadProvider).keys, ['t0']);
        expect(key('saved-tile-t0'), findsOneWidget);
        expect(key('saved-tile-t1'), findsNothing);
        await read.mark(
          scope.read(activityProvider).map((row) => row.reply.id),
        );
        await t.pumpAndSettle();
        expect(key('saved-tile-t0'), findsNothing);
        expect(find.text('قرأت كل الردود في محفوظاتك.'), findsOneWidget);
        await press(t, key('saved-unread-reset'));
        expect(key('saved-tile-t0'), findsOneWidget);
        expect(scope.read(savedProvider), {'t0', 't1', 't3'});
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('A matching reply persists in search sorted by save time', (
    t,
  ) async {
    final scope = await open(t, 1280);
    await press(t, key('saved-grid'));
    await press(t, key('saved-unread'));
    await press(t, find.byTooltip('ترتيب النقاشات'));
    await press(t, find.text('آخر حفظ'));
    await t.enterText(key('search'), 'منيو شيف');
    await t.pumpAndSettle();
    expect(key('reply-match-t0-r0'), findsOneWidget);
    await scope.read(readRepliesProvider.notifier).mark([
      't0-r0',
      't0-r1',
      't0-r2',
    ]);
    await t.pumpAndSettle();
    expect(key('reply-match-t0-r0'), findsNothing);
    await press(t, key('saved-unread'));
    expect(key('reply-match-t0-r0'), findsOneWidget);
    await t.enterText(key('search'), '');
    await t.pumpAndSettle();
    expect(key('saved-tile-t3'), findsOneWidget);
  });
}
