import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/pair/pair.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';

import 'widget_helpers.dart';

class _Local implements CommunityRepository {
  _Local(this.demo);
  @override
  final bool demo;

  @override
  Future<Json> load() async => {
    'me': {
      'id': 'me',
      'name': 'اسم خاص',
      'avatar': 1,
      'points': 0,
      'created_at': '2026-01-01T00:00:00Z',
    },
  };

  @override
  Future<void> mutate(String name, Json params) =>
      throw StateError('The pair game must never mutate the community');
}

Future<void> _mount(
  WidgetTester t, {
  bool demo = true,
  double width = 320,
}) async {
  final phone = width < 600;
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, phone ? 640 : 900);
  t.platformDispatcher.textScaleFactorTestValue = phone ? 1.5 : 1;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    ProviderScope(
      overrides: [repositoryProvider.overrideWithValue(_Local(demo))],
      child: MaterialApp(
        theme: ghareebTheme(phone),
        supportedLocales: const [Locale('ar')],
        locale: const Locale('ar'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Scaffold(
          body: Column(children: [Text('صفحة خاصة'), PairButton()]),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _begin(WidgetTester t) async {
  expect(find.text('اسم خاص'), findsNothing);
  expect(find.text('صفحة خاصة'), findsNothing);
  expect(t.widget<FilledButton>(key('pair-start')).onPressed, isNull);
  await press(t, key('pair-consent'));
  await press(t, key('pair-start'));
}

Future<void> _play(WidgetTester t, List<int> picks) async {
  await _begin(t);
  for (final i in picks) {
    expect(find.byType(TextField), findsNothing);
    expect(find.text('تصرّف تاني'), findsNothing);
    expect(key('pair-option-3'), findsNothing);
    expect(key('pair-reveal'), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(t.widget<FilledButton>(key('pair-next')).onPressed, isNull);
    await press(t, key('pair-option-$i'));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    await press(t, key('pair-next'));
  }
}

void main() {
  setUpAll(loadFonts);
  testWidgets('Connected members never see the game', (t) async {
    await _mount(t, demo: false);
    expect(key('pair-open'), findsNothing);
  });
  if (!pairEnabled) {
    testWidgets('The pair opt-out flag hides the demo entry', (t) async {
      await _mount(t);
      expect(key('pair-open'), findsNothing);
    });
    return;
  }

  for (final width in [320.0, 1280.0]) {
    testWidgets(
      'Independent choices, opaque handover and mutual reveal at $width',
      (t) async {
        await _mount(t, width: width);
        await press(t, key('pair-open'));
        await _play(t, [0, 1, 2]);
        expect(find.textContaining('قهوة قريبة'), findsNothing);
        expect(find.textContaining('أحلى لقطة'), findsNothing);
        expect(key('pair-reveal'), findsNothing);
        await press(t, key('pair-handover'));
        await _play(t, [1, 1, 0]);
        expect(find.textContaining('أحلى لقطة'), findsNothing);
        await press(t, key('pair-reveal'));
        expect(find.textContaining('اختلفنا'), findsNWidgets(2));
        expect(find.textContaining('اتفقنا'), findsOneWidget);
        expect(find.textContaining('قهوة قريبة'), findsOneWidget);
        expect(find.textContaining('نقسّم الكمية'), findsOneWidget);
        expect(find.textContaining('أحلى لقطة'), findsOneWidget);
        expect(find.textContaining('اسم خاص'), findsNothing);
        await press(t, key('pair-end'));
        expect(find.textContaining('قهوة قريبة'), findsNothing);
        await press(t, key('pair-return'));
        expect(find.text('صفحة خاصة'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('Back at the handover wipes without exposing the owner', (
    t,
  ) async {
    await _mount(t);
    await press(t, key('pair-open'));
    await _play(t, [1, 2, 0]);
    final route = ModalRoute.of(t.element(key('pair-handover')))!;
    expect(route.popGestureEnabled, isFalse);
    expect(route.allowSnapshotting, isFalse);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(key('pair-handover'), findsNothing);
    expect(key('pair-return'), findsOneWidget);
    expect(find.text('صفحة خاصة'), findsNothing);
  });

  for (final event in ['idle', 'hidden']) {
    testWidgets('$event clears even a partially completed turn', (t) async {
      await _mount(t);
      await press(t, key('pair-open'));
      await _begin(t);
      await press(t, key('pair-option-2'));
      if (event == 'idle') {
        await t.pump(const Duration(minutes: 5));
      } else {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      }
      await t.pumpAndSettle();
      expect(key('pair-next'), findsNothing);
      expect(find.textContaining('قهوة قريبة'), findsNothing);
      expect(key('pair-return'), findsOneWidget);
      await press(t, key('pair-return'));
      await press(t, key('pair-open'));
      expect(t.widget<FilledButton>(key('pair-start')).onPressed, isNull);
    });
  }
}
