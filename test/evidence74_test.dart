import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/circle.dart';
import 'package:ghareeb/community/evidence74.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';

Json _member(String id, {bool changed = false}) => {
  'id': id,
  'name': changed ? 'اسم مختلف $id' : 'لقب $id',
  'avatar': changed ? 5 : 0,
  'points': changed ? 1000 : 0,
  'created_at': DateTime.utc(2024).toIso8601String(),
};

Json _post(
  int id,
  String author, {
  int? parent,
  int? target,
  String? intent,
  String topic = 'life',
  int? minute,
}) => {
  'id': '$id',
  'author_id': author,
  'topic': topic,
  'kind': parent == null ? 'story' : 'reply',
  'body': 'حكاية رقم $id',
  if (parent != null) 'parent_id': '$parent',
  if (target != null) 'reply_to': '$target',
  if (intent != null) 'intent': intent,
  'created_at': DateTime.utc(2026, 2, 1, 0, minute ?? id).toIso8601String(),
  'helpful': 0,
  'voted': false,
};

List<Evidence74> _read(
  List<Json> posts, {
  String? viewer = 'me',
  String? blocked,
  Set<String> topics = const {},
  Set<String> skip = const {},
  Lens74 lens = Lens74.any,
  String? renamed,
}) {
  final b = Community.fromJson({
    if (viewer != null) 'me': _member(viewer),
    'members': [
      for (final id in ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'])
        _member(id, changed: renamed == id),
    ],
    'blocked': [if (blocked != null) _member(blocked)],
    'posts': posts,
  });
  return recommendations74(b, CircleIndex(b), topics, lens: lens, skip: skip);
}

List<String> _people(List<Evidence74> rows) => [
  for (final row in rows) row.person,
];

void main() {
  test(
    'A new reader can discover people without history. Only a reply to another author qualifies',
    () {
      final rows = [
        _post(1, 'a'),
        _post(2, 'a', parent: 1),
        _post(3, 'b', parent: 1, target: 2),
      ];
      expect(_read([]), isEmpty);
      expect(_read(rows, viewer: null), isEmpty);
      expect(_read(rows, viewer: 'b'), isEmpty);
      final cold = _read(rows).single;
      expect(cold.person, 'b');
      expect(cold.first.source.id, '2');
      expect(cold.first.reply.id, '3');
      expect(cold.first.shared, isFalse);
      expect(cold.first.topic, isFalse);
      expect(cold.second, isNull);
      expect(_read(rows, lens: Lens74.differentPeople), isEmpty);
    },
  );

  test(
    'Only the latest direct return by the addressee counts. No sibling or bystander is substituted',
    () {
      final rows = [
        _post(1, 'a'),
        _post(2, 'b', parent: 1),
        _post(3, 'c', parent: 1, target: 2, intent: 'ask'),
        _post(4, 'b', parent: 1, target: 3),
        _post(5, 'b', parent: 1, target: 3),
        _post(6, 'a', parent: 1, target: 3),
        _post(7, 'b', parent: 1),
        _post(8, 'b', parent: 1, target: 6),
      ];
      Exchange74 example(List<Json> posts) =>
          _read(posts, lens: Lens74.question).single.first;
      expect(example(rows.reversed.toList()).answer?.id, '5');
      rows.removeWhere((r) => r['id'] == '5' || r['id'] == '4');
      expect(example(rows).answer, isNull);
      expect(example(rows).source.authorId, 'b');
    },
  );

  test(
    'A different discussion and a different partner are both required; an overlapping first example does not hide a valid pair',
    () {
      final rows = [
        _post(1, 'a'),
        _post(2, 'b', parent: 1),
        _post(3, 'a'),
        _post(4, 'c', parent: 1, target: 2),
        _post(5, 'c', parent: 3),
        _post(6, 'c', parent: 1),
      ];
      final rich = _read(rows, lens: Lens74.differentPeople).single;
      expect(rich.person, 'c');
      expect(rich.first.reply.id, '5');
      expect(rich.second?.reply.id, '4');
      expect(rich.first.distinct(rich.second!), isTrue);
      for (final missing in ['4', '5']) {
        final partial = rows.where((r) => r['id'] != missing).toList();
        expect(_read(partial, lens: Lens74.differentPeople), isEmpty);
        expect(
          _read(partial).singleWhere((r) => r.person == 'c').second,
          isNull,
        );
      }
    },
  );

  test(
    'Missing, blocked, withdrawn, redacted and time-inverted branches cannot generate evidence',
    () {
      final root = _post(1, 'a');
      final middle = _post(2, 'b', parent: 1);
      final reply = _post(3, 'c', parent: 1, target: 2, intent: 'support');
      List<Evidence74> visible(List<Json> rows, {String? block}) =>
          _read(rows, blocked: block, lens: Lens74.support);
      expect(visible([reply, middle, root]).single.person, 'c');
      for (final person in ['a', 'b', 'c']) {
        expect(visible([reply, middle, root], block: person), isEmpty);
      }
      for (final rows in [
        [reply, root],
        [reply, middle],
        [
          root,
          {...middle, 'body': ' '},
          reply,
        ],
        [
          root,
          middle,
          {...reply, 'reply_target_unavailable': true},
        ],
        [
          {...root, 'quote_unavailable': true},
          middle,
          reply,
        ],
        [
          root,
          middle,
          {...reply, 'topic': 'money'},
        ],
        [
          root,
          middle,
          {...reply, 'created_at': middle['created_at']},
        ],
      ]) {
        expect(visible(rows), isEmpty);
      }
    },
  );

  test(
    'A pair leads, then chosen subject, shared discussion, and direct answer precede plain recency',
    () {
      final rows = [
        _post(1, 'a'),
        _post(2, 'b', parent: 1, intent: 'ask'),
        _post(3, 'c'),
        _post(4, 'b', parent: 3, intent: 'ask'),
        _post(5, 'a', topic: 'work'),
        _post(6, 'd', parent: 5, intent: 'ask', topic: 'work'),
        _post(7, 'me'),
        _post(8, 'e', parent: 7, intent: 'ask'),
        _post(9, 'a'),
        _post(10, 'f', parent: 9, intent: 'ask'),
        _post(11, 'a', parent: 9, target: 10),
        _post(12, 'g', parent: 9, intent: 'ask'),
      ];
      final result = _read(rows, topics: {'work'}, lens: Lens74.question);
      expect(_people(result), ['b', 'd', 'e', 'f', 'g']);
      expect(result.first.second, isNotNull);
      expect(result[1].first.topic, isTrue);
      expect(result[2].first.shared, isTrue);
      expect(result[3].first.answer?.id, '11');
      expect(result.last.first.answer, isNull);
    },
  );

  test(
    'Only explicit actions drive filters, with one recommendation per person',
    () {
      final rows = [
        _post(1, 'a'),
        _post(2, 'b', parent: 1, intent: 'disagree'),
        _post(3, 'c', parent: 1, intent: 'ask'),
        _post(4, 'd', parent: 1, intent: 'support'),
        _post(5, 'e', parent: 1, intent: 'rethink'),
        _post(6, 'f', parent: 1, intent: 'careAsk'),
        _post(7, 'g', parent: 1, intent: 'echoCheck'),
        _post(8, 'h', parent: 1),
        _post(9, 'b', parent: 1, intent: 'ask'),
      ];
      expect(_people(_read(rows, lens: Lens74.disagreement)), ['b']);
      expect(_people(_read(rows, lens: Lens74.question)), ['b', 'g', 'f', 'c']);
      expect(_people(_read(rows, lens: Lens74.support)), ['d']);
      expect(_people(_read(rows, lens: Lens74.reconsider)), ['e']);
      expect(_read(rows), hasLength(7));
      expect(
        _read(rows, lens: Lens74.question, skip: {'b', 'g', 'f', 'c'}),
        isEmpty,
      );
      expect(_read(rows, lens: Lens74.question), hasLength(4));
    },
  );

  test(
    'Interleaving and stable tie breaks ignore alias, avatar, points, reaction counts and row order',
    () {
      final rows = [
        _post(1, 'a'),
        _post(2, 'b', parent: 1, intent: 'support'),
        _post(3, 'c', parent: 1, intent: 'ask', minute: 8),
        _post(4, 'd', parent: 1, intent: 'ask', minute: 8),
      ];
      expect(_people(_read(rows)), ['c', 'b', 'd']);
      rows.last['helpful'] = 1000000;
      rows.last['voted'] = true;
      expect(_people(_read(rows.reversed.toList(), renamed: 'd')), [
        'c',
        'b',
        'd',
      ]);
      expect(_people(_read(rows, skip: {'c'})), ['d', 'b']);
    },
  );
}
