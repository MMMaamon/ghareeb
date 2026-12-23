import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/search.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';

Json _member(String id, String name) => {
  'id': id,
  'name': name,
  'avatar': 1,
  'points': 0,
  'created_at': '2026-02-01T00:00:00Z',
};

Json _post(
  String id,
  String body,
  int day, {
  String? parent,
  String author = 'a',
  String topic = 'work',
  String kind = 'ask',
  int helpful = 0,
}) => {
  'id': id,
  'body': body,
  'author_id': author,
  'topic': topic,
  'kind': parent == null ? kind : 'reply',
  'parent_id': parent,
  'helpful': helpful,
  'voted': false,
  'created_at': DateTime.utc(2026, 3, day).toIso8601String(),
};

void main() {
  late DiscussionSearch index;
  late Community board;
  setUp(() {
    board = Community.fromJson({
      'members': [
        _member('a', 'بومة الليل 1572'),
        _member('b', 'بطريق مسافر ۱۲۳'),
      ],
      'posts': [
        _post('first', 'إزّاي أغيّر مــجالي؟', 1, helpful: 7),
        _post('latest', 'القراءة مفيدة', 4, kind: 'story', topic: 'life'),
        _post('second', 'سُؤال عن الإجازة ٢٠٢٦', 3, helpful: 7),
        _post('r1', 'اختار حاجة بتحبها', 2, parent: 'first'),
        _post(
          'r2',
          'خُد وقتك، وابدأ بمشروع صغير.',
          5,
          parent: 'first',
          author: 'b',
        ),
        _post('hidden', 'رد محظور', 6, parent: 'second', author: 'missing'),
        _post('orphan', 'رد يتيم', 7, parent: 'missing'),
      ],
    });
    index = DiscussionSearch(board);
  });

  test(
    'A blocked or missing parent cannot expose replies through another view',
    () {
      final hidden = _member('x', 'محظور');
      final scoped = Community.fromJson({
        'members': [_member('a', 'أرنب حالم'), hidden],
        'blocked': [hidden],
        'posts': [
          _post('ok', 'رد عادي', 2, parent: 'root'),
          _post('child', 'نص خاص', 2, parent: 'blocked'),
          _post('missing', 'نص خاص', 2, parent: 'gone'),
          _post('blocked-reply', 'نص خاص', 2, parent: 'root', author: 'x'),
          _post('blocked', 'نص خاص', 1, author: 'x'),
          _post('root', 'سؤال', 1),
          _post('root', 'سؤال مكرر', 1),
          _post('deep', 'نص خاص', 3, parent: 'ok'),
        ],
      });
      expect(scoped.entries.keys, ['root', 'ok']);
      expect(scoped.members.keys, ['a']);
      expect(scoped.blocked.single.id, 'x');
      expect(DiscussionSearch(scoped).find(query: 'نص خاص'), isEmpty);
      expect(DiscussionSearch(scoped).find(query: 'رد').single.reply?.id, 'ok');
    },
  );

  test('Matches words in any order, normalizes Arabic and display names', () {
    expect(index.find(query: 'مَجَالِي اغير    ازاي؟').single.post.id, 'first');
    expect(index.find(query: 'الاجازه 2026-سوال?').single.post.id, 'second');
    expect(index.find(query: 'بومه ١٥٧٢ القراءه').single.post.id, 'latest');
    expect(index.find(query: 'مسافر ١٢٣ بمشروع').single.reply?.id, 'r2');
    expect(index.find(query: '   '), hasLength(3));
    expect(index.find(query: '  ّـ  '), isEmpty);
  });

  test(
    'One result per thread and no mixing words across authors or replies',
    () {
      expect(index.find(query: 'مسافر بتحبها'), isEmpty);
      expect(index.find(query: 'اختار بمشروع'), isEmpty);
      expect(index.find(query: 'مجاْلي صغير'), isEmpty);
      expect(index.find(query: 'رد محظور'), isEmpty);
      expect(index.find(query: 'يتيم'), isEmpty);
      expect(index.find(query: 'بومة الليل'), hasLength(3));
      expect(index.find(query: 'بمشروع صغير').single.reply?.id, 'r2');
    },
  );

  test('Intersects the visible saved, followed, topic and kind filters', () {
    expect(index.find(saved: {}, query: 'إزاي'), isEmpty);
    expect(index.find(followedTopics: {}), isEmpty);
    expect(index.find(followedTopics: {'life'}, topic: 'work'), isEmpty);
    expect(
      index.find(followedTopics: {'life'}, filter: DiscussionFilter.ask),
      isEmpty,
    );
    expect(
      index
          .find(followedTopics: {'life'}, filter: DiscussionFilter.story)
          .single
          .post
          .id,
      'latest',
    );
    expect(index.find(saved: {'first'}, query: 'وقتك').single.post.id, 'first');
    expect(
      index.find(filter: DiscussionFilter.unanswered).single.post.id,
      'second',
    );
  });

  test(
    'Legacy helpful counts never change the two chronological orderings',
    () {
      expect(
        index.find(order: DiscussionOrder.activity).first.post.id,
        'first',
      );
      expect(DiscussionOrder.publicOrders, [
        DiscussionOrder.newest,
        DiscussionOrder.activity,
      ]);
      expect(
        index
            .find(order: DiscussionOrder.activity, filter: DiscussionFilter.ask)
            .map((r) => r.post.id),
        ['first', 'second'],
      );
      expect(index.find().first.post.id, 'latest');
      expect(board.threads.first.id, 'latest');
    },
  );

  test(
    'A late matching word remains near the start of the preview without stripping accents',
    () {
      final body = 'مقدمة ' * 80 + 'ثم وصلنا إلى النِّهاية هنا';
      final preview = replyExcerpt(body, 'النهاية');
      expect(preview, startsWith('…'));
      expect(preview.indexOf('النِّهاية'), inInclusiveRange(0, 24));
      expect(replyExcerpt('رد قصير', 'بطريق'), 'رد قصير');
    },
  );
}
