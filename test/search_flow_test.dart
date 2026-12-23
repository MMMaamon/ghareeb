import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/feed.dart';
import 'package:ghareeb/community/state.dart';
import 'widget_helpers.dart' show loadFonts, key, launch, press;

void main() {
  setUpAll(loadFonts);

  testWidgets(
    'Reply search opens the matching reply and clears blocked results',
    (t) async {
      await launch(t, 1280);
      await t.enterText(key('search'), 'شيـف مَنْيُو');
      await t.pumpAndSettle();
      expect(find.byType(EntryCard), findsOneWidget);
      expect(find.textContaining('ردّ مطابق من'), findsOneWidget);
      await press(t, key('reply-match-t0-r0'));
      expect(
        t.widget<ThreadPage>(find.byType(ThreadPage)).focusReplyId,
        't0-r0',
      );
      expect(
        t
            .widgetList<EntryCard>(find.byType(EntryCard))
            .where((e) => e.highlighted)
            .single
            .post
            .id,
        't0-r0',
      );
      await press(t, find.byType(BackButton));
      final container = ProviderScope.containerOf(
        t.element(key('search')),
        listen: false,
      );
      await container.read(communityProvider.notifier).block('m0', true);
      await t.pumpAndSettle();
      expect(find.byType(EntryCard), findsNothing);
      expect(find.textContaining('ردّ مطابق من'), findsNothing);
      expect(find.textContaining('مطابقة لبحثك'), findsOneWidget);
    },
  );

  for (final width in [320.0, 1280.0]) {
    testWidgets('Sort and filter are independent at $width', (t) async {
      await launch(t, width, scale: width == 320 ? 1.35 : 1);
      await press(t, find.byTooltip('تصفية النقاشات'));
      await press(t, find.text('الحكايات'));
      expect(
        t.widget<EntryCard>(find.byType(EntryCard).first).post.kind,
        'story',
      );
      await press(t, find.byTooltip('ترتيب النقاشات'));
      expect(find.text('الأكثر فائدة'), findsNothing);
      await press(t, find.text('آخر نشاط'));
      expect(t.widget<EntryCard>(find.byType(EntryCard).first).post.id, 't1');
      expect(find.text('الحكايات'), findsOneWidget);
      await press(t, find.byTooltip('تصفية النقاشات'));
      await press(t, find.text('أسئلة بلا ردود'));
      expect(find.byType(EntryCard), findsNothing);
      await press(t, find.text('عرض الكل'));
      expect(find.text('آخر نشاط'), findsOneWidget);
      // Restoring all discussions brings the daily card back. At large text
      // sizes the first lazy list row is built only after a short scroll.
      await t.scrollUntilVisible(
        key('t0'),
        240,
        scrollable: find
            .descendant(
              of: find.byType(DiscussionFeed),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
      expect(t.widget<EntryCard>(key('t0')).post.kind, 'ask');
    });
  }
}
