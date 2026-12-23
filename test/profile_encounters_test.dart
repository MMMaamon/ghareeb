import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/ghareeb_app.dart';

import 'widget_helpers.dart';

class _Connected extends Fake implements CommunityRepository {
  _Connected(this.board);
  final Json board;

  @override
  bool get demo => false;

  @override
  Future<Json> load() async => board;
}

ProviderContainer _session(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(key('create')), listen: false);

void main() {
  setUpAll(loadFonts);
  final link = key('profile-encounters');
  final suggestion = find.text('جرّب تقرأ حكاية وتسأل عن تفصيلة لفتت نظرك.');

  testWidgets('The first reply prompt appears only on the empty replies tab', (
    t,
  ) async {
    await launch(t, 390);
    final scope = _session(t);
    final controller = scope.read(communityProvider.notifier);
    await press(t, find.text('شخصيتي'));
    expect(link, findsNothing);
    expect(suggestion, findsNothing);
    await press(t, key('profile-replies'));
    expect(suggestion, findsOneWidget);
    await press(t, key('profile-start'));
    expect(key('profile-list'), findsNothing);
    await controller.publish('work', 'ask', 'بتبدأوا اليوم إزاي؟');
    final board = scope.read(communityProvider).requireValue;
    final root = board.threads.singleWhere((e) => e.authorId == board.me!.id);
    const ownReply = 'بالنسبة لي ببدأ بكتابة سطرين.';
    await controller.publish('work', 'reply', ownReply, parent: root.id);
    await t.pumpAndSettle();
    await press(t, find.text('شخصيتي'));
    await press(t, key('profile-replies'));
    expect(find.text(ownReply), findsOneWidget);
    expect(link, findsNothing);
    expect(suggestion, findsNothing);
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets(
      'Review opens my reply and follows visibility changes at $width',
      (t) async {
        await launch(t, width, scale: width == 320 ? 2 : 1);
        final scope = _session(t);
        final controller = scope.read(communityProvider.notifier);
        final board = scope.read(communityProvider).requireValue;
        final root = board.entries['t0']!;
        final prompt = board.entries['t0-r0']!;
        const reply = 'إيه أكتر تفصيلة فرقت معاك في التصميم؟';
        await controller.publish(
          'work',
          'reply',
          reply,
          parent: root.id,
          replyTo: prompt.id,
        );
        await t.pumpAndSettle();
        await press(t, find.text('شخصيتي'));
        expect(t.getSize(link).height, greaterThanOrEqualTo(48));
        expect(
          find.descendant(of: link, matching: find.text(prompt.body)),
          findsOneWidget,
        );
        expect(find.text(reply), findsNothing);
        await press(t, link);
        expect(key('encounter-reader'), findsOneWidget);
        expect(key('encounter-block'), findsNothing);
        expect(find.text(reply), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await controller.block(prompt.authorId, true);
        await t.pumpAndSettle();
        expect(find.text(prompt.body), findsNothing);
        expect(
          find.descendant(of: link, matching: find.text(root.body)),
          findsOneWidget,
        );
        await controller.block(root.authorId, true);
        await t.pumpAndSettle();
        expect(link, findsNothing);
        expect(find.text(root.body), findsNothing);
        await controller.block(root.authorId, false);
        await t.pumpAndSettle();
        expect(link, findsOneWidget);
        final restored = scope.read(communityProvider).requireValue;
        await controller.withdraw(
          restored.entries.values.singleWhere((entry) => entry.body == reply),
        );
        await t.pumpAndSettle();
        expect(link, findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'The shortcut stays local even if a connected board has replies',
    (t) async {
      final demo = await launch(t, 390);
      const reply = 'أي خطوة هتبدأ بيها؟';
      await _session(t)
          .read(communityProvider.notifier)
          .publish('work', 'reply', reply, parent: 't0');
      final connected = _Connected(await demo.load());
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(connected),
            localStoreProvider.overrideWithValue(demo.prefs),
          ],
          child: const GhareebApp(),
        ),
      );
      await t.pumpAndSettle();
      await press(t, find.text('شخصيتي'));
      await press(t, key('profile-replies'));
      expect(find.text(reply), findsOneWidget);
      expect(link, findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
