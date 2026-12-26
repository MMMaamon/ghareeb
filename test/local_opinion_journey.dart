part of 'local_playground_test.dart';

String _nestedOpinionPrompt(LiveState state) {
  final board = state.board!;
  final prompt = board.entries.values.singleWhere(
    (e) => e.parent != null && e.body.contains('أعزمه إزاي'),
  );
  expect(board.entries[prompt.parent]!.authorId, isNot(prompt.authorId));
  return prompt.id;
}

Future<void> _opinionBack(WidgetTester t) async {
  await t.tap(find.byType(BackButton));
  await t.pumpAndSettle();
}

/// Seed an invitation without injecting UI state. Switching the active
/// account must fetch the recipient's own snapshot from the repository.
Future<String> _receiveOpinion(WidgetTester t, String id) async {
  final state = _session(t);
  final peer = state.mutual.single;
  await _scope(t).read(liveProvider.notifier).send('inviteOpinion', {
    'member': peer,
    'post': id,
    'enabled': true,
  });
  await t.pumpAndSettle();
  await _switchTo(t, peer);
  final invite = _session(t).opinionInvites.singleWhere(
    (row) => row['actor'] == state.me!.id && row['post'] == id,
  );
  expect(invite['member'], peer);
  return invite['id'] as String;
}

void _opinionJourney() {
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets('Opinion round, mutual invitation and inbox $variant', (
      t,
    ) async {
      final w = await _start(t, size: size, scale: scale, dark: dark);
      final scope = _scope(t);
      final before = _session(t);
      final viewer = w.viewer;
      final recipient = before.mutual.single;
      final board = before.board!;
      final id = _nestedOpinionPrompt(before);
      final source = board.entries[id]!;
      final count = w.posts.length;
      final direct = board.entries.values
          .where((e) => e.replyTo == id && e.authorId != source.authorId)
          .toList();
      expect(direct.map((e) => e.authorId).toSet(), hasLength(2));
      final followUp = board.entries.values.singleWhere(
        (e) =>
            e.authorId == source.authorId &&
            direct.any((answer) => answer.id == e.replyTo),
      );
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'opinion-home');
      expect(key('opinion-hub'), findsOneWidget);
      expect(key('opinion-open-$id'), findsOneWidget);
      await saveReview(t, 'local-opinion-hub-$variant');
      await _press(t, 'opinion-open-$id');
      expect(key('opinion-round'), findsOneWidget);
      expect(key('opinion-source-$id'), findsOneWidget);
      expect(key('opinion-source-${source.parent}'), findsNothing);
      for (final answer in direct) {
        expect(key('opinion-answer-${answer.id}'), findsOneWidget);
      }
      expect(key('opinion-return-${followUp.id}'), findsOneWidget);
      expect(key('opinion-answer-${followUp.id}'), findsNothing);
      expect(
        find.textContaining(board.members[source.authorId]!.name),
        findsNothing,
      );
      if (size.width < 500) {
        await Scrollable.ensureVisible(
          t.element(key('opinion-answer-${followUp.replyTo}')),
          alignment: .24,
        );
        await t.pumpAndSettle();
      }
      await saveReview(t, 'local-opinion-round-$variant');
      await _press(t, 'opinion-invite');
      expect(key('opinion-picker'), findsOneWidget);
      for (final member in board.members.keys.where((m) => m != recipient)) {
        expect(key('opinion-recipient-$member'), findsNothing);
      }
      await _press(t, 'opinion-recipient-$recipient');
      expect(scope.read(liveProvider).opinionInvites, isEmpty);
      await saveReview(t, 'local-opinion-invite-$variant');
      await _press(t, 'opinion-send');
      expect(key('opinion-picker'), findsNothing);
      expect(key('opinion-round'), findsOneWidget);
      final sent = scope.read(liveProvider).opinionInvites.single;
      expect(sent['actor'], viewer);
      expect(sent['member'], recipient);
      expect(sent['post'], id);
      expect(scope.read(liveProvider).board!.myImpacts, board.myImpacts);
      await _opinionBack(t);
      await _opinionBack(t);
      await _switchTo(t, recipient);
      final received = _session(t).opinionInvites.single;
      expect(received['id'], sent['id']);
      expect(received['post'], id);
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'opinion-home');
      await _press(t, 'opinion-tab-inbox');
      final incoming = 'opinion-incoming-${received["id"]}';
      expect(key(incoming), findsOneWidget);
      await saveReview(t, 'local-opinion-inbox-$variant');
      await _press(t, incoming);
      expect(key('opinion-source-$id'), findsOneWidget);
      expect(w.posts, hasLength(count));
      await _finish(t);
    });
  }

  testWidgets(
    'Opinion activity opens the nested prompt and posts a public response to its author',
    (t) async {
      final world = await _start(t);
      final viewer = world.viewer;
      final id = _nestedOpinionPrompt(_session(t));
      final count = world.posts.length;
      await _receiveOpinion(t, id);
      final scope = _scope(t);
      final received = _session(t);
      final source = received.board!.entries[id]!;
      final notice = received.activity.singleWhere(
        (e) => e['kind'] == 'opinion' && e['post'] == id,
      );
      expect(notice['actor'], viewer);
      await _press(t, 'live-tab-2');
      await _press(t, 'live-activity-opinion');
      await _press(t, 'live-event-${notice["id"]}');
      expect(key('opinion-source-$id'), findsOneWidget);
      expect(key('opinion-add'), findsOneWidget);
      const answer =
          'هقوله إننا موجودين كل خميس ولو قدر يعدّي خمس دقايق هنفرح بيه.';
      await _press(t, 'opinion-add');
      await t.ensureVisible(key('live-body'));
      await t.enterText(key('live-body'), answer);
      await t.pumpAndSettle();
      await _press(t, 'live-review');
      expect(world.posts, hasLength(count));
      await _press(t, 'live-publish');
      final board = scope.read(liveProvider).board!;
      final response = board.entries.values.singleWhere(
        (e) => e.body == answer,
      );
      expect(response.authorId, received.me!.id);
      expect(response.replyTo, id);
      expect(response.parent, source.parent);
      expect(world.posts, hasLength(count + 1));
      expect(board.myImpacts, received.board!.myImpacts);
      await _finish(t);
    },
  );

  testWidgets(
    'Opinion dismissal is silent and does not change the public discussion',
    (t) async {
      final w = await _start(t);
      final sender = w.viewer;
      final id = _nestedOpinionPrompt(_session(t));
      final count = w.posts.length;
      final invitation = await _receiveOpinion(t, id);
      final scope = _scope(t);
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'opinion-home');
      await _press(t, 'opinion-tab-inbox');
      await _press(t, 'opinion-dismiss-$invitation');
      expect(key('opinion-incoming-$invitation'), findsNothing);
      final state = scope.read(liveProvider);
      expect(state.opinionInvites.any((r) => r['id'] == invitation), isFalse);
      expect(
        state.activity.any((a) => a['kind'] == 'opinion' && a['post'] == id),
        isFalse,
      );
      await _opinionBack(t);
      await _switchTo(t, sender);
      expect(_session(t).opinionInvites.single['id'], invitation);
      expect(_session(t).activity.any((e) => e['kind'] == 'opinion'), isFalse);
      expect(w.posts, hasLength(count));
      await _finish(t);
    },
  );

  testWidgets(
    'Opinion shortcut does not react and a withdrawn reply cannot fall back to its host',
    (t) async {
      final w = await _start(t);
      final viewer = w.viewer;
      final scope = _scope(t);
      final board = _session(t).board!;
      final root = board.threads.first;
      final reply = board.replies[root.id]!.single;
      for (final entry in [root, reply]) {
        if (entry.id == reply.id) await _press(t, 'live-open-${root.id}');
        await _press(t, 'live-impact-${entry.id}');
        await _press(t, 'react-more81-${entry.id}');
        await _press(t, 'opinion-react-${entry.id}');
        expect(key('opinion-round'), findsOneWidget);
        expect(key('opinion-source-${entry.id}'), findsOneWidget);
        expect(scope.read(liveProvider).board!.myImpacts, board.myImpacts);
        if (entry.id == root.id) {
          expect(key('opinion-answer-${reply.id}'), findsOneWidget);
          await _opinionBack(t);
        }
      }
      w.useExample(reply.authorId);
      w.mutate({'op': 'withdraw', 'post': reply.id});
      w.useExample(viewer);
      await scope.read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('opinion-unavailable'), findsOneWidget);
      expect(key('opinion-source-${root.id}'), findsNothing);
      expect(key('opinion-source-${reply.id}'), findsNothing);
      expect(key('opinion-add'), findsNothing);
      expect(key('opinion-invite'), findsNothing);
      await _finish(t);
    },
  );

  testWidgets(
    'Opinion identity toggle reveals only on demand, without sending an invite',
    (t) async {
      await _start(t);
      final state = _session(t);
      final id = _nestedOpinionPrompt(state);
      final scope = _scope(t);
      final source = state.board!.entries[id]!;
      final alias = state.board!.members[source.authorId]!.name;
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'opinion-home');
      await _press(t, 'opinion-open-$id');
      expect(find.textContaining(alias), findsNothing);
      await _press(t, 'opinion-reveal');
      expect(find.textContaining(alias), findsWidgets);
      await _press(t, 'opinion-reveal');
      expect(find.textContaining(alias), findsNothing);
      expect(scope.read(liveProvider).opinionInvites, isEmpty);
      await _finish(t);
    },
  );
}
