import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/navigation.dart';
import 'package:ghareeb/topics/topics.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  for (final width in [320.0, 390.0]) {
    testWidgets(
      'Complete Arabic topic chips page and restore selection at $width',
      (t) async {
        await launch(t, width, scale: width == 320 ? 1.35 : 1);
        final more = key('topic-page');
        await t.ensureVisible(more);
        await t.pumpAndSettle();
        expect(key('topic-chip-following').hitTestable(), findsOneWidget);
        final visited = <String>{};
        for (var page = 0; page <= topics.length + 1; page++) {
          final strip = t.getRect(find.byType(TopicChips));
          final arrow = t.getRect(more);
          for (final id in ['all', 'following', ...topics.keys]) {
            final chip = key('topic-chip-$id').hitTestable();
            if (chip.evaluate().isEmpty) continue;
            visited.add(id);
            final bounds = t.getRect(chip);
            expect(bounds.left, greaterThanOrEqualTo(arrow.right - 0.1));
            expect(bounds.right, lessThanOrEqualTo(strip.right + 0.1));
          }
          if (visited.contains('life')) break;
          await press(t, more);
        }
        expect(visited, {'all', 'following', ...topics.keys});
        await press(t, key('topic-chip-life'));
        final selected = key('topic-chip-life');
        expect(t.widget<ChoiceChip>(selected).selected, isTrue);
        expect(
          t.widget<EntryCard>(find.byType(EntryCard).first).post.topic,
          'life',
        );
        await press(t, more);
        expect(key('topic-chip-all').hitTestable(), findsOneWidget);
        await press(t, key('topic-chip-all'));
        expect(key('scenario-open'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('Broaden a search without retyping a matching reply', (t) async {
    await launch(t, 1280);
    final scope = ProviderScope.containerOf(
      t.element(key('search')),
      listen: false,
    );
    scope.read(navigationProvider.notifier).showFeed(topic: 'relations');
    await t.pumpAndSettle();
    await t.enterText(key('search'), 'منيو شيف');
    await t.pumpAndSettle();
    expect(find.text('البحث في كل المجتمعات'), findsOneWidget);
    await press(t, key('widen-search'));
    expect(scope.read(navigationProvider).topic, isNull);
    expect(t.widget<TextField>(key('search')).controller!.text, 'منيو شيف');
    expect(key('reply-match-t0-r0'), findsOneWidget);

    await press(t, find.byTooltip('تصفية النقاشات'));
    await press(t, find.text('الحكايات'));
    expect(find.text('البحث في كل الأنواع'), findsOneWidget);
    await press(t, key('widen-search'));
    expect(key('reply-match-t0-r0'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Empty bookmark searches keep unsaved replies out of scope', (
    t,
  ) async {
    await launch(t, 390);
    await press(t, find.text('المحفوظات'));
    await press(t, find.byTooltip('بحث'));
    await t.enterText(key('search'), 'منيو شيف');
    await t.pumpAndSettle();
    expect(key('widen-search'), findsNothing);
    expect(key('reply-match-t0-r0'), findsNothing);
    await press(t, key('clear-empty-search'));
    expect(key('search'), findsNothing);
    expect(find.text('تصفّح النقاشات'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Clear unmatched search and type together without clearing topic',
    (t) async {
      await launch(t, 320, scale: 1.35);
      final scope = ProviderScope.containerOf(
        t.element(key('create')),
        listen: false,
      );
      scope.read(navigationProvider.notifier).showFeed(topic: 'work');
      await t.pumpAndSettle();
      await press(t, find.byTooltip('تصفية النقاشات'));
      await press(t, find.text('الحكايات'));
      await press(t, find.byTooltip('بحث'));
      await t.enterText(key('search'), 'غيرموجودهنا');
      await t.pumpAndSettle();
      await press(t, key('clear-empty-search'));
      expect(key('search'), findsNothing);
      expect(scope.read(navigationProvider).topic, 'work');
      expect(
        t.widget<EntryCard>(find.byType(EntryCard).first).post.kind,
        'ask',
      );
      expect(t.takeException(), isNull);
    },
  );
}
