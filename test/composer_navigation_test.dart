import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/compose.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/ghareeb_app.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  const writing = 'لسّه بفكّر في أول خطوة.';
  final body = key('post-body');
  final confirm = find.text('عندك تعديلات مش محفوظة');

  testWidgets('Immediate Back protects text entered before the next frame', (
    t,
  ) async {
    final db = await launch(t, 390);
    await press(t, key('create'));
    await t.enterText(body, writing);
    // Deliberately no pump between editing and requesting Back.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(confirm, findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(confirm, findsNothing);
    expect(t.widget<TextField>(body).controller!.text, writing);
    expect(db.prefs.containsKey('ghareeb.drafts.v1.me'), isFalse);
  });

  testWidgets('Escape backs out of preview, then asks before discarding', (
    t,
  ) async {
    final db = await launch(t, 1280);
    await press(t, key('create'));
    await t.enterText(body, writing);
    await press(t, key('compose-preview'));
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(key('post-preview'), findsNothing);
    expect(t.widget<TextField>(body).controller!.text, writing);
    await t.showKeyboard(body);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(confirm, findsOneWidget);
    await press(t, find.text('تجاهل التعديلات'));
    expect(body, findsNothing);
    expect(db.prefs.containsKey('ghareeb.drafts.v1.me'), isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('Repeated open and close cannot stack editors or pop a thread', (
    t,
  ) async {
    await launch(t, 390);
    await press(t, key('discussion-link-t0'));
    final context = t.element(key('reply'));
    final first = compose(context);
    final second = compose(context);
    await t.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('post-body'), skipOffstage: false),
      findsOneWidget,
    );
    final icon = find.descendant(
      of: find.byType(Dialog),
      matching: find.widgetWithIcon(IconButton, Icons.close_rounded),
    );
    final close = t.widget<IconButton>(icon).onPressed!;
    close();
    close();
    await t.pumpAndSettle();
    expect(await first, isFalse);
    expect(await second, isFalse);
    expect(find.byType(ThreadPage), findsOneWidget);
    expect(body, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('A double confirmation tap leaves the edited reply intact', (
    t,
  ) async {
    await launch(t, 390);
    await press(t, key('quick-reply-t0'));
    await t.enterText(body, writing);
    await press(t, find.byTooltip('إغلاق'));
    final keep = t
        .widget<TextButton>(find.widgetWithText(TextButton, 'كمّل الكتابة'))
        .onPressed!;
    keep();
    keep();
    await t.pumpAndSettle();
    expect(confirm, findsNothing);
    expect(t.widget<TextField>(body).controller!.text, writing);
    expect(t.takeException(), isNull);
  });

  testWidgets('A different session cannot display or publish the old text', (
    t,
  ) async {
    final db = await launch(t, 390);
    final before = (await db.load())['posts'];
    final scope = ProviderScope.containerOf(
      t.element(find.byType(GhareebApp)),
      listen: false,
    );
    await press(t, key('create'));
    await t.enterText(body, writing);
    await t.pumpAndSettle();
    final stalePublish = t.widget<FilledButton>(key('publish')).onPressed!;
    scope.updateOverrides([
      repositoryProvider.overrideWithValue(DemoRepository(db.prefs)),
      localStoreProvider.overrideWithValue(db.prefs),
    ]);
    await scope.read(communityProvider.future);
    stalePublish();
    await t.pumpAndSettle();
    expect(body, findsNothing);
    expect(find.text(writing), findsNothing);
    expect((await db.load())['posts'], before);
    expect(db.prefs.containsKey('ghareeb.drafts.v1.me'), isFalse);
    await press(t, find.text('إغلاق'));
    expect(key('create'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
