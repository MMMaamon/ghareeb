part of 'local_playground_test.dart';

Future<void> _voiceFields(WidgetTester t, String line, String why) async {
  expect(key('voice-writer'), findsOneWidget);
  for (final (id, value) in [('voice-line', line), ('voice-reason', why)]) {
    await t.ensureVisible(key(id));
    await t.enterText(key(id), value);
    await t.pumpAndSettle();
  }
}

void _voiceJourney() {
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets('Voice hub, masked alternatives and draft preview $variant', (
      t,
    ) async {
      final w = await _start(t, size: size, scale: scale, dark: dark);
      final count = w.posts.length;
      final board = _session(t).board!;
      final voices = board.entries.values.where((e) => e.isVoice);
      final authors = <String, Set<String>>{};
      for (final e in voices) {
        (authors[e.replyTo ?? e.parent!] ??= <String>{}).add(e.authorId);
      }
      final eligible = {
        for (final row in authors.entries)
          if (row.value.length >= 2 &&
              !row.value.contains(w.viewer) &&
              board.entries[row.key]?.authorId != w.viewer)
            'voice-open-${row.key}',
      };
      expect(eligible, isNotEmpty);
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'voice-home');
      await saveReview(t, 'local-voice-hub-$variant');
      final open = find.byWidgetPredicate((widget) {
        final k = widget.key;
        return k is ValueKey<String> && eligible.contains(k.value);
      }).first;
      expect(open, findsOneWidget);
      final button = (t.widget<Widget>(open).key! as ValueKey<String>).value;
      final target = button.substring('voice-open-'.length);
      final alternatives = voices.where(
        (e) => (e.replyTo ?? e.parent) == target,
      );
      await _press(t, button);
      expect(key('voice-round'), findsOneWidget);
      for (final reply in alternatives) {
        expect(find.textContaining(reply.spokenLine), findsNothing);
      }
      await _press(t, 'voice-show');
      expect(key('voice-show'), findsNothing);
      for (final reply in alternatives) {
        final name = board.members[reply.authorId]!.name;
        expect(find.textContaining(name), findsNothing);
      }
      if (size.width < 350) {
        final first = alternatives.reduce(
          (a, b) => a.created.isAfter(b.created) ? a : b,
        );
        await Scrollable.ensureVisible(
          t.element(key('voice-answer-${first.id}')),
          alignment: .12,
        );
        await t.pumpAndSettle();
      }
      await saveReview(t, 'local-voice-round-$variant');
      await _press(t, 'voice-add');
      expect(key('voice-source'), findsOneWidget);
      const line = 'نورتي بيتك! أنا نازل أجيب فطار، تحبّي أجيب لك حاجة؟';
      const why =
          'يمكن تكون ظبّطت فطارها قبل ما تسافر. أسألها عشان تختار بنفسها.';
      await _voiceFields(t, line, why);
      await Scrollable.ensureVisible(
        t.element(key('voice-line')),
        alignment: .28,
      );
      await t.pumpAndSettle();
      await saveReview(t, 'local-voice-write-$variant');
      await _press(t, 'voice-review');
      expect(key('voice-preview'), findsOneWidget);
      expect(find.text(line), findsOneWidget);
      expect(find.text(why), findsOneWidget);
      expect(key('voice-publish'), findsOneWidget);
      expect(w.posts, hasLength(count));
      expect(w.encode(), isNot(contains(line)));
      await saveReview(t, 'local-voice-review-$variant');
      await _press(t, 'voice-edit');
      expect(t.widget<TextField>(key('voice-line')).controller!.text, line);
      expect(t.widget<TextField>(key('voice-reason')).controller!.text, why);
      await _press(t, 'voice-close');
      await _press(t, 'voice-discard');
      expect(key('voice-writer'), findsNothing);
      expect(w.posts, hasLength(count));
      expect(w.encode(), isNot(contains(why)));
      await _finish(t);
    });
  }

  testWidgets(
    'Voice action publishes once on repeated taps and supports private reactions to the new reply',
    (t) async {
      final w = await _start(t);
      final actor = w.viewer;
      final post = _session(t).board!.threads.first;
      final count = w.posts.length;
      await _press(t, 'live-impact-${post.id}');
      await _press(t, 'react-more81-${post.id}');
      await _press(t, 'voice-react-${post.id}');
      const line = 'تمام، لو غيّرت رأيك أنا قاعد هنا.';
      const why = 'عشان يقدر يرجع في كلامه من غير ما أزنّ عليه.';
      await _voiceFields(t, line, why);
      await _press(t, 'voice-review');
      expect(w.posts, hasLength(count));
      await _visible(t, 'voice-publish');
      // Two taps before the button has repainted must not create two replies.
      await t.tap(key('voice-publish'));
      await t.tap(key('voice-publish'));
      await t.pumpAndSettle();
      expect(w.posts, hasLength(count + 1));
      final board = _session(t).board!;
      final turn = board.entries.values.singleWhere(
        (e) => e.spokenLine == line,
      );
      expect(turn.isVoice, isTrue);
      expect(turn.spokenReason, why);
      expect(turn.authorId, actor);
      expect(turn.parent, post.id);
      expect(turn.replyTo, isNull);
      expect(board.myImpacts['post:${post.id}'], isNull);

      await _switchTo(t, post.authorId);
      final event = _session(t).activity.singleWhere(
        (a) => a['post'] == turn.id && a['kind'] == 'reply',
      );
      expect(event['actor'], actor);
      await _press(t, 'live-tab-2');
      await _press(t, 'live-event-${event["id"]}');
      expect(key('live-thread-entry-${turn.id}'), findsOneWidget);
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
              a['actor'] == post.authorId,
        ),
        isTrue,
      );
      await _finish(t);
    },
  );

  testWidgets('Voice response to a comment alerts only its actual speaker', (
    t,
  ) async {
    final w = await _start(t);
    final board = _session(t).board!;
    final root = board.threads.first;
    final source = board.replies[root.id]!.single;
    expect(source.authorId, isNot(root.authorId));
    await _press(t, 'live-open-${root.id}');
    await _press(t, 'live-menu-${source.id}');
    await _press(t, 'ways81-${source.id}');
    await _press(t, 'voice-write-${source.id}');
    const line = 'تحب نقعد شوية لحد ما نوصل، ولا كده أريح لك؟';
    const why = 'السؤال مرة واحدة بيسيب له مساحة يقول لأ.';
    await _voiceFields(t, line, why);
    await _press(t, 'voice-review');
    await _press(t, 'voice-publish');
    await _press(t, 'live-thread-back');
    final turn = _session(
      t,
    ).board!.entries.values.singleWhere((e) => e.spokenLine == line);
    expect(turn.spokenReason, why);
    expect(turn.authorId, w.viewer);
    expect(turn.parent, root.id);
    expect(turn.replyTo, source.id);
    bool addressed() => _session(
      t,
    ).activity.any((a) => a['kind'] == 'reply' && a['post'] == turn.id);
    await _switchTo(t, root.authorId);
    expect(addressed(), isFalse);
    await _switchTo(t, source.authorId);
    expect(addressed(), isTrue);
    await _finish(t);
  });

  testWidgets(
    'Voice preview rejects repetition and closes access on withdrawal',
    (t) async {
      final w = await _start(t);
      final actor = w.viewer;
      final scope = _scope(t);
      final root = _session(t).board!.threads.first;
      await _press(t, 'live-impact-${root.id}');
      await _press(t, 'react-more81-${root.id}');
      await _press(t, 'voice-react-${root.id}');
      const line = 'لو محتاج تعرف أقرب محطة ممكن نسأل السواق سوا.';
      await _voiceFields(t, line, line);
      await _press(t, 'voice-review');
      expect(key('voice-error'), findsOneWidget);
      expect(key('voice-publish'), findsNothing);
      const why = 'ممكن يكون قلقان تفوته المحطة لو قعد.';
      await _voiceFields(t, line, why);
      await _press(t, 'voice-review');
      expect(key('voice-preview'), findsOneWidget);
      w.useExample(root.authorId);
      w.mutate({'op': 'withdraw', 'post': root.id});
      w.useExample(actor);
      await scope.read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('voice-revoked'), findsOneWidget);
      expect(key('voice-source'), findsNothing);
      expect(key('voice-publish'), findsNothing);
      expect(w.encode(), isNot(contains(line)));
      await _finish(t);
    },
  );

  testWidgets('Voice profile attributes only the selected person’s own words', (
    t,
  ) async {
    await _start(t);
    final board = _session(t).board!;
    final reply = board.replies[board.threads.first.id]!.single;
    final speaker = board.members[reply.authorId]!;
    await _press(t, 'live-feed-options');
    await _press(t, 'passage-home');
    await _press(t, 'recent-profile-reply-${reply.id}');
    await _press(t, 'voice-profile-${speaker.id}');
    expect(key('voice-profile-page'), findsOneWidget);
    expect(find.textContaining(speaker.name), findsNothing);
    final rows = board.entries.values.where((e) => e.isVoice);
    final own = rows.where((e) => e.authorId == speaker.id);
    expect(
      own.any((e) => key('voice-profile-row-${e.id}').evaluate().isNotEmpty),
      isTrue,
    );
    for (final other in rows.where((e) => e.authorId != speaker.id)) {
      expect(key('voice-profile-row-${other.id}'), findsNothing);
    }
    await _finish(t);
  });

  testWidgets(
    'Voice rounds switch filters, reveal only on request and refresh after writing',
    (t) async {
      final world = await _start(t);
      final state = _session(t).board!;
      final all = state.entries.values.where((e) => e.isVoice).toList();
      final mine = all
          .where((e) => e.authorId == world.viewer)
          .map((e) => e.replyTo ?? e.parent!)
          .toSet();
      final source = all
          .map((e) => e.replyTo ?? e.parent!)
          .firstWhere(
            (id) =>
                !mine.contains(id) &&
                state.entries[id]!.authorId != world.viewer,
          );
      final others = all.where((e) => (e.replyTo ?? e.parent) == source);
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'voice-home');
      await _press(t, 'voice-scope-mine');
      expect(key('voice-open-$source'), findsNothing);
      expect(key('voice-open-${mine.first}'), findsOneWidget);
      await _press(t, 'voice-scope-open');
      expect(key('voice-open-${mine.first}'), findsNothing);
      await _press(t, 'voice-open-$source');
      expect(key('voice-show'), findsOneWidget);
      for (final e in others) {
        expect(find.text(e.spokenLine), findsNothing);
      }
      await _press(t, 'voice-add');
      const line = 'تحبّي أسيب لك طلباتك فين عشان ترتاحي من المشوار؟';
      const why = 'بسأل الأول عشان أساعد من غير ما أفرض عليها حاجة.';
      await _voiceFields(t, line, why);
      await _press(t, 'voice-review');
      await _press(t, 'voice-publish');
      expect(find.text(line), findsOneWidget);
      expect(key('voice-add'), findsNothing);
      expect(key('voice-show'), findsNothing);
      final other = others.reduce(
        (a, b) => a.created.isAfter(b.created) ? a : b,
      );
      final name = state.members[other.authorId]!.name;
      expect(find.textContaining(name), findsNothing);
      await _press(t, 'voice-mask');
      expect(find.textContaining(name), findsOneWidget);
      await _press(t, 'voice-mask');
      expect(find.textContaining(name), findsNothing);
      await _press(t, 'voice-discuss-${other.id}');
      expect(key('live-thread-entry-${other.id}'), findsOneWidget);
      await _finish(t);
    },
  );

  testWidgets(
    'Voice in an older tab starts with an existing situation and preserves prior replies',
    (t) async {
      final w = await _start(t);
      final scope = _scope(t);
      final before = _session(t).board!;
      final bus = before.threads.first;
      final existing = before.replies[bus.id]!.single;
      w.posts.removeWhere((_, p) => p['intent'] == 'voiceLine');
      final count = w.posts.length;
      await scope.read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'voice-home');
      expect(key('voice-start-${bus.id}'), findsOneWidget);
      expect(w.posts, hasLength(count));
      await _press(t, 'voice-scope-open');
      await _press(t, 'voice-start-${bus.id}');
      const line = 'تمام، لو حبيت تقعد لحد المحطة أنا موجود.';
      await _voiceFields(t, line, 'بحب أسأل مرة واحدة وأسيب له الاختيار.');
      await _press(t, 'voice-review');
      await _press(t, 'voice-publish');
      expect(w.posts, hasLength(count + 1));
      expect(
        scope.read(liveProvider).board!.entries[existing.id]!.body,
        existing.body,
      );
      expect(t.widget<ChoiceChip>(key('voice-scope-mine')).selected, isTrue);
      await _press(t, 'voice-open-${bus.id}');
      expect(find.text(line), findsOneWidget);
      await _finish(t);
    },
  );
}
