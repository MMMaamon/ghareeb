import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/check_in.dart';
import 'package:ghareeb/data/first_move.dart';
import 'package:ghareeb/data/ground.dart';
import 'package:ghareeb/data/heard.dart';
import 'package:ghareeb/data/highlight.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/passage.dart';
import 'package:ghareeb/data/practice.dart';
import 'package:ghareeb/data/reply_style.dart';
import 'package:ghareeb/data/topic_ids.dart';
import 'package:ghareeb/data/understanding.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';

void main() {
  late LocalWorld world;
  late List<String> people;
  late LiveState state;
  late Community board;

  setUp(() {
    world = LocalWorld.seeded();
    people = world.members.keys.toList();
    state = LiveState.fromJson(world.feed());
    board = state.board!;
  });

  test(
    'Four local voices start with a conversation partner, a follower, and a new person',
    () {
      expect(people, hasLength(4));
      expect(board.me!.id, people.first);
      expect(board.members.values.map((m) => m.avatar).toSet(), hasLength(4));
      expect(board.members.values.map((m) => m.points).toSet(), {0});
      expect(state.mutual, {people[1]});
      expect(world.followsMember(people[2], people.first), isTrue);
      expect(state.following, isNot(contains(people[2])));
      expect(world.followsMember(people[3], people.first), isFalse);
      expect(world.messages, isEmpty);
      expect(state.hasUnreadDirect, isFalse);
      expect(state.saved, isNotEmpty);
      expect(state.watched, isNotEmpty);
      expect(
        state.activity.map((e) => e['kind']),
        containsAll([
          'follow',
          'reply',
          'watch',
          'update',
          'quote',
          'impact',
          'thanks',
        ]),
      );
    },
  );

  test(
    'Stories keep the chosen post and reply in order across persona switches and reloads',
    () {
      final picks = state.picks;
      expect(picks, hasLength(6));
      expect(picks.map((p) => p.author), isNot(contains(people.first)));
      expect(picks.map((p) => p.post).toSet(), hasLength(6));
      expect(
        picks.map((p) => p.lens).toSet(),
        unorderedEquals(HighlightLens.values),
      );
      final restored = LocalWorld.decode(world.encode());
      for (final person in people.skip(1)) {
        final chosen = picks.where((p) => p.author == person).toList();
        expect(chosen, hasLength(2));
        final post = board.entries[chosen.first.post]!;
        final reply = board.entries[chosen.last.post]!;
        expect(post.authorId, person);
        expect(post.parent, isNull);
        expect(reply.authorId, person);
        expect(reply.parent, isNotNull);
        if (person == people[1]) {
          expect(post.id, board.threads.first.id);
          expect(chosen.first.lens, HighlightLens.everyday);
          expect(board.entries[reply.parent]!.authorId, people[3]);
        } else if (person == people[2]) {
          expect(reply.parent, post.id);
          expect(reply.checkIn, CheckIn.update);
        } else {
          expect(reply.ground, Ground.split);
        }
        restored.useExample(person);
        final reloaded = LiveState.fromJson(restored.feed());
        final after = reloaded.picks.where((p) => p.author == person);
        expect(after.map((p) => p.post), chosen.map((p) => p.post));
        expect(after.map((p) => p.note), chosen.map((p) => p.note));
        for (final p in after) {
          expect(p.note.runes.length, inInclusiveRange(6, 180));
          expect(reloaded.pickSources, contains(p.post));
        }
      }
    },
  );

  test(
    'Sentence replies preserve the exact speaker and sentence after switching people',
    () {
      final replies =
          board.entries.values.where((e) => e.passage != null).toList()
            ..sort((a, b) => b.created.compareTo(a.created));
      expect(replies, hasLength(6));
      expect(replies.first.parent, board.threads.first.id);
      expect(replies.where((e) => e.replyTo != null), hasLength(2));
      final restored = LocalWorld.decode(world.encode());
      for (final reply in replies) {
        final source = board.entries[reply.replyTo ?? reply.parent]!;
        expect(source.authorId, isNot(reply.authorId));
        final sentence = splitPassages(source.body)[reply.passage!];
        expect(sentence, isNotEmpty);
        expect(reply.body, isNot(contains(sentence)));
        restored.useExample(source.authorId);
        final snapshot = LiveState.fromJson(restored.feed()).board!;
        final after = snapshot.entries[reply.id]!;
        expect(after.passage, reply.passage);
        expect(after.replyTo ?? after.parent, source.id);
        expect(after.body, reply.body);
      }
      String selected(Entry e) =>
          splitPassages(board.entries[e.replyTo ?? e.parent]!.body)[e.passage!];
      expect(selected(replies.first), contains('قال لي «أنا نازل الجاية»'));
      expect(selected(replies[1]), contains('مش حابب صورته تنزل'));
      expect(selected(replies[2]), contains('حتى لو الكلام مش مترتب'));
      expect(selected(replies[4]), contains('الناس بتكون خلاص خدت قرار'));
    },
  );

  test(
    'Multiple voices address one post or reply and leave the newest open',
    () {
      final turns = board.entries.values.where((e) => e.isVoice).toList()
        ..sort((a, b) => b.created.compareTo(a.created));
      expect(turns, hasLength(6));
      expect(turns.map((e) => e.authorId).toSet(), unorderedEquals(people));
      final groups = <String, List<Entry>>{};
      for (final turn in turns) {
        final source = board.entries[turn.replyTo ?? turn.parent]!;
        expect(source.isVoice, isFalse);
        expect(source.authorId, isNot(turn.authorId));
        expect(turn.parent, source.parent ?? source.id);
        expect(turn.spokenLine.runes.length, inInclusiveRange(6, 240));
        expect(turn.spokenReason.runes.length, inInclusiveRange(6, 300));
        expect(turn.body, '${turn.spokenLine}\n\n${turn.spokenReason}');
        groups.putIfAbsent(source.id, () => []).add(turn);
      }
      expect(groups, hasLength(3));
      for (final group in groups.values) {
        expect(group, hasLength(2));
        expect(group.map((e) => e.authorId).toSet(), hasLength(2));
        expect(group.map((e) => e.spokenLine).toSet(), hasLength(2));
        expect(group.map((e) => e.spokenReason).toSet(), hasLength(2));
      }
      final first = board.entries[groups.keys.first]!;
      expect(first.parent, isNull);
      expect(first.authorId, isNot(world.viewer));
      expect(
        groups[first.id]!.map((e) => e.authorId),
        isNot(contains(world.viewer)),
      );

      final nested = turns.where((e) => e.replyTo != null).toList();
      expect(nested, hasLength(2));
      final target = board.entries[nested.first.replyTo]!;
      final root = board.entries[target.parent]!;
      expect(target.authorId, isNot(root.authorId));
      final restored = LocalWorld.decode(world.encode());
      restored.useExample(target.authorId);
      final stateAfter = LiveState.fromJson(restored.feed());
      for (final turn in nested) {
        final after = stateAfter.board!.entries[turn.id]!;
        expect(after.replyTo, target.id);
        expect(after.spokenLine, turn.spokenLine);
        expect(after.spokenReason, turn.spokenReason);
        expect(
          stateAfter.activity.any(
            (event) =>
                event['kind'] == 'reply' &&
                event['post'] == turn.id &&
                event['actor'] == turn.authorId,
          ),
          isTrue,
        );
      }
      restored.useExample(root.authorId);
      final alerts = LiveState.fromJson(restored.feed()).activity;
      for (final turn in nested) {
        expect(
          alerts.any((e) => e['kind'] == 'reply' && e['post'] == turn.id),
          isFalse,
        );
      }
    },
  );

  test(
    'Two opinions on a booking question stay distinct from the match story',
    () {
      final match = board.threads.singleWhere(
        (e) => e.body.startsWith('صاحبنا بقى يعتذر عن ماتش الخميس'),
      );
      final turns = board.replies[match.id]!;
      final question = turns.singleWhere((e) => e.replyTo == null);
      final opinions = turns.where((e) => e.replyTo == question.id);
      final direct = opinions.singleWhere((e) => e.authorId == match.authorId);
      final followUp = turns.singleWhere((e) => e.replyTo == direct.id);
      expect(match.authorId, people[3]);
      expect(question.authorId, people[2]);
      expect(question.replyStyle, ReplyStyle.ask);
      expect(
        opinions.map((e) => e.authorId),
        unorderedEquals([people[0], people[3]]),
      );
      expect(followUp.authorId, question.authorId);
      expect(followUp.replyStyle, ReplyStyle.rethink);
      expect(
        turns.map((e) => e.authorId),
        isNot(contains(state.mutual.single)),
      );

      final restored = LocalWorld.decode(world.encode());
      for (final person in people) {
        restored.useExample(person);
        final after = LiveState.fromJson(restored.feed());
        for (final turn in turns) {
          final target = board.entries[turn.replyTo ?? match.id]!;
          final visible = after.board!.entries[turn.id]!;
          expect(visible.parent, match.id);
          expect(visible.replyTo, turn.replyTo);
          expect(visible.body, turn.body);
          final notices = after.activity.where(
            (e) => e['kind'] == 'reply' && e['post'] == turn.id,
          );
          expect(notices, hasLength(person == target.authorId ? 1 : 0));
        }
      }
    },
  );

  test(
    'Feedback and rewording belong to the two speakers, even under a third person’s post',
    () {
      final rows = board.entries.values;
      final notes = rows.where((e) => e.heard == Heard.note);
      final revisions = rows.where((e) => e.heard == Heard.again);
      expect(notes, hasLength(3));
      expect(revisions, hasLength(2));
      final restored = LocalWorld.decode(world.encode());
      final sessions = <String, LiveState>{};
      for (final person in people) {
        restored.useExample(person);
        sessions[person] = LiveState.fromJson(restored.feed());
      }
      void checkDelivery(Entry item, Entry target) {
        final snapshot = sessions[target.authorId]!.board!;
        final saved = snapshot.entries[item.id]!;
        expect(saved.replyTo, target.id);
        expect(saved.parent, target.parent);
        expect(saved.heard, item.heard);
        expect(saved.body, item.body);
        expect(Heard.validate(saved.body), saved.body);
        expect(Heard.copiesSource(saved.body, target.body), isFalse);
        for (final session in sessions.entries) {
          final alerts = session.value.activity.where(
            (event) =>
                event['post'] == item.id &&
                event['kind'] == 'reply' &&
                event['actor'] == item.authorId,
          );
          expect(alerts, hasLength(session.key == target.authorId ? 1 : 0));
        }
      }

      var nested = 0;
      final pending = <String>[];
      for (final note in notes) {
        final original = board.entries[note.replyTo]!;
        final source = board.entries[original.replyTo ?? original.parent]!;
        expect(note.authorId, source.authorId);
        expect(original.authorId, isNot(note.authorId));
        checkDelivery(note, original);
        final answers = revisions.where((e) => e.replyTo == note.id);
        if (answers.isEmpty) {
          pending.add(original.authorId);
          expect(original.isVoice, isTrue);
          continue;
        }
        final answer = answers.single;
        expect(answer.authorId, original.authorId);
        expect(Heard.copiesSource(answer.body, original.body), isFalse);
        checkDelivery(answer, note);
        if (source.parent != null) {
          nested++;
          final host = board.entries[source.parent]!.authorId;
          expect({source.authorId, original.authorId}, isNot(contains(host)));
        }
      }
      expect(nested, 1);
      expect(pending, [world.viewer]);
    },
  );

  test(
    'Every story, reply and quotation resolves to an earlier visible turn',
    () {
      expect(board.topicCounts.keys, unorderedEquals(topicIds));
      expect(board.entries, hasLength(world.posts.length));
      final now = DateTime.parse(world.now());
      for (final row in board.entries.values) {
        expect(row.created.isBefore(now), isTrue);
        expect(row.replyTargetUnavailable || row.quoteUnavailable, isFalse);
        for (final id in [
          row.parent,
          row.replyTo,
          row.quoteId,
        ].whereType<String>()) {
          final prev = board.entries[id]!;
          expect(prev.created.isBefore(row.created), isTrue);
          if (id == row.replyTo) expect(prev.parent, row.parent);
        }
      }
      final effects = board.entries.values.where((e) => e.publicEffect != null);
      expect(
        effects.map((e) => e.publicEffect).toSet(),
        unorderedEquals(ImpactKind.values),
      );
      expect(effects.any((e) => e.authorId == world.viewer), isTrue);
      expect(
        effects.any(
          (e) => board.entries[e.replyTo ?? e.parent]!.authorId == world.viewer,
        ),
        isTrue,
      );
      for (final who in people) {
        final replies = board.entries.values.where(
          (e) => e.authorId == who && e.parent != null,
        );
        expect(
          replies.map((e) => e.parent).toSet().length,
          greaterThanOrEqualTo(2),
        );
      }
    },
  );

  test('Dialogue, reflection and practice filters have explicit examples', () {
    final rows = board.entries.values;
    final styles = rows
        .map((e) => e.replyStyle)
        .whereType<ReplyStyle>()
        .toSet();
    expect(styles, unorderedEquals(ReplyStyle.values));
    final echo = rows.where((e) => e.understanding != null);
    expect(
      echo.map((e) => e.understanding).toSet(),
      unorderedEquals(Understanding.values),
    );
    expect(
      echo.any(
        (q) =>
            q.understanding == Understanding.check &&
            board.entries[q.replyTo ?? q.parent]!.authorId == world.viewer &&
            !echo.any((answer) => answer.replyTo == q.id),
      ),
      isTrue,
    );
    final attempts = board.threads.where((e) => e.practice != null);
    expect(
      attempts.map((e) => e.practice!.kind).toSet(),
      unorderedEquals(PracticeKind.values),
    );
    expect(
      attempts
          .map((e) => board.entries[e.quoteId]!.authorId == e.authorId)
          .toSet(),
      {true, false},
    );
    for (final entry in attempts) {
      expect(board.entries[entry.quoteId]!.move, isNotNull);
    }
    final moves = rows.where((e) => e.move != null);
    expect(moves.map((e) => e.move).toSet(), unorderedEquals(FirstMove.values));
    expect(
      moves.any(
        (a) => moves.any(
          (b) =>
              a.authorId == b.authorId &&
              a.parent == b.parent &&
              a.replyTo == b.replyTo &&
              a.move != b.move,
        ),
      ),
      isTrue,
    );
    expect(
      rows.any(
        (u) =>
            u.outcome != null &&
            u.authorId == board.entries[u.parent]!.authorId &&
            u.replyTo != null,
      ),
      isTrue,
    );
    expect(
      board.threads.any((e) => e.quoteId != null && e.practice == null),
      isTrue,
    );
  });

  test(
    'Check-ins have exact speakers, an optional answer and a private reminder',
    () {
      final rows = board.entries.values;
      final questions = rows.where((e) => e.checkIn == CheckIn.ask);
      final updates = rows.where((e) => e.checkIn == CheckIn.update);
      final me = people.first;
      final incoming = questions.singleWhere((q) => q.authorId == people[1]);
      expect(incoming.replyTo, isNull);
      expect(board.entries[incoming.parent]!.authorId, me);
      expect(updates.any((u) => u.replyTo == incoming.id), isFalse);
      expect(
        state.activity.any(
          (event) => event['kind'] == 'reply' && event['post'] == incoming.id,
        ),
        isTrue,
      );

      final sent = questions.singleWhere((q) => q.authorId == me);
      final source = board.entries[sent.replyTo]!;
      expect(source.authorId, people[2]);
      expect(source.parent, sent.parent);
      final answer = updates.singleWhere((u) => u.replyTo == sent.id);
      expect(answer.authorId, source.authorId);
      expect(answer.parent, sent.parent);
      expect(
        state.activity.any(
          (event) => event['kind'] == 'reply' && event['post'] == answer.id,
        ),
        isTrue,
      );

      final ownUpdate = updates.singleWhere((u) => u.authorId == me);
      final original = questions.singleWhere((q) => q.id == ownUpdate.replyTo);
      expect(original.authorId, people[3]);
      expect(board.entries[original.parent]!.authorId, me);

      final savedForLater = state.later.single;
      expect(board.entries[savedForLater]!.authorId, people[3]);
      expect(state.saved, isNot(contains(savedForLater)));
      expect(
        questions.any((q) => (q.replyTo ?? q.parent) == savedForLater),
        isFalse,
      );
      final restored = LocalWorld.decode(world.encode());
      for (final id in people.skip(1)) {
        restored.useExample(id);
        final other = LiveState.fromJson(restored.feed());
        expect(other.later, isEmpty);
      }
      restored.useExample(me);
      expect(LiveState.fromJson(restored.feed()).later, {savedForLater});
    },
  );

  test(
    'The latest reply is open and completed splits return to their own speakers',
    () {
      final rows = board.entries.values;
      final splits = rows.where((e) => e.ground == Ground.split);
      final returns = rows.where((e) => e.ground == Ground.follow);
      expect(splits, hasLength(3));
      expect(returns, hasLength(2));
      for (final split in splits) {
        final source = board.entries[split.replyTo ?? split.parent]!;
        expect(source.authorId, isNot(split.authorId));
        expect(split.replyStyle, ReplyStyle.disagree);
        final parts = split.body.split('\n\n');
        expect(parts, hasLength(2));
        expect(parts.first, isNot(parts.last));
        for (final part in parts) {
          expect(part.runes.length, inInclusiveRange(6, 299));
        }
        final responses = returns.where((e) => e.replyTo == split.id);
        if (split.authorId == people[3]) {
          expect(source.authorId, world.viewer);
          expect(source.parent, isNull);
          expect(responses, isEmpty);
          expect(rows.any((e) => e.created.isAfter(split.created)), isFalse);
          expect(
            state.activity.any(
              (e) => e['kind'] == 'reply' && e['post'] == split.id,
            ),
            isTrue,
          );
          continue;
        }
        final response = responses.single;
        expect(response.authorId, source.authorId);
        expect(response.parent, split.parent);
        if (split.authorId == world.viewer) {
          expect(split.replyTo, isNotNull);
          expect(source.parent, split.parent);
          expect(source.authorId, isNot(board.entries[split.parent]!.authorId));
        } else {
          expect(source.parent, isNull);
        }
      }
      final restored = LocalWorld.decode(world.encode());
      final replay = LiveState.fromJson(restored.feed()).board!;
      for (final e in [...splits, ...returns]) {
        expect(replay.entries[e.id]!.ground, e.ground);
        expect(replay.entries[e.id]!.body, e.body);
      }
    },
  );

  test(
    'New local members can respond immediately and switch to the recipient',
    () {
      final story = board.threads.first, waiting = board.threads[1];
      expect(story.authorId, people[1]);
      expect(board.replies[story.id]!.single.publicEffect, isNotNull);
      expect(waiting.invitesMoves, isTrue);
      expect(waiting.hasPeerReply, isFalse);
      final id = world.uuid();
      world.mutate({
        'op': 'publish',
        'viewer': world.viewer,
        'kind': 'reply',
        'id': id,
        'topic': story.topic,
        'parent': story.id,
        'intent': 'effectSupport',
        'body': 'دايما بتكسف أرفض. حكايتك شجعتني أقول محتاج إيه.',
      });
      world.useExample(story.authorId);
      world = LocalWorld.decode(world.encode());
      expect(world.viewer, story.authorId);
      expect(world.examples, people);
      final switched = LiveState.fromJson(world.feed());
      expect(switched.activity.first['post'], id);
      expect(switched.activity.first['actor'], people.first);
      expect(switched.board!.entries[id]!.publicEffect, ImpactKind.support);
      expect(
        switched.board!.myImpacts.keys,
        isNot(contains('post:${story.id}')),
      );
      expect(switched.saved.intersection(state.saved), isEmpty);
      expect(world.seedExamples, throwsStateError);
      expect(LocalWorld.seeded().posts.containsKey(id), isFalse);
    },
  );
}
