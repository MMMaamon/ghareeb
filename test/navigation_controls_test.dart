import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/navigation.dart';
import 'package:ghareeb/community/shell_controls.dart';
import 'package:ghareeb/privacy/demo_boundary.dart';
import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('Guest session remains usable beside Back at double text size', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 860);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(const DemoBoundary.trial());
    await t.pumpAndSettle();
    await t.enterText(key('birth'), '15041995');
    await press(t, key('enter'));
    final scope = ProviderScope.containerOf(
      t.element(key('create')),
      listen: false,
    );
    scope.read(navigationProvider.notifier).showFeed(topic: 'work');
    t.platformDispatcher.textScaleFactorTestValue = 2;
    await t.pumpAndSettle();
    for (final target in [
      key('temporary-badge'),
      key('explore-open'),
      key('shell-back'),
    ]) {
      expect(target.hitTestable(), findsOneWidget);
      expect(t.getRect(target).shortestSide, greaterThanOrEqualTo(48));
    }
    await t.tap(key('temporary-badge'));
    await t.pumpAndSettle();
    expect(find.text('تنهي الجلسة المؤقتة؟'), findsOneWidget);
    await press(t, find.text('إلغاء'));
    expect(key('community-name-work'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Dock announces a single selected tab and treats Activity as an action',
    (t) async {
      await launch(t, 390);
      for (final current in [
        CommunityTab.home,
        CommunityTab.saved,
        CommunityTab.profile,
      ]) {
        await press(t, key('dock-${current.name}'));
        for (final tab in [
          CommunityTab.home,
          CommunityTab.saved,
          CommunityTab.profile,
        ]) {
          final node = t.widget<Semantics>(key('dock-${tab.name}')).properties;
          expect(node.label, tab.display.title);
          expect(node.selected, tab == current);
          expect(node.onTap, isNotNull);
        }
        final activity = t.widget<Semantics>(key('dock-activity')).properties;
        expect(activity.selected, isNull);
        expect(activity.label, 'النشاط');
        expect(activity.onTap, isNotNull);
      }
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Desktop marks the followed feed and restores the original tab', (
    t,
  ) async {
    await launch(t, 1280);
    bool active(String name) => t
        .widget<ListTile>(
          find.descendant(
            of: key('rail-$name'),
            matching: find.byType(ListTile),
          ),
        )
        .selected;
    expect(active('home'), isTrue);
    await press(t, find.text('مجتمعاتي'));
    await press(t, key('follow-work'));
    await press(t, key('save-topics'));
    expect(active('following'), isTrue);
    expect(active('home'), isFalse);
    await press(t, key('shell-back'));
    expect(active('home'), isTrue);
    expect(key('rail-following'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('A short desktop rail scrolls to the account action', (t) async {
    await launch(t, 1280);
    t.view.physicalSize = const Size(1280, 325);
    await t.pumpAndSettle();
    final rail = find
        .descendant(of: key('rail-scroller'), matching: find.byType(Scrollable))
        .first;
    final profile = find.byTooltip('فتح شخصيتي');
    await t.scrollUntilVisible(profile, 140, scrollable: rail);
    await t.pumpAndSettle();
    await press(t, profile);
    expect(key('profile-list'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
