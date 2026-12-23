import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/navigation/page_actions.dart';
import 'package:ghareeb/sharing/quick_round.dart';

import 'widget_helpers.dart';

Future<BuildContext> _mount(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Text('root'))),
  );
  return tester.element(find.text('root'));
}

void main() {
  setUpAll(loadFonts);

  testWidgets('A second activation cannot stack a page or pop its parent', (
    t,
  ) async {
    final root = await _mount(t);
    final first = pushPage<String>(
      root,
      (_) => const Scaffold(body: Text('page')),
    );
    final duplicate = pushPage<String>(
      root,
      (_) => const Scaffold(body: Text('duplicate')),
    );
    await t.pumpAndSettle();
    expect(find.text('page'), findsOneWidget);
    expect(find.text('duplicate'), findsNothing);
    expect(await duplicate, isNull);

    final page = t.element(find.text('page'));
    void dismissPage([String? value]) => closePage(page, value);
    final answer = showPageDialog<bool>(
      context: page,
      builder: (_) => const AlertDialog(title: Text('confirm')),
    );
    await t.pumpAndSettle();
    final dialog = t.element(find.text('confirm'));
    dismissPage();
    closePage(dialog, true);
    closePage(dialog, false);
    await t.pumpAndSettle();
    expect(await answer, isTrue);
    expect(find.text('page'), findsOneWidget);
    dismissPage('done');
    dismissPage('again');
    await t.pumpAndSettle();
    expect(await first, 'done');
    expect(find.text('root'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('A completed operation dismisses only its own route', (t) async {
    final root = await _mount(t);
    final saved = showPageDialog<String>(
      context: root,
      builder: (_) => const AlertDialog(title: Text('save')),
    );
    await t.pumpAndSettle();
    final editor = t.element(find.text('save'));
    void completeSave(String value) => finishPage(editor, value);
    final sheet = showPageSheet<int>(
      context: editor,
      builder: (_) => const Text('sheet'),
    );
    await t.pumpAndSettle();
    completeSave('saved');
    await t.pumpAndSettle();
    expect(await saved, 'saved');
    expect(find.text('sheet'), findsOneWidget);
    completeSave('late');
    closePage(t.element(find.text('sheet')), 5);
    await t.pumpAndSettle();
    expect(await sheet, 5);
    expect(find.text('save'), findsNothing);
    finishPage(t.element(find.text('root')));
    closePage(t.element(find.text('root')));
    await t.pumpAndSettle();
    expect(find.text('root'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Rapid double activation starts a single private quick round',
    (t) async {
      await launch(t, 390, join: false);
      final activate = t.widget<OutlinedButton>(key('quick-open')).onPressed!;
      activate();
      activate();
      await t.pumpAndSettle();
      final route = ModalRoute.of<Object?>(t.element(key('quick-exit')))!;
      expect(route.opaque, isTrue);
      expect(route.allowSnapshotting, isFalse);
      expect(route.transitionDuration, Duration.zero);
      await press(t, key('quick-exit'));
      expect(key('quick-open'), findsOneWidget);
      expect(key('quick-exit'), findsNothing);
    },
    skip: !quickRoundEnabled,
  );

  testWidgets('Immediate Back never discards a private note silently', (
    t,
  ) async {
    final repo = await launch(t, 390);
    await press(t, find.text('شخصيتي'));
    await press(t, key('profile-notes'));
    await press(t, find.text('افتح دفتري'));
    const draft = 'فاكر الموقف';
    await t.enterText(key('note-body'), draft);
    // Request Back before the next build reflects the typed text.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('تخرج من غير حفظ الملاحظة؟'), findsOneWidget);
    await press(t, find.text('إلغاء'));
    expect(t.widget<TextField>(key('note-body')).controller!.text, draft);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await press(t, find.text('خروج من غير حفظ'));
    expect(key('profile-notes'), findsOneWidget);
    expect(repo.prefs.get(DemoShelf.notebook.key), isNull);
    expect(t.takeException(), isNull);
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets('Back edits the scenario before exiting at $width', (t) async {
      final repo = await launch(t, width, scale: width == 320 ? 1.35 : 1);
      await press(t, key('scenario-open'));
      await press(t, key('scenario-option-other'));
      const draft = 'هفكّر قبل ما أرد';
      await t.enterText(key('scenario-note'), draft);
      await press(t, key('scenario-preview'));
      expect(key('scenario-confirm'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('scenario-confirm'), findsNothing);
      expect(t.widget<TextField>(key('scenario-note')).controller!.text, draft);
      expect(t.widget<FilledButton>(key('scenario-preview')).enabled, isTrue);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('scenario-note'), findsNothing);
      await press(t, key('scenario-open'));
      expect(t.widget<TextField>(key('scenario-note')).controller!.text, draft);
      await press(t, key('scenario-preview'));
      await press(t, find.byTooltip('إغلاق الموقف'));
      expect(key('scenario-confirm'), findsNothing);
      expect(key('scenario-note'), findsNothing);
      expect(Community.fromJson(await repo.load()).scenario!.mine, isNull);
      expect(t.takeException(), isNull);
    });
  }
}
