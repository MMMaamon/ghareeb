import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/coffee/cafe_room.dart';
import 'package:ghareeb/coffee/cafe_session.dart';
import 'package:ghareeb/coffee/coffee.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:ghareeb/translation/phrases.dart';

import 'widget_helpers.dart';

Future<DemoRepository> _enter(WidgetTester t, {double width = 390}) async {
  final db = await launch(t, width);
  await press(t, key('coffee-open'));
  await press(t, key('coffee-consent'));
  await press(t, key('coffee-join'));
  return db;
}

ProviderContainer _scope(WidgetTester t) => ProviderScope.containerOf(
  t.element(find.byType(GhareebApp)),
  listen: false,
);

CafeController _controller(WidgetTester t) {
  final room = t.widget<CafeRoom>(find.byType(CafeRoom));
  return _scope(t).read(cafeSession(room.translation.seat).notifier);
}

void main() {
  if (!coffeeEnabled) return;
  TestWidgetsFlutterBinding.ensureInitialized();
  late Messages english;
  setUpAll(() async {
    await loadFonts();
    await PhraseBook.load();
    english = await const MessageDelegate().load(AppLanguage.english.locale);
  });

  final own = key('coffee-text-own');
  final draft = key('translate-draft-coffee');
  final apply = key('translation-apply');
  final output = key('translation-text');

  testWidgets(
    'Reader follows the visible conversation and skips drafts and reports',
    (t) async {
      await _enter(t);
      final controller = _controller(t);
      final session = t.widget<CafeRoom>(find.byType(CafeRoom)).session;
      final topic = session.topic;
      String shown() => t.widget<SelectableText>(output).data!;

      await t.enterText(own, 'مرحبا');
      await press(t, key('coffee-add-own'));
      await press(t, key('coffee-reply-m3'));
      await t.enterText(key('coffee-text-m3'), 'شكرا');
      await t.pumpAndSettle();
      await press(t, key('translate-coffee-question-${topic.id}'));
      expect(shown(), english.format(topic.sourceQuestion));
      expect(key('translate-external'), findsNothing);
      await press(t, key('translation-next'));
      expect(shown(), 'Hello');
      await press(t, key('translation-next'));
      expect(shown(), english.format(topic.sourceReplies['m3']!));
      await press(t, key('translation-next'));
      expect(shown(), english.format(topic.sourceReplies['m0']!));
      controller.report(session.key('m3'), 'test');
      await t.pumpAndSettle();
      await press(t, key('translation-previous'));
      expect(shown(), 'Hello');
      await press(t, key('translation-close'));
      expect(key('translate-coffee-post-m3'), findsNothing);
      expect(key('translate-coffee-message-own'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Apply and undo sync the current local draft without sending', (
    t,
  ) async {
    final db = await _enter(t, width: 320);
    final controller = _controller(t);
    final before = {for (final k in db.prefs.getKeys()) k: db.prefs.get(k)};
    await t.enterText(own, 'مرحبا');
    await t.pumpAndSettle();
    await press(t, draft);
    expect(key('translate-external'), findsNothing);
    await press(t, apply);
    expect(controller.draft, 'Hello');
    expect(t.widget<TextField>(own).controller!.text, 'Hello');
    expect(t.widget<TextField>(own).textDirection, TextDirection.ltr);
    expect(key('coffee-edit-own'), findsNothing);
    await press(t, key('translation-undo-coffee'));
    expect(controller.draft, 'مرحبا');
    expect(t.widget<TextField>(own).textDirection, TextDirection.rtl);
    expect({for (final k in db.prefs.getKeys()) k: db.prefs.get(k)}, before);
    await press(t, key('coffee-add-own'));
    expect(key('coffee-edit-own'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('A phrase can be previewed and discarded in an empty reply', (
    t,
  ) async {
    await _enter(t);
    await press(t, key('coffee-reply-m3'));
    final controller = _controller(t);
    await press(t, draft);
    await press(t, key('phrase-result-0'));
    expect(apply, findsOneWidget);
    expect(controller.draft, isEmpty);
    await press(t, key('translation-close'));
    expect(controller.draft, isEmpty);
    expect(key('coffee-edit-m3'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('An inserted phrase can be undone until the first manual edit', (
    t,
  ) async {
    await _enter(t);
    final controller = _controller(t);
    final undo = key('translation-undo-coffee');
    Future<void> insert() async {
      await press(t, draft);
      await press(t, key('phrase-result-0'));
      await press(t, apply);
      expect(controller.draft, 'Hello');
      expect(key('coffee-edit-own'), findsNothing);
    }

    await insert();
    await press(t, undo);
    expect(controller.draft, isEmpty);
    await insert();
    await t.enterText(own, 'Hello again');
    await t.pumpAndSettle();
    expect(undo, findsNothing);
    expect(controller.draft, 'Hello again');
    expect(key('coffee-edit-own'), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final editing in [false, true]) {
    testWidgets(
      'Changing seats revokes the open ${editing ? "draft" : "reader"}',
      (t) async {
        final db = await _enter(t);
        final scope = _scope(t);
        await t.enterText(own, 'مرحبا');
        await t.pumpAndSettle();
        await press(t, editing ? draft : key('translate-coffee-post-m3'));
        expect(output, findsOneWidget);
        scope.updateOverrides([
          repositoryProvider.overrideWithValue(DemoRepository(db.prefs)),
          localStoreProvider.overrideWithValue(db.prefs),
        ]);
        await scope.read(communityProvider.future);
        await t.pumpAndSettle();
        expect(output, findsNothing);
        expect(apply, findsNothing);
        expect(own, findsNothing);
        expect(find.text('مرحبا'), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }
}
