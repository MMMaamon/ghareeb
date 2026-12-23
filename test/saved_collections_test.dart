import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  Future<ProviderContainer> openSaved(
    WidgetTester t,
    double width, {
    double scale = 1,
    List<String> ids = const ['t0', 't3'],
  }) async {
    await launch(t, width, scale: scale);
    final tab = find.text('المحفوظات').first;
    final scope = ProviderScope.containerOf(t.element(tab), listen: false);
    final saved = scope.read(savedProvider.notifier);
    for (final id in ids) {
      await saved.toggle(id);
    }
    await t.pumpAndSettle();
    await press(t, tab);
    expect(key('saved-topic-all'), findsOneWidget);
    expect(key('saved-topic-work'), findsOneWidget);
    expect(key('saved-topic-money'), findsOneWidget);
    return scope;
  }

  for (final width in [320.0, 1280.0]) {
    testWidgets('Saved topics apply to both list and grid at $width', (
      t,
    ) async {
      final scope = await openSaved(t, width, scale: width == 320 ? 2 : 1);
      await press(t, key('saved-topic-money'));
      expect(t.widget<EntryCard>(find.byType(EntryCard)).post.id, 't3');
      final grid = key('saved-grid');
      expect(Directionality.of(t.element(grid)), TextDirection.rtl);
      await press(t, grid);
      expect(find.byType(EntryCard), findsNothing);
      expect(key('saved-tile-t3'), findsOneWidget);
      expect(key('saved-tile-t0'), findsNothing);

      await press(t, key('saved-topic-work'));
      final tile = key('saved-tile-t0');
      expect(tile, findsOneWidget);
      expect(key('saved-tile-t3'), findsNothing);
      await press(t, tile);
      expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't0');
      await press(t, find.byType(BackButton));
      expect(tile, findsOneWidget);
      await press(t, key('saved-list'));
      expect(tile, findsNothing);
      expect(t.widget<EntryCard>(find.byType(EntryCard)).post.id, 't0');

      await press(t, key('saved-topic-all'));
      await press(t, grid);
      expect(tile, findsOneWidget);
      expect(key('saved-tile-t3'), findsOneWidget);
      expect(scope.read(savedProvider), {'t0', 't3'});
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'Search widens only to saved topics and keeps the matching reply',
    (t) async {
      final scope = await openSaved(t, 1280);
      await press(t, key('saved-grid'));
      await press(t, key('saved-topic-money'));

      Future<void> search(String query) async {
        await t.enterText(key('search'), query);
        await t.pumpAndSettle();
      }

      // A real match in the unsaved work thread t5 cannot offer expansion.
      await search('اجتماعات الفريق');
      expect(find.byType(EntryCard), findsNothing);
      expect(key('saved-tile-t3'), findsNothing);
      expect(key('saved-expand'), findsNothing);
      expect(key('widen-search'), findsNothing);

      await search('منيو شيف');
      expect(key('reply-match-t0-r0'), findsNothing);
      expect(find.byType(EntryCard), findsNothing);
      await press(t, key('saved-expand'));
      expect(t.widget<TextField>(key('search')).controller!.text, 'منيو شيف');
      expect(key('saved-expand'), findsNothing);
      expect(key('reply-match-t0-r0'), findsOneWidget);
      expect(t.widget<EntryCard>(find.byType(EntryCard)).post.id, 't0');
      expect(key('saved-tile-t0'), findsNothing);

      // The expanded search must still exclude posts outside the collection.
      await search('اجتماعات الفريق');
      expect(find.byType(EntryCard), findsNothing);
      expect(key('saved-expand'), findsNothing);
      expect(key('widen-search'), findsNothing);
      expect(scope.read(savedProvider), {'t0', 't3'});
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Blocking a saved author removes the topic and resets the grid', (
    t,
  ) async {
    final scope = await openSaved(t, 1280, ids: ['t0', 't3', 't4']);
    final community = scope.read(communityProvider.notifier);
    final root = scope.read(communityProvider).requireValue.entries['t0']!;
    await press(t, key('saved-grid'));
    await press(t, key('saved-topic-work'));
    expect(key('saved-tile-t0'), findsOneWidget);
    expect(key('saved-tile-t3'), findsNothing);

    await community.block(root.authorId, true);
    await t.pumpAndSettle();
    expect(key('saved-topic-work'), findsNothing);
    expect(key('saved-tile-t0'), findsNothing);
    expect(key('saved-tile-t3'), findsOneWidget);
    expect(key('saved-tile-t4'), findsOneWidget);
    expect(scope.read(savedProvider), {'t0', 't3', 't4'});

    await community.block(root.authorId, false);
    await t.pumpAndSettle();
    expect(key('saved-topic-work'), findsOneWidget);
    expect(key('saved-tile-t0'), findsOneWidget);
    expect(key('saved-tile-t3'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Removing the last item in a topic restores all remaining bookmarks',
    (t) async {
      final scope = await openSaved(t, 390, ids: ['t0', 't3', 't5']);
      final saved = scope.read(savedProvider.notifier);
      await press(t, key('saved-topic-work'));
      await saved.toggle('t0');
      await t.pumpAndSettle();
      expect(t.widget<EntryCard>(find.byType(EntryCard)).post.id, 't5');
      expect(key('saved-topic-work'), findsOneWidget);

      await saved.toggle('t5');
      await t.pumpAndSettle();
      expect(key('saved-topic-work'), findsNothing);
      expect(key('saved-topic-all'), findsNothing);
      expect(t.widget<EntryCard>(find.byType(EntryCard)).post.id, 't3');
      expect(key('saved-grid'), findsOneWidget);

      await saved.toggle('t3');
      await t.pumpAndSettle();
      expect(key('saved-grid'), findsNothing);
      expect(find.byType(EntryCard), findsNothing);
      expect(find.text('تصفّح النقاشات'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Paging the saved strip exposes the last topic and returns to all',
    (t) async {
      await openSaved(t, 390, ids: ['t0', 't1', 't2', 't3', 't4']);
      final last = key('saved-topic-life');
      final arrow = key('saved-page');
      expect(last.hitTestable(), findsNothing);
      for (
        var i = 0;
        i < 4 && find.byTooltip('أول المحفوظات').evaluate().isEmpty;
        i++
      ) {
        await press(t, arrow);
      }
      expect(last.hitTestable(), findsOneWidget);
      await press(t, last);
      expect(t.widget<EntryCard>(find.byType(EntryCard)).post.id, 't4');
      await press(t, arrow);
      expect(key('saved-topic-all').hitTestable(), findsOneWidget);
      await press(t, key('saved-topic-all'));
      expect(t.widget<EntryCard>(find.byType(EntryCard).first).post.id, 't0');
      expect(t.takeException(), isNull);
    },
  );
}
