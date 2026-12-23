part of 'local_playground_test.dart';

Future<void> _storyNote(WidgetTester t, String note) async {
  await t.ensureVisible(key('story-note'));
  await t.enterText(key('story-note'), note);
  await t.pumpAndSettle();
  await _press(t, 'story-preview');
  expect(key('story-submit'), findsOneWidget);
}

void _pickJourney() {
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Masked stories, manual reading and the curator’s dashboard $variant',
      (t) async {
        final w = await _start(t, size: size, scale: scale, dark: dark);
        final person = w.examples[1];
        final board = _session(t).board!;
        final name = board.members[person]!.name;
        final first = board.threads.first.id;
        final second =
            w.picks.where((p) => p['author'] == person).last['post'] as String;
        expect(board.entries[second]!.parent, isNotNull);
        expect(key('story-self').hitTestable(), findsOneWidget);
        expect(find.textContaining(name), findsNothing);
        await saveReview(t, 'local-pick-home-$variant');

        await _press(t, 'story-open-$person');
        expect(key('story-body-$first'), findsOneWidget);
        expect(find.textContaining(name), findsNothing);
        expect(key('story-profile'), findsNothing);
        await saveReview(t, 'local-pick-reader-$variant');
        await t.pump(const Duration(seconds: 10));
        expect(key('story-body-$first'), findsOneWidget);
        await _press(t, 'story-next');
        expect(key('story-body-$second'), findsOneWidget);
        expect(find.textContaining(name), findsNothing);
        await _press(t, 'story-prev');
        expect(key('story-body-$first'), findsOneWidget);
        await _press(t, 'story-reveal');
        expect(key('story-profile'), findsOneWidget);
        await _press(t, 'story-back');

        await _switchTo(t, person);
        await _press(t, 'story-self');
        expect(key('story-edit-$first'), findsOneWidget);
        await saveReview(t, 'local-pick-manage-$variant');
        await _press(t, 'story-edit-$first');
        await _press(t, 'story-preview');
        expect(key('story-submit'), findsOneWidget);
        await saveReview(t, 'local-pick-write-$variant');
        await _finish(t);
      },
    );
  }

  testWidgets(
    'Private impact and public response target the selected reply, not its thread host',
    (t) async {
      final w = await _start(t);
      final scope = _scope(t);
      final actor = w.viewer;
      final person = w.examples[1];
      final id =
          w.picks.where((p) => p['author'] == person).last['post'] as String;
      final root = _session(t).board!.entries[id]!.parent!;
      final host = _session(t).board!.entries[root]!.authorId;
      expect(host, isNot(person));
      final count = w.posts.length;
      await _press(t, 'story-open-$person');
      await _press(t, 'story-next');
      for (final kind in ImpactKind.values) {
        await _press(t, 'story-react-$id-${kind.name}');
        final mine = scope.read(liveProvider).board!.myImpacts;
        expect(mine['reply:$id'], kind);
        expect(mine['post:$root'], isNull);
      }
      await _press(t, 'story-react-$id-${ImpactKind.values.last.name}');
      expect(scope.read(liveProvider).board!.myImpacts['reply:$id'], isNull);
      await _press(t, 'story-react-$id-support');
      expect(w.posts, hasLength(count));
      await _press(t, 'story-thread-$id');
      expect(key('live-thread-entry-$id'), findsOneWidget);
      await _press(t, 'live-thread-back');

      const answer = 'عجبني إنك ورّيته الصورة قبل ما تنزلها. ردّ فعله كان إيه؟';
      await _press(t, 'story-reply-$id');
      await t.enterText(key('live-body'), answer);
      await t.pumpAndSettle();
      await _press(t, 'live-review');
      expect(w.posts, hasLength(count));
      await _press(t, 'live-publish');
      final response = scope
          .read(liveProvider)
          .board!
          .entries
          .values
          .singleWhere((e) => e.body == answer);
      expect(response.authorId, actor);
      expect(response.parent, root);
      expect(response.replyTo, id);
      expect(w.posts, hasLength(count + 1));
      await _press(t, 'story-back');
      bool hasPrivateImpact() => _session(t).activity.any(
        (e) => e['kind'] == 'impact' && e['actor'] == actor && e['post'] == id,
      );
      await _switchTo(t, host);
      expect(hasPrivateImpact(), isFalse);
      await _switchTo(t, person);
      expect(hasPrivateImpact(), isTrue);
      expect(_session(t).activity.any((e) => e['post'] == response.id), isTrue);
      await _finish(t);
    },
  );

  testWidgets(
    'A writer picks a published post, previews an edit, and leaves the original untouched',
    (t) async {
      final w = await _start(t);
      final author = w.viewer;
      const words =
          'صاحبي وقف في نص الحكاية. استنيت من غير ما أكمّل جملته، ولما رجع يتكلم سمعت الباقي.';
      const note =
          'زمان كنت بستعجل وأقترح حلول. المرّة دي سألته الأول لو حابب يسمع رأيي.';
      await _press(t, 'live-create');
      await t.enterText(key('live-body'), words);
      await t.pumpAndSettle();
      await _press(t, 'live-review');
      await _press(t, 'live-publish');
      final id = _session(t).board!.threads.first.id;
      final count = w.posts.length;
      await _press(t, 'story-self');
      await _press(t, 'story-add');
      await _press(t, 'story-choose-$id');
      await _press(t, 'story-lens-support');
      await _storyNote(t, note);
      expect(w.encode(), isNot(contains(note)));
      await _press(t, 'story-submit');
      expect(key('story-edit-$id'), findsOneWidget);
      final selected = w.picks.where((p) => p['author'] == author);
      expect(selected.single['post'], id);
      expect(selected.single['lens'], 'support');
      expect(selected.single['note'], note);

      const revised = 'لما سبت له فرصة يكمّل، فهمت ليه وقف فجأة.';
      await _press(t, 'story-edit-$id');
      await _storyNote(t, revised);
      expect(selected.single['note'], note);
      await _press(t, 'story-submit');
      expect(selected.single['note'], revised);
      await _press(t, 'story-see');
      expect(key('story-body-$id'), findsOneWidget);
      expect(key('story-react-$id-support'), findsNothing);
      expect(key('story-reply-$id'), findsNothing);
      await _press(t, 'story-back');
      await _press(t, 'story-remove-$id');
      expect(selected, isEmpty);
      expect(w.posts, hasLength(count));
      expect(w.posts[id]!['body'], words);
      await _finish(t);
    },
  );

  testWidgets(
    'Chosen order persists and removing a selected reply preserves its parent and descendants',
    (t) async {
      final w = await _start(t);
      final person = w.examples[1];
      await _switchTo(t, person);
      List<String> order(LocalWorld world) => [
        for (final p in world.picks)
          if (p['author'] == person) p['post'] as String,
      ];
      final [post, reply] = order(w);
      final ids = w.posts.keys.toSet();
      await _press(t, 'story-self');
      await _press(t, 'story-up-$reply');
      expect(order(w), [reply, post]);
      expect(order(LocalWorld.decode(w.encode())), [reply, post]);
      await _press(t, 'story-down-$reply');
      expect(order(w), [post, reply]);
      await _press(t, 'story-remove-$reply');
      expect(order(w), [post]);
      expect(w.posts.keys.toSet(), ids);
      expect(w.posts[reply]!['parent_id'], isNotNull);
      await _finish(t);
    },
  );
}
