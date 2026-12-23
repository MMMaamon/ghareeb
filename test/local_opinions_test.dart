import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/circle.dart';
import 'package:ghareeb/community/opinions.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

DateTime _at(int minute) => DateTime.utc(2026, 12, 20, 8, minute);

Json _member(String id) => {
  'id': id,
  'name': 'alias-$id',
  'avatar': 1,
  'points': 0,
  'created_at': _at(0).toIso8601String(),
};

Json _row(
  String id,
  String by,
  int minute, {
  String? root,
  String? to,
  String? intent,
  String? quote,
}) => {
  'id': id,
  'author_id': by,
  'kind': root == null ? 'story' : 'reply',
  'topic': 'work',
  'intent': intent,
  'parent_id': root,
  'reply_to': to,
  'quote_id': quote,
  'body': 'Words of $id',
  'created_at': _at(minute).toIso8601String(),
  'helpful': 0,
  'voted': false,
};

Community _board(List<Json> rows, {String? blocked, bool signedIn = true}) =>
    Community.fromJson({
      if (signedIn) 'me': _member('me'),
      'members': [
        for (final id in ['host', 'a', 'b', 'c']) _member(id),
      ],
      if (blocked != null) 'blocked': [_member(blocked)],
      'posts': rows,
      'post_intents': true,
    });

OpinionIndex _index(Community board) => OpinionIndex(board, CircleIndex(board));

List<String> _ids(Iterable<Entry> rows) => rows.map((e) => e.id).toList();

void main() {
  test('The last direct reply per other author wins, regardless of votes', () {
    final board = _board([
      _row('old', 'a', 1, root: 'root')..['helpful'] = 300,
      _row('other', 'b', 2, root: 'root'),
      _row('latest', 'a', 3, root: 'root'),
      _row('own', 'host', 4, root: 'root'),
      _row('back', 'host', 5, root: 'root', to: 'old'),
      _row('root', 'host', 0),
    ]);
    final index = _index(board);
    expect(_ids(index.topics), ['root']);
    expect(_ids(index.responses('root')), ['latest', 'other']);
    expect(index.returns('old')?.id, 'back');
    expect(index.returns('latest'), isNull);
    expect(index.newest('root'), _at(3));
    expect(index.targetFor('own'), same(board.entries['root']));
    expect(index.targetFor('root'), isNull);
    expect(() => index.topics.clear(), throwsUnsupportedError);
    expect(() => index.responses('root').clear(), throwsUnsupportedError);
  });

  test('Nested replies belong to the comment, not the discussion host', () {
    final index = _index(
      _board([
        _row('root', 'host', 0),
        _row('comment', 'a', 1, root: 'root'),
        _row('one', 'me', 2, root: 'root', to: 'comment'),
        _row('two', 'c', 3, root: 'root', to: 'comment'),
        _row('back', 'a', 4, root: 'root', to: 'one'),
        _row('back2', 'a', 5, root: 'root', to: 'one'),
        _row('hostAside', 'host', 6, root: 'root', to: 'one'),
        _row('continuation', 'c', 7, root: 'root', to: 'two'),
      ]),
    );
    expect(_ids(index.responses('root')), ['comment']);
    expect(_ids(index.responses('comment')), ['two', 'one']);
    expect(index.targetFor('two')?.id, 'comment');
    expect(index.returns('one')?.id, 'back2');
    expect(index.returns('two'), isNull);
    expect(index.newest('comment'), _at(5));
    expect(index.newest('root'), _at(1));
    expect(_ids(index.topics), ['one', 'comment']);
  });

  test('Stable tie order and only exact returns promote an older topic', () {
    final rows = [
      for (final id in ['x', 'y', 'z']) ...[
        _row(id, 'host', 0),
        _row('${id}3', 'a', 1, root: id),
        _row('${id}2', 'b', 1, root: id),
        _row('${id}1', 'a', 1, root: id),
      ],
      _row('return', 'host', 3, root: 'z', to: 'z2'),
      _row('unrelated', 'c', 4, root: 'x', to: 'x1'),
    ];
    for (final order in [rows, rows.reversed.toList()]) {
      final index = _index(_board(order));
      expect(_ids(index.topics), ['z', 'x', 'y']);
      expect(_ids(index.responses('z')), ['z1', 'z2']);
      expect(index.newest('z'), _at(3));
      expect(index.newest('x'), _at(1));
    }
  });

  test(
    'A single voice, an own update and listen-only threads are not comparisons',
    () {
      final rows = [
        _row('a', 'a', 0),
        _row('first', 'b', 1, root: 'a'),
        _row('second', 'b', 2, root: 'a'),
        _row('myUpdate', 'a', 3, root: 'a'),
        _row('quiet', 'a', 4, intent: 'listen'),
        _row('b', 'b', 5, root: 'quiet'),
        _row('c', 'c', 6, root: 'quiet'),
        _row('deeper', 'host', 7, root: 'quiet', to: 'c'),
      ];
      final index = _index(_board(rows));
      expect(index.topics, isEmpty);
      expect(index.canInvite('a'), isTrue);
      expect(index.canInvite('first'), isTrue);
      expect(index.newest('first'), _at(1));
      expect(_ids(index.responses('a')), ['second']);
      for (final id in ['quiet', 'b', 'c', 'deeper', 'missing']) {
        expect(index.canInvite(id), isFalse);
        expect(index.responses(id), isEmpty);
      }
      expect(index.targetFor('deeper')?.id, 'c');
      expect(_index(_board(rows, signedIn: false)).canInvite('a'), isFalse);
    },
  );

  test(
    'Redacted, cyclic and detached targets do not fall back to the host',
    () {
      final rows = [
        _row('root', 'host', 0),
        _row('other', 'a', 1),
        _row('first', 'a', 1, root: 'root'),
        _row('wrong', 'b', 2, root: 'other', to: 'first'),
        _row('lost', 'b', 3, root: 'root', to: 'missing'),
        _row('descendant', 'c', 4, root: 'root', to: 'lost'),
        _row('future', 'b', 4, root: 'root', to: 'later'),
        _row('later', 'a', 5, root: 'root', to: 'future'),
        _row('badTime', 'c', 0, root: 'root'),
        _row('redacted', 'b', 3, root: 'root')
          ..['reply_target_unavailable'] = true,
        _row('brokenQuote', 'b', 5, quote: 'lost'),
        _row('hidden', 'b', 6, root: 'brokenQuote'),
        _row('topicMismatch', 'b', 4, root: 'root')..['topic'] = 'life',
        _row('unavailable', 'a', 4)..['quote_unavailable'] = true,
      ];
      final index = _index(_board(rows));
      expect(index.topics, isEmpty);
      expect(_ids(index.responses('root')), ['first']);
      for (final row in rows.skip(3)) {
        final id = row['id'] as String;
        expect(index.targetFor(id), isNull, reason: id);
        expect(index.canInvite(id), isFalse, reason: id);
        expect(index.returns(id), isNull, reason: id);
      }
    },
  );

  test('Changing the viewer removes blocked ancestors, quotes and returns', () {
    final rows = [
      _row('root', 'host', 0),
      _row('first', 'a', 1, root: 'root'),
      _row('second', 'b', 2, root: 'root'),
      _row('back', 'host', 3, root: 'root', to: 'first'),
      _row('linked', 'b', 4, quote: 'first'),
      _row('nested', 'c', 5, root: 'linked'),
    ];
    expect(_ids(_index(_board(rows)).topics), ['root']);
    final index = _index(_board(rows, blocked: 'a'));
    expect(index.topics, isEmpty);
    expect(_ids(index.responses('root')), ['second']);
    expect(index.returns('first'), isNull);
    expect(index.canInvite('linked'), isFalse);
    expect(index.targetFor('nested'), isNull);
  });

  test('A deep chain is not recursively traversed or flattened into peers', () {
    const depth = 2000;
    final rows = [
      _row('root', 'host', 0),
      for (int i = 1; i <= depth; i++)
        _row(
          'r$i',
          i.isOdd ? 'a' : 'b',
          i,
          root: 'root',
          to: i == 1 ? null : 'r${i - 1}',
        ),
      _row('side', 'c', depth + 1, root: 'root', to: 'r1999'),
    ];
    final index = _index(_board(rows.reversed.toList()));
    expect(_ids(index.topics), ['r1999']);
    expect(_ids(index.responses('r1999')), ['side', 'r2000']);
    expect(index.targetFor('r2000')?.id, 'r1999');
    expect(index.returns('r1998')?.id, 'r1999');
  });

  test(
    'Seeded sessions retain both root and nested comparisons after reload',
    () {
      final world = LocalWorld.decode(LocalWorld.seeded().encode());
      for (final viewer in world.examples) {
        world.useExample(viewer);
        final board = Community.fromJson(world.feed());
        final index = _index(board);
        expect(index.topics.any((topic) => topic.parent == null), isTrue);
        expect(index.topics.any((topic) => topic.parent != null), isTrue);
        for (final topic in index.topics) {
          final answers = index.responses(topic.id);
          final people = answers.map((e) => e.authorId).toSet();
          expect(people.length, greaterThanOrEqualTo(2));
          expect(people.length, answers.length);
          expect(people, isNot(contains(topic.authorId)));
          for (final answer in answers) {
            expect(index.targetFor(answer.id), same(topic));
            if (index.returns(answer.id) case final back?) {
              expect(back.authorId, topic.authorId);
              expect(back.replyTo, answer.id);
            }
          }
        }
      }
    },
  );
}
