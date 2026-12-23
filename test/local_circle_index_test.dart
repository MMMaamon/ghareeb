import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/circle.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

Json _member(String id) => {
  'id': id,
  'name': 'unsearchable-$id',
  'avatar': 2,
  'points': 0,
  'created_at': '2026-12-19T00:00:00Z',
};

Json _row(
  String id,
  String author,
  int minute, {
  String? parent,
  String? to,
  String? quote,
  String? body,
  String topic = 'work',
}) => {
  'id': id,
  'author_id': author,
  'parent_id': parent,
  'reply_to': to,
  'quote_id': quote,
  'topic': topic,
  'kind': parent == null ? 'story' : 'reply',
  'body': body ?? 'Words of $id',
  'created_at': DateTime.utc(2026, 12, 20, 8, minute).toIso8601String(),
  'helpful': 0,
  'voted': false,
};

Community _board(List<Json> entries, {String? blocked, bool signedIn = true}) =>
    Community.fromJson({
      if (signedIn) 'me': _member('me'),
      'members': [
        for (final id in ['host', 'peer', 'writer']) _member(id),
      ],
      if (blocked != null) 'blocked': [_member(blocked)],
      'posts': entries,
    });

List<String> _ids(List<Entry> rows) => rows.map((e) => e.id).toList();

void main() {
  test(
    'A return must answer the selected words within the same two-person branch',
    () {
      final b = _board([
        _row('root', 'host', 1),
        _row('post', 'writer', 2, parent: 'root'),
        _row('sibling', 'host', 3, parent: 'root'),
        _row('other', 'peer', 4, parent: 'root', to: 'post'),
        _row('aside', 'writer', 5, parent: 'root', to: 'other'),
        _row('feedback', 'host', 6, parent: 'root', to: 'post'),
        _row('self', 'host', 7, parent: 'root', to: 'feedback'),
        _row('return', 'writer', 8, parent: 'root', to: 'feedback'),
        _row('new', 'host', 9, parent: 'root', to: 'post'),
      ]);
      final ix = CircleIndex(b);
      final post = conversationAfter78(b, ix, b.entries['post']!);
      expect(post?.answer.id, 'feedback');
      expect(post?.back?.id, 'return');
      final root = conversationAfter78(b, ix, b.entries['root']!);
      expect(root?.answer.id, 'post');
      expect(root?.back?.id, 'feedback');
      expect(conversationAfter78(b, ix, b.entries['return']!), isNull);
    },
  );

  test(
    'No phantom follow-ups from blocks, missing links or previous snapshots',
    () {
      final rows = [
        _row('a', 'host', 1),
        _row('b', 'writer', 2, parent: 'a'),
        _row('c', 'host', 3, parent: 'a', to: 'b'),
      ];
      final full = _board(rows);
      final partial = _board(rows.take(2).toList());
      final single = conversationAfter78(
        partial,
        CircleIndex(partial),
        partial.entries['a']!,
      );
      expect(single?.answer.id, 'b');
      expect(single?.back, isNull);
      expect(
        conversationAfter78(partial, CircleIndex(partial), full.entries['a']!),
        isNull,
      );
      for (final b in [
        _board(rows, blocked: 'writer'),
        _board([rows.first, rows.last]),
        _board(rows, signedIn: false),
      ]) {
        expect(
          conversationAfter78(
            b,
            CircleIndex(b),
            b.entries['a'] ?? full.entries['a']!,
          ),
          isNull,
        );
      }
    },
  );

  test(
    'Following interleaves exact replies and posts without losing context',
    () {
      final board = _board([
        _row('nested', 'writer', 6, parent: 'root', to: 'comment'),
        _row('comment', 'me', 5, parent: 'root', body: 'A private search term'),
        _row('root', 'host', 1),
        _row('direct', 'writer', 3, parent: 'root'),
        _row('post', 'writer', 4),
        _row('sameTime', 'peer', 4),
      ]);
      final index = CircleIndex(board);
      final all = {'writer', 'peer', 'me'};
      expect(_ids(index.feed(all)), ['nested', 'post', 'sameTime', 'direct']);
      expect(_ids(index.feed(all, postsOnly: true)), ['post', 'sameTime']);
      expect(_ids(index.feed(all, repliesOnly: true)), ['nested', 'direct']);
      expect(_ids(index.feed(all, person: 'peer')), ['sameTime']);
      expect(index.feed({'writer'}, person: 'peer'), isEmpty);
      expect(index.feed(all, repliesOnly: true, postsOnly: true), isEmpty);
      expect(_ids(index.feed(all, query: '  nEsTeD ')), ['nested']);
      expect(index.feed(all, query: 'private search term'), isEmpty);
      expect(index.feed(all, query: 'unsearchable'), isEmpty);
      expect(
        index.contextFor(board.entries['direct']!),
        same(board.entries['root']),
      );
      expect(
        index.contextFor(board.entries['nested']!),
        same(board.entries['comment']),
      );
      expect(index.contextFor(board.entries['post']!), isNull);
    },
  );

  test('A selected turn stays first and different roots supply the rest', () {
    final index = CircleIndex(
      _board([
        _row('one', 'writer', 1),
        _row('aside', 'writer', 6, parent: 'one'),
        _row('two', 'host', 2),
        _row('interaction', 'writer', 3, parent: 'two'),
        _row('three', 'writer', 4, topic: 'life'),
        _row('four', 'writer', 5),
        _row('mine', 'me', 8),
        _row('mine-too', 'me', 9),
      ]),
    );
    expect(index.people, ['writer']);
    expect(_ids(index.examples('writer', anchor: 'one')), [
      'one',
      'interaction',
      'three',
    ]);
    expect(index.examples('writer', anchor: 'aside').first.id, 'aside');
    expect(index.examples('writer', anchor: 'two'), isEmpty);
    expect(index.examples('writer', anchor: 'gone'), isEmpty);
    expect(index.examples('me'), isEmpty);
  });

  test('One thread alone does not establish a second example', () {
    final index = CircleIndex(
      _board([
        _row('root', 'writer', 0),
        _row('chat', 'peer', 1, parent: 'root'),
        _row('comment', 'writer', 2, parent: 'root', to: 'chat'),
        _row('reply', 'writer', 3, parent: 'root'),
      ]),
    );
    expect(index.people, isEmpty);
    expect(index.examples('writer'), isEmpty);
    expect(index.feed({'writer'}), hasLength(3));
  });

  test(
    'Hidden and blocked context removes downstream replies and quotations',
    () {
      final rows = [
        _row('root', 'host', 1),
        _row('missing', 'peer', 2, parent: 'root'),
        _row('mid', 'writer', 3, parent: 'root', to: 'missing'),
        _row('child', 'host', 4, parent: 'root', to: 'mid'),
        _row('quote', 'writer', 5, topic: 'life', quote: 'child'),
        _row('later', 'host', 6, topic: 'life', parent: 'quote'),
        _row('safe', 'writer', 7),
      ];
      final board = _board(rows);
      final first = CircleIndex(board);
      expect(first.visible('later'), isTrue);
      expect(first.contextFor(board.entries['quote']!), isNull);
      expect(first.feed({'writer'}, query: 'child'), isEmpty);
      for (final next in [
        _board(rows, blocked: 'peer'),
        _board(rows.where((e) => e['id'] != 'missing').toList()),
        _board([
          for (final row in rows)
            if (row['id'] == 'mid')
              {...row, 'reply_target_unavailable': true}
            else
              row,
        ]),
      ]) {
        final index = CircleIndex(next);
        for (final id in ['mid', 'child', 'quote', 'later']) {
          expect(index.visible(id), isFalse, reason: id);
        }
        expect(index.contextFor(board.entries['mid']!), isNull);
        expect(index.people, isEmpty);
        expect(_ids(index.feed({'writer', 'host'})), ['safe', 'root']);
      }
    },
  );

  test('Wrong topic, cycles, bad dates and unavailable quotes fail closed', () {
    final index = CircleIndex(
      _board([
        _row('root', 'host', 3),
        _row('wrong', 'writer', 4, parent: 'root', topic: 'money'),
        _row('early', 'writer', 2, parent: 'root'),
        _row('cycle-a', 'writer', 7, parent: 'root', to: 'cycle-b'),
        _row('cycle-b', 'writer', 8, parent: 'root', to: 'cycle-a'),
        _row('absent', 'writer', 9, quote: 'deleted'),
        {..._row('hidden', 'writer', 10), 'quote_unavailable': true},
        _row('off', 'writer', 11, parent: 'hidden'),
        {..._row('invalid', 'writer', 12, parent: 'root'), 'passage': 999},
        _row('tie', 'writer', 3, parent: 'root'),
        _row('valid', 'writer', 13, parent: 'root'),
      ]),
    );
    expect(_ids(index.feed({'writer'})), ['valid']);
    expect(index.people, isEmpty);
  });

  test('A fresh snapshot never resolves an older entry with a reused id', () {
    final rows = [
      _row('root', 'host', 1),
      _row('peer', 'writer', 2, parent: 'root'),
      _row('other', 'writer', 3),
    ];
    final first = _board(rows);
    final next = _board(rows);
    final index = CircleIndex(next);
    expect(index.contextFor(first.entries['peer']!), isNull);
    expect(index.contextFor(next.entries['peer']!), isNotNull);
    final signedOut = CircleIndex(_board(rows, signedIn: false));
    expect(signedOut.feed({'writer'}), isEmpty);
    expect(signedOut.people, isEmpty);
    expect(signedOut.visible('other'), isFalse);
  });

  test(
    'An old anchor survives a long nested discussion and many newer roots',
    () {
      final rows = [
        _row('root', 'host', 1),
        for (var i = 0; i < 1500; i++)
          _row(
            'r$i',
            'writer',
            i + 2,
            parent: 'root',
            to: i == 0 ? null : 'r${i - 1}',
          ),
        for (var i = 0; i < 30; i++) _row('new$i', 'writer', 1502 + i),
      ];
      final index = CircleIndex(_board(rows.reversed.toList()));
      expect(index.feed({'writer'}, repliesOnly: true), hasLength(1500));
      expect(_ids(index.examples('writer', anchor: 'r1499')), [
        'r1499',
        'new29',
        'new28',
      ]);
      expect(_ids(index.examples('writer', anchor: 'new0')), [
        'new0',
        'r0',
        'new29',
      ]);
    },
  );

  test('Each seeded persona can explore other people after a reload', () {
    final w = LocalWorld.decode(LocalWorld.seeded().encode());
    for (final viewer in w.examples) {
      w.useExample(viewer);
      final board = Community.fromJson(w.feed());
      final index = CircleIndex(board);
      expect(index.people.toSet(), w.examples.toSet()..remove(viewer));
      for (final person in index.people) {
        final rows = index.examples(person);
        expect(rows, hasLength(3));
        expect(rows.map((e) => e.parent ?? e.id).toSet(), hasLength(3));
        expect(rows.every((e) => e.authorId == person), isTrue);
        expect(
          rows.any(
            (e) => e.parent != null && index.contextFor(e)?.authorId != person,
          ),
          isTrue,
        );
      }
    }
  });
  test(
    'Another exchange needs a different thread, partner and visible target',
    () {
      final entries = [
        _row('first', 'host', 0),
        _row('anchor', 'writer', 1, parent: 'first'),
        _row('second', 'peer', 2),
        _row('exact', 'writer', 3, parent: 'second'),
        _row('host-again', 'host', 4),
        _row('same-partner', 'writer', 5, parent: 'host-again'),
        _row('self', 'writer', 6, parent: 'second', to: 'exact'),
        _row('same-thread', 'peer', 7, parent: 'first'),
        _row('sibling', 'writer', 8, parent: 'first', to: 'same-thread'),
        _row('me-too', 'me', 9),
        _row('to-viewer', 'writer', 10, parent: 'me-too'),
        _row('broken', 'writer', 11, parent: 'second', to: 'gone'),
        _row('linked', 'peer', 12, quote: 'anchor'),
        _row('repeated', 'writer', 13, parent: 'linked'),
      ];
      final b = _board(entries.reversed.toList());
      final index = CircleIndex(b);
      final anchor = b.entries['anchor']!;
      final other = index.anotherExchange(anchor)!;
      expect(other.source.id, 'second');
      expect(other.reply.id, 'exact');
      expect(index.anotherExchange(b.entries['me-too']!), isNull);
      final after = _board(entries, blocked: 'peer');
      final updated = CircleIndex(after);
      expect(updated.anotherExchange(anchor), isNull);
      expect(updated.anotherExchange(after.entries['anchor']!), isNull);
      final removed = _board(
        entries.where((e) => e['id'] != 'second').toList(),
      );
      expect(
        CircleIndex(removed).anotherExchange(removed.entries['anchor']!),
        isNull,
      );
    },
  );

  test(
    'A new example quotes the direct speaker inside a nested conversation',
    () {
      final b = _board([
        _row('first', 'writer', 0),
        _row('second', 'host', 1),
        _row('speaker', 'peer', 2, parent: 'second'),
        _row('response', 'writer', 3, parent: 'second', to: 'speaker'),
      ]);
      final pair = CircleIndex(b).anotherExchange(b.entries['first']!)!;
      expect(pair.source.id, 'speaker');
      expect(pair.reply.id, 'response');
    },
  );
}
