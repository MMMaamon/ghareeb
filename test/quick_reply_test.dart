import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  for (final width in [360.0, 390.0, 430.0]) {
    testWidgets('Quick reply shares a single RTL action row at $width', (
      t,
    ) async {
      await launch(t, width);
      final shortcut = key('quick-reply-t0');
      expect(shortcut.hitTestable(), findsOneWidget);
      expect(t.getSize(shortcut).shortestSide, greaterThanOrEqualTo(48));
      expect(Directionality.of(t.element(shortcut)), TextDirection.rtl);
      final center = t.getCenter(shortcut);
      for (final id in [
        'impact-post:t0',
        'discussion-link-t0',
        'bookmark-t0',
      ]) {
        expect(t.getCenter(key(id)).dy, closeTo(center.dy, 1));
      }
      expect(center.dx, greaterThan(t.getCenter(key('bookmark-t0')).dx));
      expect(center.dx, lessThan(t.getCenter(key('discussion-link-t0')).dx));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'Reply validates, posts once and preserves the home scroll position',
    (t) async {
      await launch(t, 390);
      final shortcut = key('quick-reply-t0');
      final scope = ProviderScope.containerOf(
        t.element(shortcut),
        listen: false,
      );
      final before = t.getTopLeft(key('feed-surface-t0'));
      await t.tap(shortcut);
      await t.pumpAndSettle();
      expect(find.text('ردّ على النقاش'), findsOneWidget);
      expect(find.byType(ThreadPage), findsNothing);
      await t.enterText(key('post-body'), 'رقمي ٠١٠١٢٣٤٥٦٧٨');
      await press(t, key('publish'));
      expect(find.textContaining('احذف أرقام'), findsOneWidget);
      const text = 'ابدأ بخطوة صغيرة وجرّب اللي يناسبك.';
      await t.enterText(key('post-body'), text);
      await t.pumpAndSettle();
      final submit = t.widget<FilledButton>(key('publish')).onPressed!;
      submit();
      submit();
      await t.pumpAndSettle();
      expect(find.byType(ThreadPage), findsNothing);
      expect(key('post-body'), findsNothing);
      expect(find.text('اتضاف ردّك للنقاش على جهازك.'), findsOneWidget);
      expect(t.getTopLeft(key('feed-surface-t0')), before);
      final board = scope.read(communityProvider).requireValue;
      final replies = board.replies['t0']!;
      expect(replies.where((e) => e.body == text), hasLength(1));
      expect(replies.last.authorId, board.me!.id);
      expect(
        find.descendant(
          of: key('discussion-link-t0'),
          matching: find.text('الردود  4'),
        ),
        findsOneWidget,
      );
      await press(t, key('discussion-link-t0'));
      expect(find.byType(ThreadPage), findsOneWidget);
      expect(shortcut, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Saved posts reuse the discussion draft and honour cancellation',
    (t) async {
      await launch(t, 1280);
      await press(t, key('bookmark-t0'));
      await press(t, find.text('المحفوظات'));
      final quick = key('quick-reply-t0');
      final scope = ProviderScope.containerOf(t.element(quick), listen: false);
      final open = t.widget<IconButton>(quick).onPressed!;
      open();
      open();
      await t.pumpAndSettle();
      await press(t, find.byTooltip('إغلاق'));
      expect(key('post-body'), findsNothing);
      expect(scope.read(draftsProvider), isEmpty);
      const draft = 'هاجرّب حل تاني وأشاركك النتيجة.';
      await press(t, quick);
      await t.enterText(key('post-body'), draft);
      await t.pumpAndSettle();
      await press(t, key('save-draft'));
      expect(scope.read(draftsProvider)['t0']?.body, draft);
      await press(t, find.text('الرئيسية'));
      await press(t, quick);
      expect(t.widget<TextField>(key('post-body')).controller!.text, draft);
      await press(t, key('publish'));
      expect(scope.read(draftsProvider)['t0'], isNull);
      expect(scope.read(savedProvider), contains('t0'));
      expect(
        scope.read(communityProvider).requireValue.replies['t0']!.last.body,
        draft,
      );
      expect(quick, findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Blocked source vanishes while the editor is open at 200% text', (
    t,
  ) async {
    await launch(t, 320, scale: 2);
    final quick = key('quick-reply-t0');
    final scope = ProviderScope.containerOf(t.element(quick), listen: false);
    final staleTap = t.widget<IconButton>(quick).onPressed!;
    await press(t, quick);
    await scope.read(communityProvider.notifier).block('m1', true);
    await t.pumpAndSettle();
    expect(find.text('المشاركة لم تعد متاحة.'), findsOneWidget);
    expect(t.widget<FilledButton>(key('publish')).onPressed, isNull);
    await press(t, find.byTooltip('إغلاق'));
    expect(quick, findsNothing);
    staleTap();
    await t.pumpAndSettle();
    expect(key('post-body'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
