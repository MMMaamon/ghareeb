part of 'local_playground_test.dart';

Future<void> _publishGround(
  WidgetTester t,
  LocalWorld world,
  String words, {
  String? action,
}) async {
  final count = world.posts.length;
  expect(key('ground-editor'), findsOneWidget);
  for (final (field, text) in [
    (action == null ? 'ground-body' : 'ground-agree', words),
    if (action != null) ('ground-action', action),
  ]) {
    await t.ensureVisible(key(field));
    await t.enterText(key(field), text);
    await t.pumpAndSettle();
  }
  await _press(t, 'ground-preview');
  expect(key('ground-reviewed'), findsOneWidget);
  expect(world.posts, hasLength(count));
  await _press(t, 'ground-publish');
  expect(key('ground-editor'), findsNothing);
  expect(world.posts, hasLength(count + 1));
}

void _groundJourney() {
  testWidgets(
    'Latest discussion search is scoped to the visible pair and refreshes on withdrawal',
    (t) async {
      final w = await _start(t);
      final member = w.examples[3];
      await _switchTo(t, member);
      final b = _session(t).board!;
      final split = b.entries.values.singleWhere(
        (e) => e.authorId == member && e.ground == Ground.split,
      );
      final source = b.entries[split.parent]!;
      final controller = _scope(t).read(liveProvider.notifier);
      await _press(t, 'live-feed-options');
      await _press(t, 'live-select-recent');
      await _press(t, 'live-search-button');
      Future<void> search(String text) async {
        await t.enterText(key('live-search'), text);
        await t.pumpAndSettle();
      }

      await search(source.body.substring(0, 12));
      expect(key('ground-split-${split.id}'), findsOneWidget);
      await search(split.body.split('\n\n').last.substring(0, 15));
      expect(key('ground-split-${split.id}'), findsOneWidget);
      await search('موقف مش موجود في أي نقاش هنا');
      expect(key('ground-split-${split.id}'), findsNothing);
      await search('');
      await _press(t, 'live-search-button');
      await _press(t, 'ground-filter');
      expect(key('ground-split-${split.id}'), findsOneWidget);
      await controller.send('withdraw', {'post': split.id});
      await t.pumpAndSettle();
      expect(key('ground-split-${split.id}'), findsNothing);
      expect(key('ground-source-${split.id}'), findsNothing);
      expect(_session(t).board!.entries.containsKey(source.id), isTrue);
      await _finish(t);
    },
  );

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Recent replies, two-sided filter and exact masked turn $variant',
      (t) async {
        final w = await _start(t, size: size, scale: scale, dark: dark);
        final board = _session(t).board!;
        final newest = board.entries.values
            .where((e) => e.parent != null)
            .reduce((a, b) => a.created.isAfter(b.created) ? a : b);
        expect(newest.ground, Ground.split);
        expect(
          board.entries[newest.replyTo ?? newest.parent]!.authorId,
          w.viewer,
        );
        final id = newest.id;
        final name = board.members[newest.authorId]!.name;
        await _press(t, 'live-feed-options');
        await _press(t, 'live-select-recent');
        await Scrollable.ensureVisible(
          t.element(key('live-scope-recent')),
          alignment: .85,
        );
        await t.pumpAndSettle();
        expect(key('ground-source-$id'), findsOneWidget);
        expect(find.textContaining(name), findsNothing);
        await saveReview(t, 'local-ground-recent-$variant');

        await _press(t, 'ground-filter');
        await _visible(t, 'ground-filter');
        await Scrollable.ensureVisible(
          t.element(key('ground-filter')),
          alignment: .85,
        );
        await t.pumpAndSettle();
        expect(key('ground-return-$id'), findsOneWidget);
        expect(
          key(
            'recent-reply-${board.replies[board.threads.first.id]!.single.id}',
          ),
          findsNothing,
        );
        await saveReview(t, 'local-ground-filter-$variant');

        await _press(t, 'ground-split-$id');
        expect(key('live-thread-entry-$id'), findsOneWidget);
        expect(find.textContaining(name), findsNothing);
        expect(key('ground-return-$id'), findsOneWidget);
        await saveReview(t, 'local-ground-view-$variant');
        await _finish(t);
      },
    );
  }

  testWidgets(
    'React to a post, let the original speaker return and open that exact turn from activity',
    (t) async {
      final w = await _start(t);
      final actor = w.viewer;
      final post = _session(t).board!.threads.first;
      await _press(t, 'live-impact-${post.id}');
      await _press(t, 'react-more81-${post.id}');
      await _press(t, 'ground-react-${post.id}');
      const common = 'من حقه يختار يقعد ولا لأ، وعجبني إنك سبت له الاختيار.';
      const action =
          'كنت هسيب المكان فاضي شوية عشان لو غيّر رأيه يقعد من غير حرج.';
      await _publishGround(t, w, common, action: action);
      final split = _session(t).board!.entries.values.singleWhere(
        (e) => e.body == '$common\n\n$action',
      );
      expect(split.ground, Ground.split);
      expect(split.authorId, actor);
      expect(split.parent, post.id);
      expect(split.replyTo, isNull);
      await _switchTo(t, post.authorId);
      expect(_session(t).activity.first['post'], split.id);
      await _press(t, 'live-feed-options');
      await _press(t, 'live-select-recent');
      await _press(t, 'ground-return-${split.id}');
      const answer =
          'فكرة إني أسيبه فاضي عجبتني. كنت خايف يحس إني لسه بضغط عليه.';
      await _publishGround(t, w, answer);
      final follow = _session(
        t,
      ).board!.entries.values.singleWhere((e) => e.body == answer);
      expect(follow.ground, Ground.follow);
      expect(follow.authorId, post.authorId);
      expect(follow.replyTo, split.id);
      expect(follow.parent, post.id);
      expect(key('ground-return-${split.id}'), findsNothing);
      expect(key('ground-follow-${split.id}'), findsOneWidget);
      await _switchTo(t, actor);
      final alert = _session(t).activity.first;
      expect(alert['post'], follow.id);
      await _press(t, 'live-tab-2');
      await _press(t, 'live-event-${alert['id']}');
      expect(key('live-thread-entry-${follow.id}'), findsOneWidget);
      await _finish(t);
    },
  );

  testWidgets(
    'A reaction on another reply preserves its branch and credits the writer in their profile',
    (t) async {
      final w = await _start(t);
      final board = _session(t).board!;
      final root = board.threads.first;
      final reply = board.replies[root.id]!.single;
      expect(reply.authorId, isNot(root.authorId));
      await _press(t, 'live-feed-options');
      await _press(t, 'live-select-recent');
      await _visible(t, 'recent-reply-${reply.id}');
      await _press(t, 'live-menu-${reply.id}');
      await _press(t, 'ways81-${reply.id}');
      await _press(t, 'ground-write-${reply.id}');
      const common = 'مبسوط إنك رجعت فكّرت في فكرة الإلحاح.';
      const action = 'هسأله الأول لو محتاج حاجة تانية تساعده في الطريق.';
      await _publishGround(t, w, common, action: action);
      final split = _session(t).board!.entries.values.singleWhere(
        (e) => e.body == '$common\n\n$action',
      );
      expect(split.parent, root.id);
      expect(split.replyTo, reply.id);
      expect(split.authorId, w.viewer);
      expect(split.ground, Ground.split);
      await _switchTo(t, reply.authorId);
      expect(_session(t).activity.first['post'], split.id);
      await _press(t, 'live-feed-options');
      await _press(t, 'live-select-recent');
      expect(key('recent-reply-${reply.id}'), findsNothing);
      expect(key('ground-return-${split.id}'), findsOneWidget);
      await _press(t, 'ground-source-${split.id}');
      expect(key('live-thread-entry-${reply.id}'), findsOneWidget);
      await _press(t, 'live-thread-back');
      await _press(t, 'ground-profile-split-${split.id}');
      await _press(t, 'live-profile-care');
      expect(key('ground-split-${split.id}'), findsOneWidget);
      expect(
        find.textContaining(board.members[split.authorId]!.name),
        findsNothing,
      );
      await _finish(t);
    },
  );
}
