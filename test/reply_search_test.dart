import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/reply_search.dart';
import 'package:ghareeb/community/search.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';

Json _member(String id, String name) => {
  'id': id,
  'name': name,
  'avatar': 1,
  'points': 0,
  'created_at': '2026-03-01T00:00:00Z',
};

Json _post(
  String id,
  String author,
  String text,
  int day, {
  String? parent = 'root',
  String? quote,
}) => {
  'id': id,
  'body': text,
  'author_id': author,
  'topic': 'work',
  'kind': parent == null ? 'ask' : 'reply',
  'parent_id': parent,
  'reply_to': quote,
  'helpful': 0,
  'voted': false,
  'created_at': DateTime.utc(2026, 3, day).toIso8601String(),
};

Community _board({String? owner = 'self', String? blocked}) {
  final members = {
    'self': _member('self', 'قط هادئ 5816'),
    'host': _member('host', 'ثعلب فضولي 2937'),
    'peer': _member('peer', 'أرنب حالم ۱۲۳'),
  };
  return Community.fromJson({
    'me': members[owner],
    'members': members.values.toList(),
    'blocked': [if (blocked != null) members[blocked]!],
    'posts': [
      _post('c', 'self', 'مشروع مختلف', 4, quote: 'a'),
      _post('b', 'host', 'اختيار الألوان', 3),
      _post('a', 'peer', 'بِداية مـشروع صغير', 2),
      _post('root', 'host', 'في المبيعات', 1, parent: null),
      _post('other', 'peer', 'حكاية', 1, parent: null),
      _post('outside', 'self', 'مشروع بعيد', 2, parent: 'other'),
      _post('missing', 'unknown', 'مشروع مخفي', 3),
    ],
  });
}

void main() {
  test(
    'Mark original Arabic words without changing whitespace or punctuation',
    () {
      const text = '  أرنب  ۱۲۳، مـشرُوع  صغير 🦊';
      final spans = searchFragments(text, 'ارنب ١٢٣ مشروع').toList();
      expect(spans.map((s) => s.text).join(), text);
      expect(spans.where((s) => s.match).map((s) => s.text), [
        'أرنب',
        '۱۲۳،',
        'مـشرُوع',
      ]);
      expect(searchFragments(text, '؟').single, (text: text, match: false));
    },
  );
  test(
    'Finds each matching reply in the active order without sorting the board',
    () {
      final board = _board();
      final hits = findReplies(
        board,
        'root',
        query: 'مشروع',
        newestFirst: true,
      );
      expect(hits.map((r) => r.id), ['c', 'a']);
      expect(hits.first, same(board.entries['c']));
      expect(findReplies(board, 'root', query: '  ').map((r) => r.id), [
        'a',
        'b',
        'c',
      ]);
      expect(board.replies['root']!.map((r) => r.id), ['a', 'b', 'c']);
    },
  );

  test('All normalized terms must belong to one reply and its own author', () {
    final board = _board();
    expect(findReplies(board, 'root', query: '١٢٣، ارنب بدايه').single.id, 'a');
    expect(findReplies(board, 'root', query: 'الالوان 2937').single.id, 'b');
    for (final query in [
      'صغير قط',
      'صغير مختلف',
      'المبيعات',
      'بعيد',
      'مخفي',
      '؟ ـ',
    ]) {
      expect(findReplies(board, 'root', query: query), isEmpty, reason: query);
    }
  });

  test(
    'Host and mine are based on the current identities and compose with text',
    () {
      final board = _board();
      expect(
        findReplies(board, 'root', filter: ReplyFilter.host).single.id,
        'b',
      );
      expect(
        findReplies(board, 'root', filter: ReplyFilter.mine).single.id,
        'c',
      );
      expect(
        findReplies(board, 'root', filter: ReplyFilter.mine, query: 'صغير'),
        isEmpty,
      );
      expect(
        findReplies(
          _board(owner: 'host'),
          'root',
          filter: ReplyFilter.mine,
        ).single.id,
        'b',
      );
    },
  );

  test('Only current visible roots and members can supply search results', () {
    final board = _board();
    expect(findReplies(board, 'a'), isEmpty);
    expect(findReplies(board, 'gone'), isEmpty);
    expect(findReplies(_board(owner: null), 'root'), isEmpty);
    expect(findReplies(_board(blocked: 'host'), 'root'), isEmpty);
    final blocked = _board(blocked: 'peer');
    expect(findReplies(blocked, 'root', query: 'أرنب'), isEmpty);
    expect(findReplies(blocked, 'root', query: 'مشروع').single.id, 'c');
    expect(findReplies(board, 'root', query: 'أرنب').single.id, 'a');
  });
}
