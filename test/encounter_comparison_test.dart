import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/identity/avatar.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press, launch;

ProviderContainer scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('create')), listen: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  for (final (size, scale, dark) in const [
    (Size(390, 844), 1.0, false),
    (Size(1280, 900), 1.0, false),
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, true),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    Future<void> start(WidgetTester t) async {
      await mountReview(t, size, scale, dark);
      await t.enterText(key('birth'), '15041995');
      await press(t, key('enter'));
    }

    testWidgets('Compare, choose another voice and answer directly at $variant', (
      t,
    ) async {
      await start(t);
      final container = scope(t);
      final first = container.read(communityProvider).requireValue;
      final other = first.entries['t0-r0']!;
      await press(t, key('encounter-open'));
      await press(t, key('encounter-compare'));
      expect(find.byType(PersonaAvatar), findsNothing);
      for (final person in first.members.values) {
        expect(find.textContaining(person.name), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp(RegExp.escape(person.name))),
          findsNothing,
        );
      }
      expect(find.text(first.entries['t0-r1']!.body), findsOneWidget);
      expect(find.text(other.body), findsOneWidget);
      expect(find.text(first.entries['t0-r2']!.body), findsNothing);
      expect(key('comparison-next'), findsNothing);
      await saveReview(t, 'compare-$variant');
      await press(t, key('comparison-pick-2'));
      expect(t.widget<Text>(key('encounter-response')).data, other.body);
      await press(t, key('encounter-next'));
      expect(
        t.widget<Text>(key('encounter-response')).data,
        first.entries['t1-r1']!.body,
      );
      await press(t, key('encounter-previous'));
      await press(t, key('encounter-reply'));
      expect(key('anonymous-reply-notice'), findsOneWidget);
      await press(t, key('reply-context-toggle'));
      expect(t.widget<Text>(key('reply-context-text')).data, other.body);
      const sample =
          'فكرة إنك تجرّب مع اللي هيستخدم التصميم عجبتني. إيه أول حاجة غيّرتها بعد ما الشيف قرأ المنيو؟';
      await t.enterText(key('post-body'), sample);
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      expect(find.byType(PersonaAvatar), findsNothing);
      await saveReview(t, 'direct-reply-$variant');
      await press(t, key('publish'));
      expect(key('encounter-reader'), findsOneWidget);
      expect(key('encounter-sent'), findsOneWidget);
      final board = container.read(communityProvider).requireValue;
      final sent = board.entries.values.singleWhere((e) => e.body == sample);
      expect(sent.authorId, board.me!.id);
      expect(sent.parent, other.parent);
      expect(sent.replyTo, other.id);
      expect(key('encounter-followup'), findsNothing);
      await press(t, key('encounter-close'));
      expect(key('encounter-sent'), findsNothing);
      await press(t, find.text('شخصيتي'));
      await press(t, key('profile-encounters'));
      expect(find.text(sample), findsOneWidget);
      await press(t, key('withdraw-${sent.id}'));
      await press(t, key('confirm-withdraw'));
      expect(
        container
            .read(communityProvider)
            .requireValue
            .entries
            .containsKey(sent.id),
        isFalse,
      );
      expect(find.text(sample), findsNothing);
      expect(t.takeException(), isNull);
    });
    testWidgets('Compare the same two people again, in order at $variant', (
      t,
    ) async {
      await start(t);
      final board = scope(t).read(communityProvider).requireValue;
      await press(t, key('encounter-open'));
      await press(t, key('encounter-compare'));
      await press(t, key('comparison-shared'));
      expect(key('comparison-shared'), findsNothing);
      expect(key('comparison-next'), findsNothing);
      expect(find.byType(PersonaAvatar), findsNothing);
      for (final person in board.members.values) {
        expect(find.textContaining(person.name), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp(RegExp.escape(person.name))),
          findsNothing,
        );
      }
      expect(
        t.widget<Text>(key('comparison-body-1')).data,
        board.entries['t7-r1']!.body,
      );
      expect(
        t.widget<Text>(key('comparison-body-2')).data,
        board.entries['t7-r0']!.body,
      );
      expect(find.text(board.entries['t0-r0']!.body), findsNothing);
      await saveReview(t, 'compare-shared-$variant');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(
        t.widget<Text>(key('comparison-body-1')).data,
        board.entries['t0-r1']!.body,
      );
      await press(t, key('comparison-shared'));
      await press(t, key('comparison-back'));
      await press(t, key('comparison-shared'));
      final pick = dark ? 1 : 2;
      await press(t, key('comparison-pick-$pick'));
      expect(
        t.widget<Text>(key('encounter-response')).data,
        board.entries[dark ? 't7-r1' : 't7-r0']!.body,
      );
      expect(find.byType(PersonaAvatar), findsNothing);
      expect(t.takeException(), isNull);
    });
    testWidgets('Read later turns from the same two people at $variant', (
      t,
    ) async {
      await start(t);
      final board = scope(t).read(communityProvider).requireValue;
      await press(t, key('explore-open'));
      await press(t, key('explore-dialogue'));
      expect(find.text(board.entries['t7-r0']!.body), findsOneWidget);
      expect(find.text(board.entries['t7-r2']!.body), findsOneWidget);
      final next = board.entries['t7-r5']!.body;
      expect(find.text(next), findsNothing);
      await press(t, key('encounter-continue'));
      expect(find.text(next), findsOneWidget);
      await Scrollable.ensureVisible(
        t.element(key('encounter-followup')),
        alignment: .48,
      );
      await t.pumpAndSettle();
      expect(find.byType(PersonaAvatar), findsNothing);
      await saveReview(t, 'dialogue-$variant');
      await press(t, key('encounter-continue'));
      expect(find.text(next), findsNothing);
      await press(t, key('encounter-close'));
      expect(key('explore-dialogue'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets(
    'A revoked second context cannot be swapped or reopened by a stale action',
    (t) async {
      await launch(t, 320, scale: 2);
      final container = scope(t);
      final controller = container.read(communityProvider.notifier);
      await press(t, key('encounter-open'));
      await press(t, key('encounter-compare'));
      await press(t, key('comparison-shared'));
      final pick = t.widget<TextButton>(key('comparison-pick-1')).onPressed!;
      await controller.block('m3', true);
      await t.pumpAndSettle();
      expect(key('comparison-unavailable'), findsOneWidget);
      expect(key('comparison-body-1'), findsNothing);
      await controller.block('m3', false);
      await t.pumpAndSettle();
      pick();
      await t.pumpAndSettle();
      expect(key('comparison-unavailable'), findsOneWidget);
      await press(t, key('comparison-back'));
      expect(key('encounter-response'), findsOneWidget);
    },
  );

  testWidgets('Revocation never swaps in a different speaker at 200%', (
    t,
  ) async {
    await launch(t, 320, scale: 2);
    final container = scope(t);
    final controller = container.read(communityProvider.notifier);
    final board = container.read(communityProvider).requireValue;
    await press(t, key('encounter-open'));
    await press(t, key('encounter-compare'));
    final pick = t.widget<TextButton>(key('comparison-pick-2')).onPressed!;
    await controller.block('m0', true);
    await t.pumpAndSettle();
    expect(key('comparison-unavailable'), findsOneWidget);
    expect(find.text(board.entries['t0-r0']!.body), findsNothing);
    await controller.block('m0', false);
    await t.pumpAndSettle();
    pick();
    await t.pumpAndSettle();
    expect(key('comparison-unavailable'), findsOneWidget);
    await press(t, key('comparison-back'));
    expect(find.text(board.entries['t0-r1']!.body), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
