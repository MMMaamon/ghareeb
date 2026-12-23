import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/encounters.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Json _member(String id) => {
  'id': id,
  'name': id,
  'avatar': 0,
  'points': 0,
  'created_at': '2026-12-15T00:00:00Z',
};

Json _post(String id, String author, int minute, {String? root, String? to}) =>
    {
      'id': id,
      'author_id': author,
      'parent_id': root,
      'reply_to': to,
      'topic': 'work',
      'kind': root == null ? 'story' : 'reply',
      'body': 'Text of $id',
      'created_at': DateTime.utc(2026, 12, 19, 8, minute).toIso8601String(),
      'helpful': 0,
      'voted': false,
    };

Community _board(List<Json> posts, {String? blocked, bool signedIn = true}) =>
    Community.fromJson({
      if (signedIn) 'me': _member('me'),
      'members': [
        for (final id in ['host', 'writer', 'guest', 'ana', 'bob']) _member(id),
      ],
      'blocked': [if (blocked != null) _member(blocked)],
      'posts': posts,
    });

Encounter _focus(Community board) => encountersFor(
  board,
  'writer',
).singleWhere((e) => e.response.id == 'answer');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'An explicit reply takes its context and next turn from the same peer',
    () {
      final board = _board([
        _post('later', 'guest', 14, root: 'r', to: 'answer'),
        _post('earliest', 'guest', 10, root: 'r', to: 'answer'),
        _post('different-thread', 'guest', 8, root: 'other', to: 'answer'),
        _post('interjection', 'host', 7, root: 'r', to: 'answer'),
        _post('no-link', 'guest', 6, root: 'r'),
        _post('same-time', 'guest', 5, root: 'r', to: 'answer'),
        _post('too-early', 'guest', 3, root: 'r', to: 'answer'),
        _post('answer', 'writer', 5, root: 'r', to: 'question'),
        _post('question', 'guest', 2, root: 'r'),
        _post('other', 'guest', 1),
        _post('r', 'host', 1),
      ]);
      final row = encountersFor(board, 'writer').single;
      expect(row.root, same(board.entries['r']));
      expect(row.response, same(board.entries['answer']));
      expect(row.replyTo, same(board.entries['question']));
      expect(row.prompt, same(row.replyTo));
      expect(row.followUp, same(board.entries['earliest']));
    },
  );

  test('An undirected response needs an explicit linked follow-up too', () {
    final posts = [
      _post('r', 'host', 1),
      _post('answer', 'writer', 2, root: 'r'),
      _post('unrelated', 'host', 3, root: 'r'),
      _post('interjection', 'guest', 4, root: 'r', to: 'answer'),
    ];
    final row = encountersFor(_board(posts), 'writer').single;
    expect(row.prompt, same(row.root));
    expect(row.replyTo, isNull);
    expect(row.followUp, isNull);
    final linked = _board([
      ...posts,
      _post('direct', 'host', 5, root: 'r', to: 'answer'),
    ]);
    expect(encountersFor(linked, 'writer').single.followUp?.id, 'direct');
  });

  test('Thread owners may respond to others, never to themselves', () {
    final board = _board([
      _post('r', 'me', 1),
      _post('aside', 'me', 2, root: 'r'),
      _post('prompt', 'guest', 3, root: 'r'),
      _post('reply', 'me', 4, root: 'r', to: 'prompt'),
      _post('self', 'me', 5, root: 'r', to: 'reply'),
      _post('other', 'host', 6),
      _post('general', 'me', 7, root: 'other'),
      _post('self-again', 'me', 8, root: 'other', to: 'general'),
    ]);
    expect(encountersFor(board, 'me').map((e) => e.response.id), [
      'general',
      'reply',
    ]);
    expect(encountersFor(board, 'guest').single.followUp?.id, 'reply');
  });

  test(
    'A hidden, missing or cross-thread source falls back to general context',
    () {
      final rows = [
        _post('root', 'host', 1),
        _post('response', 'writer', 3, root: 'root', to: 'source'),
        _post('adjacent', 'host', 4, root: 'root'),
      ];
      final source = _post('source', 'guest', 2, root: 'root');
      for (final board in [
        _board([...rows, source], blocked: 'guest'),
        _board(rows),
        _board([
          ...rows,
          {...source, 'author_id': 'missing'},
        ]),
        _board([
          ...rows,
          _post('other', 'guest', 1),
          {...source, 'parent_id': 'other'},
        ]),
      ]) {
        final row = encountersFor(board, 'writer').single;
        expect(row.replyTo, isNull);
        expect(row.prompt.id, 'root');
        expect(row.followUp, isNull);
      }
    },
  );

  test(
    'Missing sessions, hidden authors and orphaned replies are excluded',
    () {
      final posts = [
        _post('r', 'host', 1),
        _post('reply', 'writer', 2, root: 'r'),
        _post('orphan', 'writer', 3, root: 'missing'),
      ];
      for (final board in [
        _board(posts, signedIn: false),
        _board(posts, blocked: 'host'),
        _board(posts, blocked: 'writer'),
        _board(posts.skip(1).toList()),
      ]) {
        expect(encountersFor(board, 'writer'), isEmpty);
      }
      expect(encountersFor(_board(posts), 'missing'), isEmpty);
    },
  );

  test(
    'One recent response per discussion precedes all repeats, with stable ties',
    () {
      final posts = [
        for (final id in ['a', 'b', 'c']) _post(id, 'host', 0),
        _post('b1', 'writer', 1, root: 'b'),
        _post('c2', 'writer', 2, root: 'c')..['helpful'] = 999,
        _post('a3', 'writer', 3, root: 'a'),
        _post('b4', 'writer', 4, root: 'b'),
        _post('a4', 'writer', 4, root: 'a'),
        _post('a5', 'writer', 5, root: 'a'),
      ];
      for (final input in [posts, posts.reversed.toList()]) {
        final rows = encountersFor(_board(input), 'writer');
        expect(rows.map((e) => e.response.id), [
          'a5',
          'b4',
          'c2',
          'a4',
          'a3',
          'b1',
        ]);
        expect(rows.clear, throwsUnsupportedError);
      }
    },
  );

  test('Parallel replies share the exact target, keep the latest per speaker '
      'and use stable ties, regardless of popularity or payload order', () {
    final posts = [
      _post('r', 'host', 0),
      _post('other', 'host', 0),
      _post('prompt', 'guest', 1, root: 'r'),
      _post('answer', 'writer', 2, root: 'r', to: 'prompt'),
      _post('old', 'ana', 3, root: 'r', to: 'prompt')..['helpful'] = 999,
      _post('host-answer', 'host', 4, root: 'r', to: 'prompt'),
      _post('a', 'ana', 5, root: 'r', to: 'prompt'),
      _post('b', 'bob', 5, root: 'r', to: 'prompt'),
      _post('z', 'ana', 5, root: 'r', to: 'prompt'),
      _post('aside', 'host', 6, root: 'r', to: 'a'),
      _post('direct', 'guest', 7, root: 'r', to: 'a'),
      _post('later', 'guest', 8, root: 'r', to: 'a'),
      _post('mine', 'me', 9, root: 'r', to: 'prompt'),
      _post('repeat', 'writer', 10, root: 'r', to: 'prompt'),
      _post('self', 'guest', 11, root: 'r', to: 'prompt'),
      _post('general', 'bob', 12, root: 'r'),
      _post('elsewhere', 'ana', 13, root: 'other', to: 'prompt'),
      _post('hidden', 'missing', 14, root: 'r', to: 'prompt'),
      _post('wrong-topic', 'ana', 15, root: 'r', to: 'prompt')
        ..['topic'] = 'family',
    ];
    for (final input in [posts, posts.reversed.toList()]) {
      final board = _board(input);
      final rows = parallelEncounters(board, _focus(board));
      expect(rows.map((row) => row.response.id), ['a', 'b', 'host-answer']);
      expect(rows.first.followUp, same(board.entries['direct']));
      expect(
        rows.every((row) => row.prompt == board.entries['prompt']),
        isTrue,
      );
      expect(rows.every((row) => row.root == board.entries['r']), isTrue);
      expect(rows.clear, throwsUnsupportedError);
    }
  });

  group('Second shared situation', () {
    final original = [
      _post('r', 'host', 0),
      _post('answer', 'writer', 1, root: 'r'),
      _post('peer', 'ana', 2, root: 'r'),
    ];
    final another = [
      _post('next', 'host', 3),
      _post('question', 'guest', 4, root: 'next'),
      _post('a', 'writer', 5, root: 'next', to: 'question'),
      _post('b', 'ana', 6, root: 'next', to: 'question'),
    ];
    final initial = _board(original);
    final first = _focus(initial);
    final second = parallelEncounters(initial, first).single;

    test('Keeps both speakers in order on a different shared prompt', () {
      final posts = [
        ...original,
        ...another,
        _post('aside', 'guest', 7, root: 'r'),
        _post('again', 'writer', 8, root: 'r', to: 'aside'),
        _post('also', 'ana', 9, root: 'r', to: 'aside'),
        _post('popular', 'bob', 10, root: 'next', to: 'question')
          ..['helpful'] = 999,
      ];
      for (final input in [posts, posts.reversed.toList()]) {
        final board = _board(input);
        final pair = nextSharedSituation(board, first, second)!;
        expect(pair.$1.prompt, same(board.entries['question']));
        expect(pair.$2.prompt, same(pair.$1.prompt));
        expect(pair.$1.response.id, 'a');
        expect(pair.$2.response.id, 'b');
        final reverse = nextSharedSituation(board, second, first)!;
        expect(reverse.$1.response.id, 'b');
        expect(reverse.$2.response.id, 'a');
      }
    });

    test('Rejects mixed prompts, redacted targets and stale pairs', () {
      final posts = [...original, ...another];
      final board = _board([
        ...posts,
        _post('mine', 'me', 7, root: 'r'),
        _post('also-mine', 'me', 8, root: 'next', to: 'question'),
      ]);
      final mine = encountersFor(
        board,
        'me',
      ).singleWhere((e) => e.root.id == 'r');
      expect(nextSharedSituation(board, first, first), isNull);
      expect(nextSharedSituation(board, first, mine), isNull);
      expect(nextSharedSituation(board, mine, second), isNull);
      for (final current in [
        initial,
        _board(posts, signedIn: false),
        for (final id in ['writer', 'ana', 'guest']) _board(posts, blocked: id),
        for (final id in ['answer', 'peer', 'question', 'a', 'b'])
          _board(posts.where((p) => p['id'] != id).toList()),
        for (final id in ['answer', 'peer'])
          _board([
            for (final p in posts)
              if (p['id'] == id) {...p, 'author_id': 'bob'} else p,
          ]),
        _board([
          ...original,
          ...another.take(3),
          _post('general', 'ana', 6, root: 'next'),
        ]),
      ]) {
        expect(nextSharedSituation(current, first, second), isNull);
      }
    });
  });

  test('General replies exclude directed replies, the host and the reader', () {
    final board = _board([
      _post('r', 'host', 0),
      _post('other', 'guest', 0),
      _post('answer', 'writer', 1, root: 'r'),
      _post('mine', 'me', 2, root: 'r'),
      _post('self', 'host', 3, root: 'r'),
      _post('general', 'guest', 4, root: 'r'),
      _post('direct', 'host', 5, root: 'r', to: 'general'),
      _post('nested', 'ana', 6, root: 'r', to: 'answer'),
      _post('elsewhere', 'bob', 7, root: 'other'),
    ]);
    final only = parallelEncounters(board, _focus(board)).single;
    expect(only.response.id, 'general');
    expect(only.prompt, same(board.entries['r']));
    expect(only.followUp?.id, 'direct');
  });

  test('A tail follows only the first strictly later turn by the opposite '
      'speaker at each fork and stops on a broken link', () {
    final posts = [
      _post('r', 'host', 0),
      _post('other', 'host', 0),
      _post('prompt', 'guest', 1, root: 'r'),
      _post('answer', 'writer', 2, root: 'r', to: 'prompt'),
      _post('follow', 'guest', 3, root: 'r', to: 'answer'),
      _post('early', 'writer', 2, root: 'r', to: 'follow'),
      _post('equal', 'writer', 3, root: 'r', to: 'follow'),
      _post('unlinked', 'writer', 4, root: 'r'),
      _post('outside', 'writer', 4, root: 'other', to: 'follow'),
      _post('third', 'host', 4, root: 'r', to: 'follow'),
      _post('same', 'guest', 4, root: 'r', to: 'follow'),
      _post('b', 'writer', 5, root: 'r', to: 'follow'),
      _post('a', 'writer', 5, root: 'r', to: 'follow'),
      _post('c', 'writer', 6, root: 'r', to: 'follow'),
      _post('fork', 'guest', 7, root: 'r', to: 'b'),
      _post('bridge', 'guest', 8, root: 'r', to: 'a'),
      _post('end', 'writer', 9, root: 'r', to: 'bridge'),
      _post('skip', 'ana', 10, root: 'r', to: 'end'),
      _post('unrelated', 'guest', 11, root: 'r', to: 'skip'),
    ];
    for (final input in [posts, posts.reversed.toList()]) {
      final board = _board(input);
      final focus = _focus(board);
      expect(focus.followUp?.id, 'follow');
      final tail = conversationTail(board, focus);
      expect(tail.map((entry) => entry.id), ['a', 'bridge', 'end']);
      expect(tail.clear, throwsUnsupportedError);
      final changed = _board(input.where((p) => p['id'] != 'bridge').toList());
      expect(
        conversationTail(changed, focus).single,
        same(changed.entries['a']),
      );
    }
  });

  test('Stale selections never reuse missing or re-attributed entries', () {
    final posts = [
      _post('r', 'host', 0),
      _post('prompt', 'guest', 1, root: 'r'),
      _post('answer', 'writer', 2, root: 'r', to: 'prompt'),
      _post('parallel', 'ana', 3, root: 'r', to: 'prompt'),
      _post('follow', 'guest', 4, root: 'r', to: 'answer'),
      _post('tail', 'writer', 5, root: 'r', to: 'follow'),
      _post('general', 'bob', 6, root: 'r'),
    ];
    final focus = _focus(_board(posts));
    for (final board in [
      _board(posts, signedIn: false),
      for (final id in ['host', 'writer', 'guest', 'me'])
        _board(posts, blocked: id),
      for (final id in ['r', 'prompt', 'answer'])
        _board(posts.where((p) => p['id'] != id).toList()),
      for (final id in ['r', 'prompt', 'answer'])
        _board([
          for (final p in posts)
            if (p['id'] == id) {...p, 'author_id': 'bob'} else p,
        ]),
    ]) {
      expect(parallelEncounters(board, focus), isEmpty);
      expect(conversationTail(board, focus), isEmpty);
    }
    final refresh = _board(posts);
    final current = parallelEncounters(refresh, focus).single;
    expect(current.root, same(refresh.entries['r']));
    expect(current.prompt, same(refresh.entries['prompt']));
    expect(current.response, same(refresh.entries['parallel']));
    expect(
      conversationTail(refresh, focus).single,
      same(refresh.entries['tail']),
    );
    expect(parallelEncounters(_board(posts, blocked: 'ana'), focus), isEmpty);
    final removed = _board(posts.where((p) => p['id'] != 'follow').toList());
    expect(conversationTail(removed, focus), isEmpty);
    expect(conversationTail(removed, _focus(removed)), isEmpty);
    final earlier = _board([
      ...posts,
      _post('earlier', 'guest', 3, root: 'r', to: 'answer'),
      _post('other-tail', 'writer', 4, root: 'r', to: 'earlier'),
    ]);
    expect(conversationTail(earlier, focus), isEmpty);
    expect(conversationTail(earlier, _focus(earlier)).single.id, 'other-tail');
  });

  test(
    'A hidden target leaves only a flag, never a new comparison with general replies',
    () {
      final directed = _post(
        'answer',
        'writer',
        4,
        root: 'r',
        to: 'private-id',
      );
      final posts = [
        _post('r', 'host', 0),
        _post('private-id', 'guest', 1, root: 'r'),
        _post('general', 'ana', 2, root: 'r'),
        _post('other', 'bob', 3, root: 'r'),
        directed,
      ];
      final hidden = _board(posts, blocked: 'guest');
      final row = _focus(hidden);
      expect(row.prompt.id, 'r');
      expect(row.replyTo, isNull);
      expect(row.response.replyTargetUnavailable, isTrue);
      expect(parallelEncounters(hidden, row), isEmpty);
      final general = encountersFor(hidden, 'ana').single;
      expect(general.response.replyTargetUnavailable, isFalse);
      expect(parallelEncounters(hidden, general).single.response.id, 'other');
      final view = visibleReplyLinks([directed]).single;
      expect(view, {
        ...(Json.of(directed)..remove('reply_to')),
        'reply_target_unavailable': true,
      });
      expect(directed['reply_to'], 'private-id');
      final restored = _focus(_board(posts));
      expect(restored.prompt.id, 'private-id');
      expect(restored.response.replyTargetUnavailable, isFalse);
    },
  );

  test('Withdrawal strips the target from current and recovery copies, '
      'preserving only an unavailable-context flag across reloads', () async {
    const legacy = 'ghareeb.demo.v1';
    const current = 'ghareeb.demo.v2';
    final directed = _post('answer', 'writer', 3, root: 'r', to: 'removed');
    SharedPreferences.setMockInitialValues({
      legacy: jsonEncode({
        'me': _member('me'),
        'members': [
          for (final id in ['host', 'writer', 'ana']) _member(id),
        ],
        'posts': [
          _post('r', 'host', 0),
          _post('removed', 'me', 1, root: 'r'),
          _post('general', 'ana', 2, root: 'r'),
          directed,
        ],
        'blocked': <String>[],
        'reports': <String, Object?>{},
      }),
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = DemoRepository(prefs);
    final original = _focus(Community.fromJson(await repo.load()));
    expect(original.response.replyTargetUnavailable, isFalse);
    expect(original.prompt.id, 'removed');
    await repo.mutate('gh_withdraw_local', {'p_post': 'removed'});
    await prefs.reload();
    for (final key in [legacy, current, '$current.previous']) {
      final saved = jsonDecode(prefs.getString(key)!) as Json;
      final posts = (saved['posts'] as List<dynamic>).cast<Json>();
      expect(jsonEncode(posts), isNot(contains('removed')));
      expect(posts.singleWhere((post) => post['id'] == 'answer'), {
        ...(Json.of(directed)..remove('reply_to')),
        'reply_target_unavailable': true,
      });
    }
    final board = Community.fromJson(await DemoRepository(prefs).load());
    final row = _focus(board);
    expect(row.prompt.id, 'r');
    expect(row.response.replyTo, isNull);
    expect(row.response.replyTargetUnavailable, isTrue);
    expect(parallelEncounters(board, row), isEmpty);
    expect(
      parallelEncounters(board, encountersFor(board, 'ana').single),
      isEmpty,
    );
  });

  test(
    'Demo snapshots drop blocked sources and withdrawn responses on reload',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final db = DemoRepository(prefs);
      await db.mutate('gh_join', {
        'p_avatar': 0,
        'p_alias': aliases.first,
        'p_birth': '1996-04-05',
      });
      await db.mutate('gh_publish', {
        'p_topic': 'work',
        'p_kind': 'reply',
        'p_parent': 't0',
        'p_reply_to': 't0-r0',
        'p_body': 'هجرّب الاقتراح ده',
      });
      Future<List<Encounter>> read() async =>
          encountersFor(Community.fromJson(await db.load()), 'me');
      final before = (await read()).single;
      expect(before.replyTo?.id, 't0-r0');
      await db.mutate('gh_block', {
        'p_member': before.prompt.authorId,
        'p_blocked': true,
      });
      final after = (await read()).single;
      expect(after.prompt.id, 't0');
      expect(after.response.replyTo, isNull);
      expect(after.response.replyTargetUnavailable, isTrue);
      await db.mutate('gh_withdraw_local', {'p_post': after.response.id});
      final reopened = Community.fromJson(await DemoRepository(prefs).load());
      expect(encountersFor(reopened, 'me'), isEmpty);
    },
  );
}
