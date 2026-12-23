import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/explore.dart';
import 'package:ghareeb/community/feed.dart';
import 'package:ghareeb/community/navigation.dart';

import 'widget_helpers.dart';

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('create')), listen: false);

Future<void> _escape(WidgetTester t) async {
  await t.sendKeyEvent(LogicalKeyboardKey.escape);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  testWidgets(
    'Search follows the active route even after focus leaves the feed',
    (t) async {
      await launch(t, 1280);
      final field = t.widget<TextField>(key('search')).focusNode!;
      Future<void> openWith(LogicalKeyboardKey modifier) async {
        await t.sendKeyDownEvent(modifier);
        await t.sendKeyEvent(LogicalKeyboardKey.keyK);
        await t.sendKeyUpEvent(modifier);
        await t.pumpAndSettle();
      }

      await press(t, key('explore-open'));
      await openWith(LogicalKeyboardKey.controlLeft);
      expect(find.byType(ExploreView), findsOneWidget);
      await _escape(t);
      expect(key('find-topic-work'), findsNothing);

      // The navigator can own focus when a route closes via accessibility.
      FocusScope.of(t.element(key('create'))).unfocus();
      await t.pumpAndSettle();
      await openWith(LogicalKeyboardKey.controlLeft);
      expect(field.hasFocus, isTrue);
      expect(key('find-topic-work'), findsOneWidget);
      await _escape(t);
      await openWith(LogicalKeyboardKey.metaLeft);
      expect(field.hasFocus, isTrue);
      await _escape(t);

      await press(t, find.text('شخصيتي'));
      await openWith(LogicalKeyboardKey.controlLeft);
      expect(_scope(t).read(navigationProvider).tab, CommunityTab.profile);
      expect(key('find-topic-work'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Mouse back from Saved keeps Escape on the active community', (
    t,
  ) async {
    await launch(t, 1363);
    final scope = _scope(t);
    await press(t, find.text('الشغل'));
    expect(key('community-name-work'), findsOneWidget);
    await press(t, find.text('المحفوظات'));
    await press(t, key('shell-back'));
    expect(key('community-name-work'), findsOneWidget);
    await _escape(t);
    expect(scope.read(navigationProvider).atRoot, isTrue);
    expect(key('shell-back'), findsNothing);
  });

  testWidgets(
    'Keyboard search can reopen after closing search or switching tabs',
    (t) async {
      await launch(t, 1280);
      await press(t, find.text('المحفوظات'));
      for (var i = 0; i < 2; i++) {
        await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await t.sendKeyEvent(LogicalKeyboardKey.keyK);
        await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await t.pumpAndSettle();
        expect(t.widget<TextField>(key('search')).focusNode!.hasFocus, isTrue);
        await _escape(t);
        expect(_scope(t).read(navigationProvider).tab, CommunityTab.saved);
        expect(t.widget<TextField>(key('search')).focusNode!.hasFocus, isFalse);
      }
      await _escape(t);
      expect(_scope(t).read(navigationProvider).atRoot, isTrue);
    },
  );

  testWidgets('Typing directly on desktop keeps a visible search on resize', (
    t,
  ) async {
    await launch(t, 1280);
    await t.enterText(key('search'), 'منيو شيف');
    await t.pumpAndSettle();
    t.view.physicalSize = const Size(390, 844);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(key('search')).controller!.text, 'منيو شيف');
    expect(key('reply-match-t0-r0'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(key('search'), findsNothing);
    expect(key('highlight-m1'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Escape dismisses the top route before the community', (t) async {
    await launch(t, 1280);
    final scope = _scope(t);
    scope.read(navigationProvider.notifier).showFeed(topic: 'work');
    await t.pumpAndSettle();
    await press(t, key('explore-open'));
    expect(find.byType(ExploreView), findsOneWidget);
    await _escape(t);
    expect(find.byType(ExploreView), findsNothing);
    expect(key('community-name-work'), findsOneWidget);
    await _escape(t);
    expect(scope.read(navigationProvider).atRoot, isTrue);
    expect(key('shell-back'), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets('One step per Back from search, saved and topic at $width', (
      t,
    ) async {
      await launch(t, width, scale: width == 320 ? 2 : 1);
      final scope = _scope(t);
      await press(t, key('replies-toggle-t0'));
      final position = t.getTopLeft(key('inline-replies-t0'));
      scope.read(navigationProvider.notifier).showFeed(topic: 'work');
      await t.pumpAndSettle();
      await press(t, find.text('المحفوظات'));
      if (width < 880) await press(t, find.byTooltip('بحث'));
      await t.enterText(key('search'), 'شيء');
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(scope.read(navigationProvider).tab, CommunityTab.saved);
      expect(key('shell-back').hitTestable(), findsOneWidget);
      await press(t, key('shell-back'));
      expect(key('community-name-work'), findsOneWidget);
      await press(t, key('shell-back'));
      expect(scope.read(navigationProvider).atRoot, isTrue);
      expect(t.getTopLeft(key('inline-replies-t0')), position);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Escape on profile returns to the previous home feed', (t) async {
    await launch(t, 1280);
    await press(t, find.text('شخصيتي'));
    expect(_scope(t).read(navigationProvider).tab, CommunityTab.profile);
    await _escape(t);
    expect(_scope(t).read(navigationProvider).atRoot, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'A search has its own scroll position and Escape restores reading',
    (t) async {
      await launch(t, 1280);
      Finder stream() => find
          .descendant(
            of: find.byType(DiscussionFeed),
            matching: find.byType(ListView),
          )
          .first;
      final controller = t.widget<ListView>(stream()).controller!;
      controller.jumpTo(514);
      await t.pumpAndSettle();
      final before = controller.offset;
      expect(before, greaterThan(400));
      await t.enterText(key('search'), 'منيو شيف');
      await t.pumpAndSettle();
      expect(controller.offset, 0);
      await _escape(t);
      expect(controller.offset, closeTo(before, 1));
      expect(find.byType(EntryCard), findsWidgets);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Resize keeps disclosure when the desktop rail leaves', (
    t,
  ) async {
    await launch(t, 1280);
    await press(t, key('replies-toggle-t0'));
    for (final width in [990.0, 390.0, 1280.0]) {
      t.view.physicalSize = Size(width, 860);
      await t.pumpAndSettle();
      expect(key('inline-replies-t0'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets(
    'Invalid destinations and repeated actions do not create routes',
    (t) async {
      await launch(t, 390);
      final scope = _scope(t);
      final nav = scope.read(navigationProvider.notifier);
      nav.showFeed(topic: 'unavailable');
      nav.select(CommunityTab.review);
      await t.pumpAndSettle();
      expect(scope.read(navigationProvider).atRoot, isTrue);
      final open = t.widget<IconButton>(key('explore-open')).onPressed!;
      open();
      open();
      await t.pumpAndSettle();
      expect(find.byType(ExploreView, skipOffstage: false), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('highlight-m1'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
