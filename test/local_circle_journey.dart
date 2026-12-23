part of 'local_playground_test.dart';

/// Only inspect cards currently built by the feed. Offstage pages may still
/// hold widgets for the same contribution.
List<String> _circleIds(String prefix) {
  final cards = find.byWidgetPredicate((widget) {
    final k = widget.key;
    return k is ValueKey<String> && k.value.startsWith(prefix);
  });
  return [
    for (final element in cards.evaluate())
      (element.widget.key! as ValueKey<String>).value.substring(prefix.length),
  ];
}

Future<void> _circleBack(WidgetTester t) async {
  await t.tap(find.byType(BackButton));
  await t.pumpAndSettle();
}

Future<void> _circleAlign(WidgetTester t, String id) async {
  // Preserve the feed header in the review, including the mask control.
  final filter = t.element(key(id));
  final view = Scrollable.of(filter, axis: Axis.vertical);
  view.position.jumpTo(0);
  await t.pumpAndSettle();
  if (key(id).hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(filter, alignment: .4);
  }
  await t.pumpAndSettle();
}

void _circleJourney() {
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Circle discovery, follow consent and contextual feed $variant',
      (t) async {
        final world = await _start(t, size: size, scale: scale, dark: dark);
        final previous = _session(t);
        final board = previous.board!;
        final before = world.posts.length;
        await _press(t, 'circle-home');
        expect(key('circle-discovery'), findsOneWidget);
        final author = _circleIds('circle-follow-discovery-').single;
        final alias = board.members[author]!.name;
        expect(author, isNot(world.viewer));
        expect(previous.following, isNot(contains(author)));
        final ids = _circleIds('circle-example-');
        expect(ids.length, inInclusiveRange(2, 3));
        final roots = <String>{};
        for (final id in ids) {
          final entry = board.entries[id]!;
          expect(entry.authorId, author);
          expect(roots.add(entry.parent ?? id), isTrue);
        }
        expect(find.textContaining(alias), findsNothing);
        await saveReview(t, 'local-circle-discovery-$variant');
        await _press(t, 'circle-follow-discovery-$author');
        expect(key('circle-confirm'), findsOneWidget);
        expect(world.followsMember(world.viewer, author), isFalse);
        await saveReview(t, 'local-circle-follow-$variant');
        await _press(t, 'circle-confirm');
        expect(world.followsMember(world.viewer, author), isTrue);
        if (key('circle-discovery').evaluate().isNotEmpty) {
          expect(_circleIds('circle-example-'), ids);
          await _circleBack(t);
        }
        expect(_session(t).following, {...previous.following, author});
        // Returning from the shortcut below the first post may leave the
        // tab strip above the built range. Return to the top before choosing.
        if (key('live-following').evaluate().isEmpty) {
          final scrollable = find
              .descendant(
                of: find.byType(RefreshIndicator),
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                ),
              )
              .first;
          t.state<ScrollableState>(scrollable).position.jumpTo(0);
          await t.pumpAndSettle();
        }
        if (t.widget<Semantics>(key('live-following')).properties.selected !=
            true) {
          await _press(t, 'live-following');
        }
        await _circleAlign(t, 'circle-filter-all');
        expect(key('circle-discover'), findsOneWidget);
        expect(_circleIds('circle-item-'), isNotEmpty);
        expect(find.textContaining(alias), findsNothing);
        await saveReview(t, 'local-circle-feed-$variant');
        await _press(t, 'circle-filter-replies');
        await _circleAlign(t, 'circle-filter-replies');
        expect(
          t.widget<ChoiceChip>(key('circle-filter-replies')).selected,
          isTrue,
        );
        final replies = _circleIds('circle-item-');
        expect(replies, isNotEmpty);
        for (final id in replies) {
          final entry = board.entries[id]!;
          expect(entry.parent, isNotNull);
          expect(_session(t).following, contains(entry.authorId));
          expect(board.entries[entry.replyTo ?? entry.parent], isNotNull);
        }
        await saveReview(t, 'local-circle-replies-$variant');
        expect(world.posts, hasLength(before));
        expect(_session(t).board!.myImpacts, board.myImpacts);
        await _finish(t);
      },
    );
  }

  testWidgets(
    'Circle discovery switches people, unmasks only on request and sends one follow notice',
    (t) async {
      final w = await _start(t);
      final viewer = w.viewer;
      final board = _session(t).board!;
      final before = w.follows.length;
      await _press(t, 'live-following');
      await _press(t, 'circle-discover');
      final person = _circleIds('circle-follow-discovery-').single;
      final name = board.members[person]!.name;
      expect(find.textContaining(name), findsNothing);
      await _press(t, 'circle-reveal');
      expect(find.textContaining(name), findsWidgets);
      await _press(t, 'circle-reveal');
      expect(find.textContaining(name), findsNothing);
      await _press(t, 'circle-next');
      expect(_circleIds('circle-follow-discovery-').single, isNot(person));
      await _press(t, 'circle-prev');
      expect(_circleIds('circle-follow-discovery-').single, person);
      expect(w.follows, hasLength(before));
      await _press(t, 'circle-follow-discovery-$person');
      await _press(t, 'circle-confirm');
      expect(w.follows, hasLength(before + 1));
      if (key('circle-discovery').evaluate().isNotEmpty) {
        await _circleBack(t);
      }
      await _switchTo(t, person);
      final notice = _session(t).activity.singleWhere(
        (a) => a['kind'] == 'follow' && a['actor'] == viewer,
      );
      await _press(t, 'live-tab-2');
      await _press(t, 'live-activity-follow');
      expect(key('live-event-${notice["id"]}'), findsOneWidget);
      await _finish(t);
    },
  );

  testWidgets(
    'Circle filters distinguish followed posts from replies and open the exact reply',
    (t) async {
      final w = await _start(t);
      final s = _session(t);
      final board = s.board!;
      await _press(t, 'live-following');
      await _press(t, 'circle-filter-posts');
      final posts = _circleIds('circle-item-');
      expect(posts, isNotEmpty);
      for (final id in posts) {
        final post = board.entries[id]!;
        expect(post.parent, isNull);
        expect(s.following, contains(post.authorId));
      }
      await _press(t, 'circle-filter-replies');
      final replies = _circleIds('circle-item-');
      expect(replies, isNotEmpty);
      expect(posts.toSet().intersection(replies.toSet()), isEmpty);
      final first = board.entries[replies.first]!;
      expect(first.parent, isNotNull);
      expect(first.authorId, isNot(w.viewer));
      await _press(t, 'circle-thread-${first.id}');
      expect(key('live-thread-entry-${first.id}'), findsOneWidget);
      await _press(t, 'live-thread-back');
      expect(
        t.widget<ChoiceChip>(key('circle-filter-replies')).selected,
        isTrue,
      );
      await _press(t, 'circle-filter-all');
      expect(t.widget<ChoiceChip>(key('circle-filter-all')).selected, isTrue);
      await _finish(t);
    },
  );

  testWidgets(
    'Circle person selection scopes the feed, can be masked and never injects a different writer',
    (t) async {
      final world = await _start(t);
      final state = _session(t);
      final board = state.board!;
      final other = world.examples.firstWhere(
        (id) => id != world.viewer && !state.following.contains(id),
      );
      await _scope(t).read(liveProvider.notifier).send('follow', {
        'member': other,
        'enabled': true,
      });
      await t.pumpAndSettle();
      await _press(t, 'live-following');
      expect(key('circle-person'), findsNothing);
      await _press(t, 'live-mask');
      await _press(t, 'circle-person');
      await _press(t, 'circle-person-$other');
      final alias = board.members[other]!.name;
      expect(find.textContaining(alias), findsWidgets);
      final cards = _circleIds('circle-item-');
      expect(cards, isNotEmpty);
      for (final id in cards) {
        expect(board.entries[id]!.authorId, other);
      }
      await _press(t, 'live-mask');
      expect(key('circle-person'), findsNothing);
      expect(find.textContaining(alias), findsNothing);
      final first = _circleIds('circle-item-').first;
      await _press(t, 'circle-more-$first');
      expect(_circleIds('circle-example-').first, first);
      expect(
        find.textContaining(
          board.members[board.entries[first]!.authorId]!.name,
        ),
        findsNothing,
      );
      await _finish(t);
    },
  );

  testWidgets(
    'Circle reaction links anchor a specific story and a different speaker’s reply, revoking a withdrawn anchor',
    (t) async {
      final w = await _start(t);
      final viewer = w.viewer;
      final scope = _scope(t);
      final board = _session(t).board!;
      final story = board.threads.first;
      final reply = board.replies[story.id]!.single;
      expect(story.authorId, isNot(reply.authorId));
      for (final selected in [story, reply]) {
        await _press(t, 'live-impact-${selected.id}');
        await _press(t, 'circle-react-${selected.id}');
        expect(key('circle-discovery'), findsOneWidget);
        final examples = _circleIds('circle-example-');
        expect(examples.first, selected.id);
        for (final id in examples) {
          expect(board.entries[id]!.authorId, selected.authorId);
        }
        expect(
          find.textContaining(board.members[selected.authorId]!.name),
          findsNothing,
        );
        if (selected.id == story.id) {
          await _circleBack(t);
        }
      }
      expect(scope.read(liveProvider).board!.myImpacts, board.myImpacts);
      w.useExample(reply.authorId);
      w.mutate({'op': 'withdraw', 'post': reply.id});
      w.useExample(viewer);
      await scope.read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('circle-unavailable'), findsOneWidget);
      expect(key('circle-example-${reply.id}'), findsNothing);
      expect(key('circle-follow-discovery-${reply.authorId}'), findsNothing);
      expect(w.followsMember(viewer, reply.authorId), isFalse);
      await _finish(t);
    },
  );
  testWidgets(
    'Circle quick follow never targets the host of a reply and respects cancel',
    (t) async {
      final w = await _start(t, size: const Size(390, 844));
      final board = _session(t).board!;
      final post = board.threads.first;
      final entry = board.replies[post.id]!.single;
      final scope = _scope(t);
      final followed = scope.read(liveProvider).following;
      expect(followed, isNot(contains(entry.authorId)));
      final id = 'circle-quick-${entry.id}';
      await _press(t, id);
      expect(
        find.textContaining(board.members[entry.authorId]!.name),
        findsNothing,
      );
      await _press(t, 'circle-cancel');
      expect(scope.read(liveProvider).following, followed);
      await _press(t, id);
      await _press(t, 'circle-confirm');
      expect(scope.read(liveProvider).following, {...followed, entry.authorId});
      expect(key(id), findsNothing);
      final me = w.viewer;
      await _switchTo(t, entry.authorId);
      expect(
        _session(
          t,
        ).activity.where((x) => x['kind'] == 'follow' && x['actor'] == me),
        hasLength(1),
      );
      await _finish(t);
    },
  );
  testWidgets(
    'Circle stale follow consent is revoked with its referenced reply',
    (t) async {
      final w = await _start(t);
      final board = _session(t).board!;
      final viewer = w.viewer;
      final scope = _scope(t);
      final entry = board.replies[board.threads.first.id]!.single;
      await _press(t, 'circle-quick-${entry.id}');
      expect(key('circle-confirm'), findsOneWidget);
      w.useExample(entry.authorId);
      w.mutate({'op': 'withdraw', 'post': entry.id});
      w.useExample(viewer);
      await scope.read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('circle-confirm'), findsNothing);
      expect(find.textContaining(entry.body.split('\n').first), findsNothing);
      await _press(t, 'circle-cancel');
      expect(
        scope.read(liveProvider).following,
        isNot(contains(entry.authorId)),
      );
      await _finish(t);
    },
  );
}
