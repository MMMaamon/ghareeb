part of 'local_playground_test.dart';

Future<void> _carePublish(WidgetTester t, String text) async {
  await t.ensureVisible(key('care-body'));
  await t.enterText(key('care-body'), text);
  await t.pumpAndSettle();
  await _press(t, 'care-preview');
  expect(key('care-reviewed'), findsOneWidget);
  await _press(t, 'care-publish');
  expect(key('care-editor'), findsNothing);
}

void _careJourney() {
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Check-in home, question, author roles and private list $variant',
      (t) async {
        final w = await _start(t, size: size, scale: scale, dark: dark);
        final state = _session(t);
        final question = w.posts.values.singleWhere(
          (p) => p['intent'] == 'careAsk' && p['author_id'] == w.examples[1],
        );
        final id = question['id'] as String;
        final planned = state.later.single;
        // Special kinds of conversation live in Explore.
        await _press(t, 'nav-discover67');
        await _press(t, 'communities94');
        await _visible(t, 'care-home');
        expect(key('care-home').hitTestable(), findsOneWidget);
        await saveReview(t, 'local-care-home-$variant');
        await _press(t, 'care-home');
        expect(t.widget<ChoiceChip>(key('care-tab-received')).selected, isTrue);
        expect(key('care-row-$id'), findsOneWidget);
        expect(
          find.text(w.members[w.examples[1]]!['name'] as String),
          findsNothing,
        );
        await _press(t, 'care-tab-sent');
        expect(key('care-row-$id'), findsNothing);
        await saveReview(t, 'local-care-hub-$variant');
        await _press(t, 'care-tab-later');
        expect(key('care-saved-$planned'), findsOneWidget);
        await saveReview(t, 'local-care-later-$variant');
        await _press(t, 'care-saved-remove-$planned');
        expect(key('care-saved-$planned'), findsNothing);
        await _press(t, 'care-back');
        expect(_session(t).later, isEmpty);
        await _finish(t);
      },
    );
  }

  testWidgets(
    'Save a post from reactions, ask later, answer as the original speaker and return via activity',
    (t) async {
      final w = await _start(t);
      final source = _session(t).board!.threads.first;
      final id = source.id;
      final actor = w.viewer;
      final oldSaved = {..._session(t).saved};
      final count = w.posts.length;
      await _press(t, 'live-impact-$id');
      await _press(t, 'react-more81-$id');
      expect(key('care-react-$id'), findsOneWidget);
      await _press(t, 'care-react-later-$id');
      expect(_session(t).later, contains(id));
      expect(_session(t).saved, oldSaved);
      expect(w.posts, hasLength(count));
      await _switchTo(t, source.authorId);
      expect(_session(t).later, isNot(contains(id)));
      await _switchTo(t, actor);
      await _press(t, 'care-planned-$id');
      await _press(t, 'care-saved-write-$id');
      const body =
          'افتكرت الحكاية دي وأنا في الأتوبيس. قابلته تاني في نفس الطريق؟';
      await _carePublish(t, body);
      expect(key('care-saved-$id'), findsNothing);
      await _press(t, 'care-back');
      expect(_session(t).later, isNot(contains(id)));
      final q = _session(
        t,
      ).board!.entries.values.singleWhere((e) => e.body == body);
      expect(q.parent, id);
      expect(q.authorId, actor);
      await _switchTo(t, source.authorId);
      expect(_session(t).activity.first['post'], q.id);
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'care-home');
      await _press(t, 'care-answer-${q.id}');
      expect(t.widget<Text>(key('care-source')).data, source.body);
      expect(t.widget<Text>(key('care-question')).data, body);
      const response =
          'شفته امبارح. سألني عن كتاب كنت بقراه وكملنا كلامنا من آخر مرة.';
      await _carePublish(t, response);
      expect(key('care-answer-${q.id}'), findsNothing);
      expect(find.text(response), findsOneWidget);
      await _press(t, 'care-back');
      final update = _session(
        t,
      ).board!.entries.values.singleWhere((e) => e.body == response);
      expect(update.replyTo, q.id);
      expect(update.authorId, source.authorId);
      await _switchTo(t, actor);
      final notice = _session(t).activity.first;
      expect(notice['post'], update.id);
      await _press(t, 'live-tab-2');
      await _press(t, 'live-activity-care');
      expect(find.textContaining('طمنك على اللي حصل'), findsWidgets);
      await _press(t, 'live-event-${notice['id']}');
      expect(key('live-thread-entry-${update.id}'), findsOneWidget);
      await _finish(t);
    },
  );

  testWidgets(
    'Reply check-ins open each exact turn and the speaker profile only attributes their own words',
    (t) async {
      final w = await _start(t);
      final b = _session(t).board!;
      final q = w.posts.values.singleWhere(
        (p) => p['intent'] == 'careAsk' && p['author_id'] == w.viewer,
      );
      final next = w.posts.values.singleWhere(
        (p) => p['reply_to'] == q['id'] && p['intent'] == 'careUpdate',
      );
      final incoming = w.posts.values.singleWhere(
        (p) => p['intent'] == 'careAsk' && p['author_id'] == w.examples[1],
      );
      final id = q['id'] as String;
      final source = b.entries[q['reply_to']]!;
      expect(source.parent, isNotNull);
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'care-home');
      await _press(t, 'care-tab-sent');
      for (final (label, entry) in [
        ('source', source.id),
        ('question', id),
        ('update', next['id'] as String),
      ]) {
        await _press(t, 'care-$label-$id');
        expect(key('live-thread-entry-$entry'), findsOneWidget);
        await _press(t, 'live-thread-back');
      }
      await _press(t, 'care-mask');
      expect(
        find.textContaining(b.members[source.authorId]!.name),
        findsWidgets,
      );
      await _press(t, 'care-profile-question-$id');
      await _press(t, 'person91-more');
      await _press(t, 'portrait-all');
      await _press(t, 'live-profile-care');
      expect(key('care-profile-row-$id'), findsOneWidget);
      expect(key('care-profile-row-${incoming['id']}'), findsNothing);
      expect(
        find.textContaining(b.members[source.authorId]!.name),
        findsNothing,
      );
      await _finish(t);
    },
  );
}
