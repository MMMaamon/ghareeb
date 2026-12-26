part of 'local_playground_test.dart';

Future<void> _heardFields(WidgetTester t, String first, String second) async {
  expect(key('heard-writer'), findsOneWidget);
  for (final (id, words) in [
    ('heard-first', first),
    ('heard-second', second),
  ]) {
    await t.ensureVisible(key(id));
    await t.enterText(key(id), words);
    await t.pumpAndSettle();
  }
}

void _heardJourney() {
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets('Heard exchanges, masked dialogue and draft preview $variant', (
      t,
    ) async {
      final w = await _start(t, size: size, scale: scale, dark: dark);
      final before = w.posts.length;
      final board = _session(t).board!;
      final turns = board.entries.values;
      final complete = {
        for (final again in turns.where((e) => e.heard == Heard.again))
          'heard-open-${board.entries[again.replyTo]!.replyTo}': again,
      };
      final openNote = turns.singleWhere(
        (e) =>
            e.heard == Heard.note &&
            board.entries[e.replyTo]!.authorId == w.viewer &&
            !complete.values.any((a) => a.replyTo == e.id),
      );
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'heard-home');
      await saveReview(t, 'local-heard-hub-$variant');
      final open = find.byWidgetPredicate((widget) {
        final k = widget.key;
        return k is ValueKey<String> && complete.containsKey(k.value);
      }).first;
      expect(open, findsOneWidget);
      final button = (t.widget<Widget>(open).key! as ValueKey<String>).value;
      final again = complete[button]!;
      final note = board.entries[again.replyTo]!;
      final peer = board.entries[note.replyTo]!;
      final original = board.entries[peer.replyTo ?? peer.parent]!;
      await _press(t, button);
      expect(key('heard-dialogue'), findsOneWidget);
      for (final entry in [original, peer, note, again]) {
        expect(key('heard-step-${entry.id}'), findsOneWidget);
        if (entry.authorId != w.viewer) {
          expect(
            find.textContaining(board.members[entry.authorId]!.name),
            findsNothing,
          );
        }
      }
      expect(key('heard-add'), findsNothing);
      if (size.width < 500) {
        await Scrollable.ensureVisible(
          t.element(key('heard-step-${note.id}')),
          alignment: .15,
        );
        await t.pumpAndSettle();
      }
      await saveReview(t, 'local-heard-dialogue-$variant');
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      await _press(t, 'heard-tab-waiting');
      await _press(t, 'heard-open-${openNote.replyTo}');
      expect(key('heard-step-${openNote.id}'), findsOneWidget);
      await _press(t, 'heard-add');
      expect(key('heard-source'), findsOneWidget);
      expect(
        t.widget<Text>(key('heard-original')).data,
        board.entries[openNote.replyTo]!.body,
      );
      const first = 'ثانية يا جماعة، خلّونا نسمع بعض من غير مقاطعة.';
      const second =
          'لما قلت «نص الفكرة» طلبت منه يكمّل قدام الكل. المرة دي هسيب له هو يختار إمتى يتكلم.';
      await _heardFields(t, first, second);
      await Scrollable.ensureVisible(
        t.element(key('heard-first')),
        alignment: .35,
      );
      await t.pumpAndSettle();
      await saveReview(t, 'local-heard-write-$variant');
      await _press(t, 'heard-review');
      expect(key('heard-preview'), findsOneWidget);
      expect(find.text(first), findsOneWidget);
      expect(find.text(second), findsOneWidget);
      expect(key('heard-publish'), findsOneWidget);
      expect(w.posts, hasLength(before));
      expect(w.encode(), isNot(contains(first)));
      await Scrollable.ensureVisible(
        t.element(key('heard-preview')),
        alignment: .35,
      );
      await t.pumpAndSettle();
      await saveReview(t, 'local-heard-review-$variant');
      await _press(t, 'heard-edit');
      expect(t.widget<TextField>(key('heard-first')).controller!.text, first);
      expect(t.widget<TextField>(key('heard-second')).controller!.text, second);
      await _press(t, 'heard-close');
      await _press(t, 'heard-discard');
      expect(key('heard-writer'), findsNothing);
      expect(w.posts, hasLength(before));
      expect(w.encode(), isNot(contains(second)));
      await _finish(t);
    });
  }

  testWidgets(
    'Heard reaction invites exactly one rephrase without replacing the first reply',
    (t) async {
      final w = await _start(t);
      final board = _session(t).board!;
      final post = board.threads.first;
      final peer = board.replies[post.id]!.single;
      final before = w.posts.length;
      await _switchTo(t, post.authorId);
      final impacts = Map.of(_session(t).board!.myImpacts);
      await _press(t, 'live-open-${post.id}');
      await _press(t, 'live-impact-${peer.id}');
      await _press(t, 'react-more81-${peer.id}');
      await _press(t, 'heard-react-${peer.id}');
      const first = 'وجعتني شوية حتة الإلحاح. كنت خايف أكون كسفته لما قمت.';
      const second = 'كنت محتاج حد يسألني إيه اللي خلّاني أرجع أقعد.';
      await _heardFields(t, first, second);
      await _press(t, 'heard-review');
      expect(w.posts, hasLength(before));
      await _visible(t, 'heard-publish');
      await t.tap(key('heard-publish'));
      await t.tap(key('heard-publish'));
      await t.pumpAndSettle();
      expect(w.posts, hasLength(before + 1));
      await _press(t, 'live-thread-back');
      final state = _session(t).board!;
      final note = state.entries.values.singleWhere(
        (e) => e.body == '$first\n\n$second',
      );
      expect(note.heard, Heard.note);
      expect(note.authorId, post.authorId);
      expect(note.parent, post.id);
      expect(note.replyTo, peer.id);
      expect(state.myImpacts, impacts);
      await _switchTo(t, peer.authorId);
      final scope = _scope(t);
      final event = _session(t).activity.singleWhere(
        (a) => a['kind'] == 'reply' && a['post'] == note.id,
      );
      expect(event['actor'], post.authorId);
      await _press(t, 'live-tab-2');
      await _press(t, 'live-activity-heard');
      expect(t.widget<ChoiceChip>(key('live-activity-heard')).selected, isTrue);
      await _press(t, 'live-event-${event["id"]}');
      expect(key('live-thread-entry-${note.id}'), findsOneWidget);
      await _press(t, 'heard-return-${note.id}');
      const changed = 'إيه اللي خلّاك تتطمن إن الرجوع لمكانك كان مريّحه؟';
      const why = 'أنا ركّزت على اختياري أنا ونسيت أسألك عن اللي شفته وقتها.';
      await _heardFields(t, changed, why);
      await _press(t, 'heard-review');
      await _press(t, 'heard-publish');
      expect(w.posts, hasLength(before + 2));
      final after = scope.read(liveProvider).board!;
      final again = after.entries.values.singleWhere(
        (e) => e.body == '$changed\n\n$why',
      );
      expect(again.heard, Heard.again);
      expect(again.authorId, peer.authorId);
      expect(again.parent, post.id);
      expect(again.replyTo, note.id);
      expect(after.entries[peer.id]!.body, peer.body);
      expect(after.entries[note.id]!.body, note.body);
      expect(key('heard-return-${note.id}'), findsNothing);
      await _press(t, 'live-thread-back');
      await _switchTo(t, post.authorId);
      final notification = _session(t).activity.singleWhere(
        (a) => a['kind'] == 'reply' && a['post'] == again.id,
      );
      expect(notification['actor'], peer.authorId);
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'heard-home');
      await _press(t, 'heard-tab-mine');
      expect(t.widget<ChoiceChip>(key('heard-tab-mine')).selected, isTrue);
      await _press(t, 'heard-open-${peer.id}');
      final alias = board.members[peer.authorId]!.name;
      expect(find.textContaining(alias), findsNothing);
      await t.tap(find.byTooltip('إظهار الألقاب'));
      await t.pumpAndSettle();
      expect(find.text(alias), findsWidgets);
      await t.tap(find.byTooltip('إخفاء الألقاب'));
      await t.pumpAndSettle();
      expect(find.textContaining(alias), findsNothing);
      expect(key('heard-step-${again.id}'), findsOneWidget);
      expect(key('heard-add'), findsNothing);
      await _finish(t);
    },
  );

  testWidgets(
    'Heard controls follow the exact comment author, never the host of a nested discussion',
    (t) async {
      final w = await _start(t);
      final actor = w.viewer;
      final board = _session(t).board!;
      final root = board.threads.first;
      final source = board.replies[root.id]!.single;
      expect({actor, source.authorId, root.authorId}, hasLength(3));
      final peer = w.uuid();
      await _scope(t).read(liveProvider.notifier).send('publish', {
        'id': peer,
        'kind': 'reply',
        'topic': root.topic,
        'parent': root.id,
        'replyTo': source.id,
        'body': 'هل جربت تسأله لو محتاج يقعد من غير ما تصرّ عليه؟',
      });
      await t.pumpAndSettle();
      await _switchTo(t, source.authorId);
      final scope = _scope(t);
      final event = _session(
        t,
      ).activity.singleWhere((a) => a['kind'] == 'reply' && a['post'] == peer);
      await _press(t, 'live-tab-2');
      await _press(t, 'live-event-${event["id"]}');
      await _press(t, 'live-impact-$peer');
      await _press(t, 'react-more81-$peer');
      await _press(t, 'heard-react-$peer');
      const first = 'سؤالك خلّاني أفتكر إن المساعدة ممكن تبقى تقيلة.';
      const second = 'يفرق معايا إنّي أسمع منه هو كان محتاج إيه.';
      await _heardFields(t, first, second);
      await _press(t, 'heard-review');
      await _press(t, 'heard-publish');
      final note = scope
          .read(liveProvider)
          .board!
          .entries
          .values
          .singleWhere((e) => e.body == '$first\n\n$second');
      expect(note.authorId, source.authorId);
      expect(note.replyTo, peer);
      expect(note.parent, root.id);
      await _press(t, 'live-thread-back');
      bool addressed() => _session(
        t,
      ).activity.any((a) => a['kind'] == 'reply' && a['post'] == note.id);
      await _switchTo(t, root.authorId);
      expect(addressed(), isFalse);
      await _switchTo(t, actor);
      expect(addressed(), isTrue);
      await _finish(t);
    },
  );

  testWidgets(
    'Heard draft rejects repeating the old words and revokes a stale preview',
    (t) async {
      final w = await _start(t);
      final actor = w.viewer;
      final scope = _scope(t);
      final board = _session(t).board!;
      final note = board.entries.values.singleWhere(
        (e) =>
            e.heard == Heard.note &&
            board.entries[e.replyTo]!.authorId == actor,
      );
      final peer = board.entries[note.replyTo]!;
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'heard-home');
      await _press(t, 'heard-tab-waiting');
      await _press(t, 'heard-open-${peer.id}');
      await _press(t, 'heard-add');
      const why = 'لو وقّفنا المقاطعة كل واحد يقدر يختار وقته في الكلام.';
      await _heardFields(t, peer.body.split('\n\n').first, why);
      await _press(t, 'heard-review');
      expect(key('heard-error'), findsOneWidget);
      expect(key('heard-publish'), findsNothing);
      const first = 'خلّينا ناخد دورنا في الكلام ونسمع للآخر.';
      await _heardFields(t, first, why);
      await _press(t, 'heard-review');
      expect(key('heard-preview'), findsOneWidget);
      w.useExample(note.authorId);
      w.mutate({'op': 'withdraw', 'post': note.id});
      w.useExample(actor);
      await scope.read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('heard-revoked'), findsOneWidget);
      expect(key('heard-publish'), findsNothing);
      expect(key('heard-source'), findsNothing);
      expect(w.encode(), isNot(contains(first)));
      await _finish(t);
    },
  );

  testWidgets(
    'Heard profile stays masked and credits only its author’s public turns',
    (t) async {
      await _start(t);
      final board = _session(t).board!;
      final peer = board.replies[board.threads.first.id]!.single;
      final speaker = board.members[peer.authorId]!;
      await _press(t, 'live-feed-options');
      await _press(t, 'passage-home');
      await _press(t, 'recent-profile-reply-${peer.id}');
      await _press(t, 'heard-profile-${speaker.id}');
      expect(find.textContaining(speaker.name), findsNothing);
      final mine = <String>{};
      final all = <String>{};
      for (final turn in board.entries.values.where((e) => e.heard != null)) {
        final note = turn.heard == Heard.note
            ? turn
            : board.entries[turn.replyTo]!;
        final id = 'heard-open-${note.replyTo}';
        all.add(id);
        if (turn.authorId == speaker.id) mine.add(id);
      }
      expect(mine, isNotEmpty);
      expect(mine.any((id) => key(id).evaluate().isNotEmpty), isTrue);
      for (final id in all.difference(mine)) {
        expect(key(id), findsNothing);
      }
      await _finish(t);
    },
  );
}
