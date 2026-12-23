import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/following.dart';
import 'package:ghareeb/community/navigation.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets('Community follows, returns and resets explicitly at $width', (
      t,
    ) async {
      await launch(t, width, scale: width == 320 ? 2 : 1);
      final scope = ProviderScope.containerOf(
        t.element(key('create')),
        listen: false,
      );
      await scope.read(followedProvider.notifier).save({'life'});
      await press(t, find.byTooltip('خيارات المشاركة').first);
      await press(t, key('post-community-t0'));
      expect(scope.read(navigationProvider).topic, 'work');
      final action = key('community-follow-work');
      expect(key('community-name-work'), findsOneWidget);
      expect(t.getSize(action).shortestSide, greaterThanOrEqualTo(48));
      await press(t, action);
      expect(scope.read(followedProvider), {'life', 'work'});
      expect(find.text('بتتابعه'), findsOneWidget);
      await press(t, find.text('المحفوظات'));
      await press(t, find.text('الرئيسية'));
      expect(key('community-name-work'), findsOneWidget);
      await press(t, action);
      expect(scope.read(followedProvider), {'life'});
      await press(t, find.text('الرئيسية'));
      expect(key('community-name-work'), findsNothing);
      expect(key('highlight-m1'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Community totals use visible data and hide during search', (
    t,
  ) async {
    await launch(t, 1280);
    final scope = ProviderScope.containerOf(
      t.element(key('create')),
      listen: false,
    );
    scope.read(navigationProvider.notifier).showFeed(topic: 'work');
    await t.pumpAndSettle();
    final counts = key('community-counts-work');
    String readCounts() => t
        .widgetList<Text>(
          find.descendant(of: counts, matching: find.byType(Text)),
        )
        .map((t) => t.textSpan!.toPlainText())
        .join('/');
    final before = readCounts();
    await scope.read(communityProvider.notifier).block('m1', true);
    await t.pumpAndSettle();
    expect(readCounts(), isNot(before));
    await t.enterText(key('search'), 'مش موجود');
    await t.pumpAndSettle();
    expect(counts, findsNothing);
    await press(t, find.byTooltip('إغلاق البحث'));
    expect(counts, findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Feed keeps the reading position across tabs and saved searches',
    (t) async {
      await launch(t, 390);
      await press(t, key('replies-toggle-t0'));
      final expanded = key('inline-replies-t0');
      final before = t.getTopLeft(expanded);
      await press(t, find.text('المحفوظات'));
      await press(t, find.byTooltip('بحث'));
      await t.enterText(key('search'), 'تجربة');
      await t.pumpAndSettle();
      await press(t, find.byTooltip('إغلاق البحث'));
      await press(t, find.text('شخصيتي'));
      await press(t, find.text('الرئيسية'));
      expect(t.getTopLeft(expanded), before);
      await press(t, find.text('الرئيسية'));
      expect(expanded, findsNothing);
      expect(key('highlight-m1').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
