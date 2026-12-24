part of 'local_playground_test.dart';

Future<void> _framePassage(
  WidgetTester t,
  String id,
  String screen, {
  double alignment = .32,
}) async {
  await _visible(t, id);
  await Scrollable.ensureVisible(t.element(key(id)), alignment: alignment);
  await t.pumpAndSettle();
  await saveReview(t, screen);
}

Future<void> _passageBody(WidgetTester t, String words) async {
  await t.ensureVisible(key('live-body'));
  await t.enterText(key('live-body'), words);
  await t.pumpAndSettle();
}

void _passageJourney() {
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets('Sentence picker, scoped feed and masked thread $variant', (
      t,
    ) async {
      final w = await _start(t, size: size, scale: scale, dark: dark);
      final count = w.posts.length;
      final board = _session(t).board!;
      final post = board.threads.first;
      final reply = board.replies[post.id]!.single;
      final name = board.members[reply.authorId]!.name;
      final quote = 'passage-quote-${reply.id}';
      expect(reply.passage, 1);
      await _framePassage(
        t,
        quote,
        'local-passage-home-$variant',
        alignment: .52,
      );
      expect(find.textContaining(name), findsNothing);

      await _press(t, 'live-open-${post.id}');
      await _press(t, 'live-reply-${post.id}');
      await _press(t, 'passage-toggle');
      await _framePassage(
        t,
        'passage-option-1',
        'local-passage-write-$variant',
      );
      await _press(t, 'passage-option-1');
      expect(key('passage-selected'), findsOneWidget);
      await _press(t, 'live-compose-close');
      expect(w.posts, hasLength(count));
      await _press(t, 'live-thread-back');

      // The header is lazily disposed while viewing the sample on a phone.
      final scrollable = find
          .descendant(
            of: find.byType(RefreshIndicator),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      t.state<ScrollableState>(scrollable).position.jumpTo(0);
      await t.pumpAndSettle();
      await _press(t, 'live-feed-options');
      await _press(t, 'live-select-recent');
      await _press(t, 'passage-filter');
      await _framePassage(t, quote, 'local-passage-feed-$variant');
      expect(find.textContaining(name), findsNothing);
      await _press(t, 'recent-reply-${reply.id}');
      expect(key('live-thread-entry-${reply.id}'), findsOneWidget);
      await _framePassage(t, quote, 'local-passage-thread-$variant');
      expect(find.textContaining(name), findsNothing);
      await _finish(t);
    });
  }

  testWidgets(
    'The reaction sheet opens a public sentence reply and the private reaction stays independent',
    (t) async {
      final w = await _start(t);
      final actor = w.viewer;
      final root = _session(t).board!.threads.first;
      final count = w.posts.length;
      await _press(t, 'live-impact-${root.id}');
      await _press(t, 'react-more81-${root.id}');
      await _press(t, 'passage-react-${root.id}');
      await _press(t, 'passage-option-1');
      const words =
          'أنا غالبًا كنت هكرر الطلب. ردّه خلاني أفكر إني أسأله محتاج إيه الأول.';
      await _press(t, 'live-reply-style-rethink');
      await _passageBody(t, words);
      await _press(t, 'live-review');
      expect(
        t.widget<Text>(key('passage-preview')).data,
        contains('أنا نازل الجاية'),
      );
      expect(w.posts, hasLength(count));
      expect(w.encode(), isNot(contains(words)));
      await _press(t, 'live-publish');
      final board = _session(t).board!;
      final turn = board.entries.values.singleWhere((e) => e.body == words);
      expect(turn.authorId, actor);
      expect(turn.parent, root.id);
      expect(turn.replyTo, isNull);
      expect(turn.passage, 1);
      expect(turn.replyStyle?.name, 'rethink');
      expect(board.myImpacts['post:${root.id}'], isNull);
      expect(w.posts, hasLength(count + 1));
      await _switchTo(t, root.authorId);
      final alert = _session(
        t,
      ).activity.firstWhere((a) => a['post'] == turn.id);
      expect(alert['kind'], 'reply');
      expect(alert['actor'], actor);
      await _press(t, 'live-tab-2');
      await _press(t, 'live-event-${alert["id"]}');
      expect(key('live-thread-entry-${turn.id}'), findsOneWidget);
      expect(key('passage-quote-${turn.id}'), findsOneWidget);
      await _press(t, 'live-impact-${turn.id}');
      await _press(t, 'react-more81-${turn.id}');
      await _press(t, 'live-effect-support');
      await _press(t, 'live-thread-back');
      await _switchTo(t, actor);
      expect(
        _session(t).activity.any(
          (a) =>
              a['post'] == turn.id &&
              a['kind'] == 'impact' &&
              a['actor'] == root.authorId,
        ),
        isTrue,
      );
      await _finish(t);
    },
  );

  testWidgets(
    'The writer selects words on a reply and preserves the draft through reselect, removal and cancellation',
    (t) async {
      final w = await _start(t);
      final board = _session(t).board!;
      final root = board.threads.first;
      final source = board.replies[root.id]!.single;
      const words = 'كنت متخيّل إنه هيستفيد لو أصرّيت، بس فكّرتني إن رأيه مهم.';
      final count = w.posts.length;
      await _press(t, 'live-open-${root.id}');
      await _press(t, 'live-reply-${source.id}');
      await _press(t, 'passage-toggle');
      await _press(t, 'passage-option-0');
      await _passageBody(t, words);
      await _press(t, 'live-review');
      expect(t.widget<Text>(key('passage-preview')).data, contains('كنت هفضل'));
      await _press(t, 'live-edit');
      await _press(t, 'passage-toggle');
      await _press(t, 'passage-option-1');
      await _press(t, 'live-review');
      expect(
        t.widget<Text>(key('passage-preview')).data,
        contains('عجبتني حكاية'),
      );
      expect(t.widget<Text>(key('live-preview-text')).data, words);
      await _press(t, 'live-edit');
      await _press(t, 'passage-clear');
      await _press(t, 'live-review');
      expect(key('passage-preview'), findsNothing);
      expect(t.widget<Text>(key('live-preview-text')).data, words);
      await _press(t, 'live-compose-close');
      await _press(t, 'live-discard');
      expect(w.posts, hasLength(count));
      expect(w.encode(), isNot(contains(words)));
      await _finish(t);
    },
  );

  testWidgets(
    'A nested sentence from a story stays linked to its own speaker across activity and the filtered feed',
    (t) async {
      final w = await _start(t);
      final scope = _scope(t);
      final speaker = w.examples[1];
      final target =
          w.picks.where((p) => p['author'] == speaker).last['post'] as String;
      final board = _session(t).board!;
      final post = board.entries[board.entries[target]!.parent]!;
      expect(post.authorId, isNot(speaker));
      await _press(t, 'story-open-$speaker');
      await _press(t, 'story-next');
      await _press(t, 'story-passage-$target');
      await _press(t, 'passage-option-1');
      const words = 'لما ورّيتهاله، طلب منك تغيّر أي تفصيلة تانية؟';
      await _passageBody(t, words);
      await _press(t, 'live-review');
      expect(
        t.widget<Text>(key('passage-preview')).data,
        contains('صاحبي كان واقف'),
      );
      await _press(t, 'live-publish');
      final turn = scope
          .read(liveProvider)
          .board!
          .entries
          .values
          .singleWhere((e) => e.body == words);
      expect(turn.replyTo, target);
      expect(turn.parent, post.id);
      expect(turn.passage, 1);
      await _press(t, 'story-back');
      await _press(t, 'live-feed-options');
      await _press(t, 'passage-home');
      expect(key('passage-filter'), findsOneWidget);
      await _press(t, 'passage-quote-${turn.id}');
      expect(key('live-thread-entry-$target'), findsOneWidget);
      await _press(t, 'live-thread-back');
      await _switchTo(t, post.authorId);
      bool addressed() => _session(
        t,
      ).activity.any((a) => a['post'] == turn.id && a['kind'] == 'reply');
      expect(addressed(), isFalse);
      await _switchTo(t, speaker);
      expect(addressed(), isTrue);
      await _finish(t);
    },
  );

  testWidgets(
    'A masked profile shows only the selected speaker’s sentence replies',
    (t) async {
      await _start(t);
      final board = _session(t).board!;
      final reply = board.replies[board.threads.first.id]!.single;
      final member = board.members[reply.authorId]!;
      await _press(t, 'live-feed-options');
      await _press(t, 'passage-home');
      await _press(t, 'recent-profile-reply-${reply.id}');
      await _press(t, 'profile-passages-${member.id}');
      expect(key('passage-profile-page'), findsOneWidget);
      expect(key('passage-quote-${reply.id}'), findsOneWidget);
      expect(find.textContaining(member.name), findsNothing);
      for (final e in board.entries.values.where(
        (e) => e.passage != null && e.authorId != member.id,
      )) {
        expect(key('passage-quote-${e.id}'), findsNothing);
      }
      await _finish(t);
    },
  );
}
