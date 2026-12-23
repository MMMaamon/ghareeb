import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/topic_ids.dart';
import 'package:ghareeb/topics/topics.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _date = '2026-12-15T08:30:00Z';

Json _member(String id) => {
  'id': id,
  'name': id,
  'avatar': 1,
  'points': 0,
  'created_at': _date,
};

Json _post(
  String id, {
  String topic = 'work',
  String author = 'writer',
  String? parent,
  String? replyTo,
}) => {
  'id': id,
  'author_id': author,
  'topic': topic,
  'kind': parent == null ? 'ask' : 'reply',
  'body': id,
  'parent_id': parent,
  if (replyTo != null) 'reply_to': replyTo,
  'helpful': 0,
  'voted': false,
  'created_at': _date,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Every supported topic has a matching navigation label', () {
    expect(topics.keys, unorderedEquals(topicIds));
    expect(topics.values.every((topic) => topic.label.isNotEmpty), isTrue);
  });

  test('Counts include each visible root exactly once', () {
    final hidden = _member('hidden');
    final board = Community.fromJson({
      'members': [_member('writer'), hidden],
      'blocked': [hidden],
      'posts': [
        _post('reply', parent: 'one'),
        _post('one'),
        _post('one'),
        _post('two'),
        _post('three', topic: 'mind'),
        _post('blocked', author: 'hidden'),
        _post('missing-author', author: 'missing'),
      ],
    });
    expect(board.topicCounts, {'work': 2, 'mind': 1});
    expect(() => board.topicCounts['work'] = 5, throwsUnsupportedError);
  });

  test('Unsupported posts and reply references stay outside the view', () {
    final linked = _post('linked', parent: 'one', replyTo: 'unknown-reply');
    final board = Community.fromJson({
      'members': [_member('writer')],
      'posts': [
        linked,
        _post('unknown-reply', parent: 'one', topic: 'future'),
        _post('unknown-root', topic: 'future'),
        _post('orphan', parent: 'unknown-root'),
        _post('one'),
      ],
    });
    expect(board.entries.keys, unorderedEquals(['one', 'linked']));
    expect(board.replies['one']!.single.replyTo, isNull);
    expect(linked['reply_to'], 'unknown-reply');
    expect(board.topicCounts, {'work': 1});
  });

  test('Unknown local topics survive saves but reject stale actions', () async {
    const key = 'ghareeb.demo.v2';
    final posts = [
      _post('future-root', topic: 'future'),
      _post('orphan', parent: 'future-root'),
      _post('visible'),
    ];
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({
        'version': 2,
        'me': _member('me'),
        'members': [_member('writer')],
        'blocked': <String>[],
        'posts': posts,
        'reports': <String, Object?>{},
        'answers': <String, Object?>{},
        'impacts': <Json>[],
      }),
    });
    final store = await SharedPreferences.getInstance();
    final repo = DemoRepository(store, clock: () => DateTime.utc(2026, 12, 17));
    final board = Community.fromJson(await repo.load());
    expect(board.entries.keys, ['visible']);
    for (final id in ['future-root', 'orphan']) {
      await expectLater(
        repo.mutate('gh_vote', {'p_post': id}),
        throwsA(
          isA<CommunityError>().having((e) => e.code, 'code', 'gh_missing'),
        ),
      );
    }
    await repo.mutate('gh_discovery', {'p_enabled': true});
    await store.reload();
    final raw = jsonDecode(store.getString(key)!) as Json;
    expect(raw['posts'], posts);
  });
}
