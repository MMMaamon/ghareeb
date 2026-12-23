import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, launch, press;

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('create')), listen: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  for (final (size, scale, dark) in const [
    (Size(390, 844), 1.0, false),
    (Size(1280, 900), 1.0, false),
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, true),
    (Size(320, 640), 2.0, true),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Follow each voice without revealing identities at $variant', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      await t.enterText(key('birth'), '15041995');
      await press(t, key('enter'));
      final board = _scope(t).read(communityProvider).requireValue;
      Finder message(String id) => find.text(board.entries[id]!.body);
      final first = key('comparison-after-1');
      final second = key('comparison-after-2');
      await press(t, key('encounter-open'));
      await press(t, key('encounter-compare'));
      expect(first, findsOneWidget);
      expect(second, findsNothing);
      expect(message('t0-r2'), findsNothing);
      await press(t, first);
      expect(message('t0-r2'), findsOneWidget);
      expect(second, findsNothing);
      await press(t, first);
      expect(message('t0-r2'), findsNothing);
      await press(t, first);
      await press(t, key('comparison-shared'));
      expect(message('t0-r2'), findsNothing);
      expect(first, findsOneWidget);
      expect(second, findsOneWidget);
      for (final id in ['t7-r2', 't7-r3', 't7-r4', 't7-r5']) {
        expect(message(id), findsNothing);
      }
      await press(t, first);
      expect(message('t7-r3'), findsOneWidget);
      expect(message('t7-r4'), findsOneWidget);
      expect(message('t7-r2'), findsNothing);
      expect(message('t7-r5'), findsNothing);
      await press(t, second);
      expect(message('t7-r2'), findsOneWidget);
      expect(message('t7-r5'), findsOneWidget);
      expect(message('t7-r3'), findsOneWidget);
      expect(message('t7-r4'), findsOneWidget);
      expect(find.byType(PersonaAvatar), findsNothing);
      for (final member in board.members.values) {
        expect(find.textContaining(member.name), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp(RegExp.escape(member.name))),
          findsNothing,
        );
      }
      if (scale < 2) {
        await Scrollable.ensureVisible(
          t.element(message('t7-r3')),
          alignment: size.width < 360 ? .45 : .75,
        );
        await t.pumpAndSettle();
        await saveReview(t, 'compare-after-$variant');
      }
      await press(t, first);
      expect(message('t7-r3'), findsNothing);
      expect(message('t7-r4'), findsNothing);
      expect(message('t7-r2'), findsOneWidget);
      expect(message('t7-r5'), findsOneWidget);
      await press(t, key('comparison-back'));
      expect(message('t0-r1'), findsOneWidget);
      expect(message('t7-r2'), findsNothing);
      expect(message('t7-r5'), findsNothing);
      await press(t, key('comparison-back'));
      await press(t, key('encounter-close'));
      expect(key('comparison-page'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Reloading an older board clears only the missing follow-ups', (
    t,
  ) async {
    final repo = await launch(t, 390);
    final scope = _scope(t);
    final board = scope.read(communityProvider).requireValue;
    await press(t, key('encounter-open'));
    await press(t, key('encounter-compare'));
    await press(t, key('comparison-shared'));
    await press(t, key('comparison-after-1'));
    expect(find.text(board.entries['t7-r4']!.body), findsOneWidget);

    const store = 'ghareeb.demo.v2';
    final saved = jsonDecode(repo.prefs.getString(store)!) as Json;
    const additions = {'t7-r2', 't7-r3', 't7-r4', 't7-r5'};
    (saved['posts'] as List<dynamic>).cast<Json>().removeWhere(
      (row) => additions.contains(row['id']),
    );
    final previous = jsonEncode(saved);
    await repo.prefs.setString(store, previous);
    await scope.read(communityProvider.notifier).refresh();
    await t.pumpAndSettle();
    for (final id in additions) {
      expect(find.text(board.entries[id]!.body), findsNothing);
    }
    for (final position in [1, 2]) {
      expect(key('comparison-after-$position'), findsNothing);
      expect(key('comparison-body-$position'), findsOneWidget);
    }
    expect(repo.prefs.getString(store), previous);
    expect(t.takeException(), isNull);
  });

  for (final target in ['t7', 't7-r1']) {
    testWidgets('Revoking $target erases expanded replies and stale actions', (
      t,
    ) async {
      await launch(t, 320, scale: 2);
      final scope = _scope(t);
      final board = scope.read(communityProvider).requireValue;
      final controller = scope.read(communityProvider.notifier);
      final blockId = board.entries[target]!.authorId;
      await press(t, key('encounter-open'));
      await press(t, key('encounter-compare'));
      await press(t, key('comparison-shared'));
      final toggle = key('comparison-after-1');
      final open = t.widget<TextButton>(toggle).onPressed!;
      await press(t, toggle);
      expect(find.text(board.entries['t7-r4']!.body), findsOneWidget);
      for (final blocked in [true, false]) {
        await controller.block(blockId, blocked);
        await t.pumpAndSettle();
        open();
        await t.pumpAndSettle();
        expect(key('comparison-unavailable'), findsOneWidget);
        expect(toggle, findsNothing);
        for (final id in ['t7-r1', 't7-r3', 't7-r4']) {
          expect(find.text(board.entries[id]!.body), findsNothing);
        }
        expect(t.takeException(), isNull);
      }
      await press(t, key('comparison-back'));
      expect(key('comparison-page'), findsNothing);
    });
  }
}
