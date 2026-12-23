import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/explore.dart';
import 'package:ghareeb/community/following.dart';
import 'package:ghareeb/community/navigation.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/topics/topics.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  Future<ProviderContainer> discover(
    WidgetTester t,
    double width, {
    double scale = 1,
  }) async {
    await launch(t, width, scale: scale);
    final open = key('explore-open');
    final scope = ProviderScope.containerOf(t.element(open), listen: false);
    await press(t, open);
    expect(find.byType(ExploreView), findsOneWidget);
    expect(find.text('نقاشات نشطة'), findsOneWidget);
    for (final id in topics.keys) {
      final tile = key('explore-topic-$id');
      expect(tile, findsOneWidget);
      expect(t.getSize(tile).shortestSide, greaterThanOrEqualTo(48));
      expect(Directionality.of(t.element(tile)), TextDirection.rtl);
    }
    return scope;
  }

  for (final width in [390.0, 1280.0]) {
    testWidgets('Explore opens a real thread and returns to search at $width', (
      t,
    ) async {
      final scope = await discover(t, width);
      expect(key('explore-entry-t0').hitTestable(), findsOneWidget);
      await press(t, key('explore-entry-t0'));
      expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't0');
      expect(key('reply'), findsOneWidget);
      await press(t, find.byType(BackButton));
      expect(find.byType(ExploreView), findsOneWidget);
      await press(t, key('explore-search'));
      expect(find.byType(ExploreView), findsNothing);
      expect(scope.read(navigationProvider).current, 0);
      expect(key('search').hitTestable(), findsOneWidget);
      await t.enterText(key('search'), 'منيو شيف');
      await t.pumpAndSettle();
      expect(key('reply-match-t0-r0'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
    testWidgets('Manage in Explore, then open a topic at $width', (t) async {
      final scope = await discover(t, width);
      final work = key('explore-topic-work');
      Finder star() =>
          find.descendant(of: work, matching: find.byIcon(Icons.star_rounded));
      expect(star(), findsNothing);
      await press(t, key('explore-manage'));
      await press(t, key('follow-work'));
      await press(t, key('save-topics'));
      expect(scope.read(followedProvider), {'work'});
      expect(find.byType(ExploreView), findsOneWidget);
      expect(star(), findsOneWidget);
      await press(t, work);
      expect(find.byType(ExploreView), findsNothing);
      expect(scope.read(navigationProvider).topic, 'work');
      expect(
        t.widget<EntryCard>(find.byType(EntryCard).first).post.topic,
        'work',
      );
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'Explore uses the latest visible replies and removes hidden posts and counts',
    (t) async {
      final scope = await discover(t, 1280);
      final controller = scope.read(communityProvider.notifier);
      final board = scope.read(communityProvider).requireValue;
      final root = board.entries['t0']!;
      final title = root.body.split('\n').first;
      final author = board.members[root.authorId]!;
      final work = key('explore-topic-work');
      Finder count(int n) {
        final digits = MaterialLocalizations.of(
          t.element(work),
        ).formatDecimal(n);
        return find.descendant(of: work, matching: find.textContaining(digits));
      }

      final before = board.threads.where((e) => e.topic == 'work').length;
      expect(count(before), findsOneWidget);
      expect(find.text(title), findsOneWidget);
      expect(key('explore-entry-t7'), findsNothing);
      await controller.publish(
        board.entries['t7']!.topic,
        'reply',
        'الفكرة دي عجبتني',
        parent: 't7',
      );
      await t.pumpAndSettle();
      expect(
        t.getCenter(key('explore-entry-t7')).dx,
        greaterThan(t.getCenter(key('explore-entry-t0')).dx),
      );
      expect(find.byKey(const ValueKey('explore-entry-t2')), findsNothing);
      await controller.block(author.id, true);
      await t.pumpAndSettle();
      final after = scope
          .read(communityProvider)
          .requireValue
          .threads
          .where((e) => e.topic == 'work')
          .length;
      expect(after, lessThan(before));
      expect(count(after), findsOneWidget);
      expect(key('explore-entry-t0'), findsNothing);
      expect(find.text(title), findsNothing);
      expect(find.text(author.name), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Narrow Explore supports paging and reaching the last topic at 200% text',
    (t) async {
      final scope = await discover(t, 320, scale: 2);
      final first = key('explore-entry-t0');
      await press(t, key('explore-next'));
      expect(first.hitTestable(), findsNothing);
      expect(key('explore-entry-t1').hitTestable(), findsOneWidget);
      await press(t, key('explore-previous'));
      expect(first.hitTestable(), findsOneWidget);
      await press(t, key('explore-topic-life'));
      expect(scope.read(navigationProvider).topic, 'life');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('More stories skip featured posts, open and follow blocking', (
    t,
  ) async {
    final scope = await discover(t, 390);
    final story = key('explore-more-t3');
    expect(key('explore-more-t0'), findsNothing);
    expect(key('explore-more-t1'), findsNothing);
    expect(key('explore-more-t2'), findsNothing);
    expect(story, findsOneWidget);
    await press(t, story);
    expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't3');
    await press(t, find.byType(BackButton));
    final author = scope
        .read(communityProvider)
        .requireValue
        .entries['t3']!
        .authorId;
    await scope.read(communityProvider.notifier).block(author, true);
    await t.pumpAndSettle();
    expect(story, findsNothing);
    expect(key('explore-entry-t3'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
