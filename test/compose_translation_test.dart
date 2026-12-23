import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/translation/phrases.dart';

import 'widget_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadFonts();
    await PhraseBook.load();
  });

  final body = key('post-body');
  final translate = key('translate-draft');
  final apply = key('translation-apply');
  final undo = key('translation-undo');
  const greeting = 'مرحبا';
  TextEditingController editor(WidgetTester t) =>
      t.widget<TextField>(body).controller!;

  for (final (entry, width, scale) in [
    ('create', 320.0, 2.0),
    ('quick-reply-t0', 1280.0, 1.0),
  ]) {
    testWidgets('Translation stays editable and reversible in $entry', (
      t,
    ) async {
      final db = await launch(t, width, scale: scale);
      await press(t, key(entry));
      final prefs = {for (final k in db.prefs.getKeys()) k: db.prefs.get(k)};
      expect(t.widget<IconButton>(translate).onPressed, isNull);
      await t.enterText(body, greeting);
      await t.pumpAndSettle();
      expect(t.getSize(translate).shortestSide, greaterThanOrEqualTo(44));
      await press(t, translate);
      expect(apply, findsOneWidget);
      expect(key('translate-external'), findsNothing);
      await press(t, key('translation-close'));
      expect(editor(t).text, greeting);
      expect(undo, findsNothing);

      await press(t, translate);
      await press(t, apply);
      expect(editor(t).text, 'Hello');
      expect(t.widget<TextField>(body).textDirection, TextDirection.ltr);
      await press(t, undo);
      expect(editor(t).text, greeting);
      expect(t.widget<TextField>(body).textDirection, TextDirection.rtl);

      await press(t, translate);
      await press(t, apply);
      final staleUndo = t.widget<IconButton>(undo).onPressed!;
      await t.enterText(body, 'Hello again');
      staleUndo();
      await t.pumpAndSettle();
      expect(editor(t).text, 'Hello again');
      expect(undo, findsNothing);
      expect({for (final k in db.prefs.getKeys()) k: db.prefs.get(k)}, prefs);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('A late result cannot replace a newer edit', (t) async {
    await launch(t, 390);
    await press(t, key('create'));
    await t.enterText(body, greeting);
    await t.pumpAndSettle();
    final controller = editor(t);
    await press(t, translate);
    controller.text = 'newer text';
    await press(t, apply);
    expect(editor(t).text, 'newer text');
    expect(undo, findsNothing);
  });

  testWidgets('Changing sessions removes the draft and its translation', (
    t,
  ) async {
    final db = await launch(t, 390);
    final scope = ProviderScope.containerOf(
      t.element(find.byType(GhareebApp)),
      listen: false,
    );
    await press(t, key('create'));
    await t.enterText(body, greeting);
    await t.pumpAndSettle();
    await press(t, translate);
    expect(apply, findsOneWidget);
    scope.updateOverrides([
      repositoryProvider.overrideWithValue(DemoRepository(db.prefs)),
      localStoreProvider.overrideWithValue(db.prefs),
    ]);
    await scope.read(communityProvider.future);
    await t.pumpAndSettle();
    expect(body, findsNothing);
    expect(apply, findsNothing);
    expect(key('translation-text'), findsNothing);
    expect(find.text(greeting), findsNothing);
    expect(db.prefs.containsKey('ghareeb.drafts.v1.me'), isFalse);
    expect(t.takeException(), isNull);
  });
}
