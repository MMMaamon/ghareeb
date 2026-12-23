import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  Future<ProviderContainer> view(
    WidgetTester t, {
    double width = 390,
    double scale = 1,
  }) async {
    await launch(t, width, scale: scale);
    await press(t, key('highlight-m1'));
    return ProviderScope.containerOf(
      t.element(key('highlight-reply')),
      listen: false,
    );
  }

  const text = 'ابدأ بمشروع صغير جنب شغلك وشوف هتتعلم منه إيه.';
  final editor = key('post-body');
  final write = key('highlight-reply');
  final viewer = key('highlights-viewer');

  testWidgets(
    'Rapid taps open one composer, publish once and keep the selected story',
    (t) async {
      final scope = await view(t);
      final before = scope
          .read(communityProvider)
          .requireValue
          .replies['t0']!
          .length;
      final open = t.widget<FilledButton>(write).onPressed!;
      open();
      open();
      await t.pumpAndSettle();
      expect(editor, findsOneWidget);
      await t.enterText(editor, 'رقمي ٠١٠١٢٣٤٥٦٧٨');
      await press(t, key('publish'));
      expect(find.textContaining('احذف أرقام'), findsOneWidget);
      await t.enterText(editor, text);
      await t.pumpAndSettle();
      final publish = t.widget<FilledButton>(key('publish')).onPressed!;
      publish();
      publish();
      await t.pumpAndSettle();
      expect(editor, findsNothing);
      expect(viewer, findsOneWidget);
      expect(find.byType(ThreadPage), findsNothing);
      const status = 'اتضاف ردّك للنقاش على جهازك.';
      expect(find.text(status), findsOneWidget);
      expect(find.bySemanticsLabel(status), findsOneWidget);
      final replies = scope.read(communityProvider).requireValue.replies['t0']!;
      expect(replies, hasLength(before + 1));
      expect(replies.last.body, text);
      expect(key('highlight-latest-${replies.last.id}'), findsOneWidget);
      await press(t, key('highlight-next'));
      expect(key('highlight-sent'), findsNothing);
      expect(key('highlight-latest-${replies.last.id}'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Draft belongs to the root and resumes from feed and viewer', (
    t,
  ) async {
    final scope = await view(t, width: 1280);
    await press(t, write);
    await t.enterText(editor, text);
    await press(t, key('save-draft'));
    expect(scope.read(draftsProvider)['t0']?.body, text);
    expect(find.text('كمّل ردّك'), findsOneWidget);
    await press(t, key('highlight-next'));
    await press(t, write);
    expect(t.widget<TextField>(editor).controller!.text, isEmpty);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(viewer, findsOneWidget);
    await press(t, key('highlight-close'));
    await press(t, key('quick-reply-t0'));
    expect(t.widget<TextField>(editor).controller!.text, text);
    await press(t, find.byTooltip('إغلاق'));
    await press(t, find.text('الرئيسية'));
    await press(t, key('highlight-m1'));
    await press(t, write);
    expect(t.widget<TextField>(editor).controller!.text, text);
    await press(t, key('publish'));
    expect(scope.read(draftsProvider), isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Latest reply opens the exact row, then Escape returns to the strip',
    (t) async {
      final scope = await view(t);
      final last = scope
          .read(communityProvider)
          .requireValue
          .replies['t0']!
          .last;
      await press(t, key('highlight-latest-${last.id}'));
      final page = t.widget<ThreadPage>(find.byType(ThreadPage));
      expect(page.id, 't0');
      expect(page.focusReplyId, last.id);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(key('highlight-m1').hitTestable(), findsOneWidget);
    },
  );

  testWidgets('A stale composer action cannot target the next story', (
    t,
  ) async {
    await view(t);
    final open = t.widget<FilledButton>(write).onPressed!;
    await press(t, key('highlight-next'));
    open();
    await t.pumpAndSettle();
    expect(editor, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Block during editing revokes the target and reply actions', (
    t,
  ) async {
    final scope = await view(t);
    await press(t, write);
    await scope.read(communityProvider.notifier).block('m1', true);
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(key('publish')).onPressed, isNull);
    await press(t, find.byTooltip('إغلاق'));
    expect(write, findsNothing);
    expect(key('highlight-thread'), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final size in [const Size(320, 640), const Size(740, 320)]) {
    testWidgets('Controls stay accessible at double text scale in $size', (
      t,
    ) async {
      await view(t, width: size.width, scale: 2);
      t.view.physicalSize = size;
      await t.pumpAndSettle();
      for (final id in [
        'highlight-thread',
        'highlight-reply',
        'highlight-close',
        'highlight-next',
      ]) {
        expect(key(id).hitTestable(), findsOneWidget, reason: id);
        expect(
          t.getSize(key(id)).shortestSide,
          greaterThanOrEqualTo(48),
          reason: id,
        );
      }
      expect(t.takeException(), isNull);
    });
  }
}
