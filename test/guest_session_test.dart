import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/home.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/privacy/guest_session.dart';
import 'package:ghareeb/privacy/session_mode.dart';
import 'package:ghareeb/privacy/trial_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart' show key, loadFonts, press;

void main() {
  setUpAll(loadFonts);

  Future<TrialStore> start(WidgetTester t) async {
    t.view.physicalSize = const Size(320, 768);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'ghareeb.demo.v2': 'owner-local'});
    await t.pumpWidget(const GuestSession());
    await t.pumpAndSettle();
    expect(find.textContaining('جلسة ضيف'), findsOneWidget);
    expect(key('change-session'), findsNothing);
    await t.enterText(key('birth'), '15041995');
    await press(t, key('enter'));
    final scope = ProviderScope.containerOf(
      t.element(find.byType(Home)),
      listen: false,
    );
    expect(scope.read(sessionControlsProvider)?.trialOnly, isTrue);
    expect(scope.read(temporarySessionProvider), isTrue);
    final trial = scope.read(localStoreProvider) as TrialStore;
    expect(trial.getKeys(), isNotEmpty);
    return trial;
  }

  Future<void> cleared(WidgetTester t, TrialStore store) async {
    await t.pumpAndSettle();
    expect(key('birth'), findsOneWidget);
    expect(key('change-session'), findsNothing);
    expect(find.byType(Home), findsNothing);
    expect(store.getKeys(), isEmpty);
    expect(await store.setString('late', 'x'), isFalse);
    final device = await SharedPreferences.getInstance();
    expect(device.getKeys(), {'ghareeb.demo.v2'});
    expect(device.getString('ghareeb.demo.v2'), 'owner-local');
    await t.pumpWidget(const SizedBox.shrink());
  }

  testWidgets(
    'Idle timeout is renewed by input, then clears the entire guest scope',
    (t) async {
      final store = await start(t);
      await t.pump(const Duration(minutes: 8));
      await press(t, find.text('شخصيتي'));
      expect(key('field-open'), findsNothing);
      await t.pump(const Duration(minutes: 3));
      expect(key('profile-list'), findsOneWidget);
      await t.pump(const Duration(minutes: 8));
      await cleared(t, store);
    },
  );

  testWidgets(
    'A hidden guest tab destroys even the open editor and previous navigator',
    (t) async {
      final store = await start(t);
      await press(t, key('create'));
      await t.enterText(key('post-body'), 'كلمات خاصة بالضيف');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await t.pump();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('كلمات خاصة بالضيف'), findsNothing);
      expect(key('post-body'), findsNothing);
      await cleared(t, store);
    },
  );
}
