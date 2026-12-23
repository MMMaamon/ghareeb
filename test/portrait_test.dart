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
  'created_at': '2026-12-01T00:00:00Z',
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
        for (final id in ['host', 'writer', 'guest']) _member(id),
      ],
      'blocked': [if (blocked != null) _member(blocked)],
      'posts': posts,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final thread = [
    _post('a', 'host', 0),
    _post('prompt', 'guest', 1, root: 'a'),
    _post('answer', 'writer', 2, root: 'a', to: 'prompt'),
    _post('follow', 'guest', 4, root: 'a', to: 'answer'),
    _post('return', 'writer', 5, root: 'a', to: 'follow'),
  ];

  test('Select the fullest exchange but order by latest valid response', () {
    final posts = [
      ...thread,
      _post('b', 'guest', 0),
      _post('b1', 'writer', 1, root: 'b'),
      _post('b2', 'writer', 2, root: 'b'),
      _post('b3', 'guest', 3, root: 'b', to: 'b2'),
      _post('b4', 'writer', 10, root: 'b')..['helpful'] = 900,
      _post('c', 'host', 0),
      _post('c1', 'writer', 1, root: 'c')..['helpful'] = 1000,
      _post('c3', 'writer', 11, root: 'c'),
      _post('c2', 'writer', 11, root: 'c'),
      _post('d', 'host', 0),
      _post('d1', 'writer', 11, root: 'd'),
      _post('aside', 'writer', 12, root: 'a'),
      _post('aside-reply', 'host', 13, root: 'a', to: 'aside'),
      _post('invalid', 'writer', 14, root: 'b', to: 'gone'),
    ];
    for (final ordered in [posts, posts.reversed.toList()]) {
      final board = _board(ordered);
      final rows = portraitFor(board, 'writer');
      expect(rows.map((row) => row.response.id), ['answer', 'c2', 'd1', 'b2']);
      expect(rows.first.prompt, same(board.entries['prompt']));
      expect(rows.first.followUp, same(board.entries['follow']));
      expect(rows.last.followUp, same(board.entries['b3']));
      expect(rows.clear, throwsUnsupportedError);
      final turns = portraitContinuations(board, rows);
      expect(turns, {'answer': board.entries['return']});
      expect(turns.clear, throwsUnsupportedError);
    }
  });

  test('Equal depth prefers the more recent exchange within the thread', () {
    final board = _board([
      ...thread,
      _post('another', 'writer', 6, root: 'a'),
      _post('second', 'host', 7, root: 'a', to: 'another'),
      _post('again', 'writer', 8, root: 'a', to: 'second'),
    ]);
    final row = portraitFor(board, 'writer').single;
    expect(row.response.id, 'another');
    expect(portraitContinuations(board, [row])['another']?.id, 'again');
  });

  test('A thread owner can answer a guest, never their own post', () {
    final board = _board([
      _post('r', 'me', 0),
      _post('aside', 'me', 1, root: 'r'),
      _post('question', 'guest', 2, root: 'r'),
      _post('answer', 'me', 3, root: 'r', to: 'question'),
      _post('self', 'me', 4, root: 'r', to: 'answer'),
      _post('other', 'me', 5),
      _post('mine', 'me', 6, root: 'other'),
    ]);
    final own = portraitFor(board, 'me').single;
    expect(own.prompt.id, 'question');
    expect(own.response.id, 'answer');
    expect(own.followUp, isNull);
    expect(portraitContinuations(board, [own]), isEmpty);
  });

  test('Missing, hidden or broken context never becomes a general reply', () {
    final original = portraitFor(_board(thread), 'writer');
    for (final board in [
      _board(thread, signedIn: false),
      for (final id in ['me', 'host', 'guest', 'writer'])
        _board(thread, blocked: id),
      for (final id in ['a', 'prompt', 'answer'])
        _board(thread.where((item) => item['id'] != id).toList()),
      _board([...thread.skip(1), _post('a', 'host', 2)]),
      _board(
        [...thread, _post('other', 'guest', 0)]
            .map(
              (post) => post['id'] == 'prompt'
                  ? {...post, 'parent_id': 'other'}
                  : post,
            )
            .toList(),
      ),
      for (final patch in [
        {'topic': 'family'},
        {'reply_to': 'missing'},
        {'reply_target_unavailable': true},
        {'author_id': 'missing'},
        {'created_at': thread[2]['created_at']},
      ])
        _board([
          for (final item in thread)
            if (item['id'] == 'prompt') {...item, ...patch} else item,
        ]),
    ]) {
      expect(portraitFor(board, 'writer'), isEmpty);
      expect(portraitContinuations(board, original), isEmpty);
    }
    final board = _board(thread);
    expect(portraitFor(board, 'missing'), isEmpty);
    expect(portraitContinuations(board, []), isEmpty);
  });

  test(
    'Recheck the selected branch after a refresh, including earlier forks',
    () {
      final original = portraitFor(_board(thread), 'writer');
      for (final board in [
        for (final id in ['follow', 'return'])
          _board(thread.where((item) => item['id'] != id).toList()),
        for (final id in ['prompt', 'follow', 'return'])
          _board([
            for (final item in thread)
              if (item['id'] == id) {...item, 'author_id': 'host'} else item,
          ]),
        _board([
          ...thread,
          _post('earlier', 'guest', 3, root: 'a', to: 'answer'),
          _post('different', 'writer', 6, root: 'a', to: 'earlier'),
        ]),
      ]) {
        expect(portraitContinuations(board, original), isEmpty);
      }
      final refresh = _board([
        ...thread,
        _post('another', 'host', 3, root: 'a', to: 'answer'),
        _post('later', 'guest', 5, root: 'a', to: 'answer'),
        _post('before', 'writer', 3, root: 'a', to: 'follow'),
        _post('same', 'writer', 4, root: 'a', to: 'follow'),
        _post('a-tie', 'writer', 5, root: 'a', to: 'follow'),
        _post('outside', 'host', 5, root: 'a', to: 'follow'),
      ]);
      final turns = portraitContinuations(refresh, original);
      expect(turns['answer'], same(refresh.entries['a-tie']));
      expect(
        turns['answer'],
        same(conversationTail(refresh, original.single).first),
      );
    },
  );

  test('Local demo shows the full exchange when a boundary was set', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = DemoRepository(await SharedPreferences.getInstance());
    await repo.mutate('gh_join', {
      'p_avatar': 0,
      'p_alias': aliases.first,
      'p_birth': '1996-04-05',
    });
    final board = Community.fromJson(await repo.load());
    final rows = portraitFor(board, 'm5');
    expect(rows.map((row) => row.response.id), ['t0-r1', 't4-r1', 't7-r1']);
    expect(rows.first.followUp?.id, 't0-r2');
    expect(rows.last.followUp?.id, 't7-r3');
    expect(portraitContinuations(board, rows), {
      't7-r1': board.entries['t7-r4'],
    });
    for (final memberId in board.members.keys) {
      final entries = portraitFor(board, memberId);
      final turns = portraitContinuations(board, entries);
      for (final row in entries) {
        expect(
          turns[row.response.id],
          same(conversationTail(board, row).firstOrNull),
        );
      }
    }
    await repo.mutate('gh_block', {'p_member': 'm3', 'p_blocked': true});
    final filtered = Community.fromJson(await repo.load());
    expect(portraitFor(filtered, 'm5').map((row) => row.root.id), ['t0', 't4']);
    expect(portraitContinuations(filtered, rows), isEmpty);
  });
}
