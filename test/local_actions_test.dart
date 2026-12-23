import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/local/world.dart';

Matcher _error(String code) =>
    throwsA(isA<CommunityError>().having((error) => error.code, 'code', code));

void main() {
  late LocalWorld world;
  late String host, writer, reader, other, root, reply;

  String entry(String owner, {String? parent}) {
    final id = world.uuid();
    world.posts[id] = {
      'id': id,
      'kind': parent == null ? 'story' : 'reply',
      'topic': 'life',
      'body': parent == null ? 'سمعت رأيه للآخر.' : 'إيه اللي اتغير بعدها؟',
      'created_at': world.now(),
      'author_id': owner,
      'parent_id': parent,
      'reply_to': null,
      'quote_id': null,
      'intent': null,
    };
    return id;
  }

  void act(String actor, Json changes) {
    world.viewer = actor;
    world.mutate({'viewer': actor, ...changes});
  }

  void relation(
    String actor,
    String member, {
    bool block = false,
    bool enabled = true,
  }) => act(actor, {
    'op': block ? 'block' : 'follow',
    'member': member,
    'enabled': enabled,
  });

  void mark(
    String actor,
    String id, {
    bool save = false,
    bool enabled = true,
  }) => act(actor, {
    'op': save ? 'save' : 'watch',
    'post': id,
    'enabled': enabled,
  });

  void react(String actor, String post, String? kind) =>
      act(actor, {'op': 'impact', 'post': post, 'kind': kind});

  void thank(String actor, String id, {bool enabled = true}) =>
      act(actor, {'op': 'thank', 'impact': id, 'enabled': enabled});

  void report(String actor, String id) =>
      act(actor, {'op': 'report', 'post': id, 'reason': 'privacy'});

  setUp(() {
    world = LocalWorld()..clock = DateTime.utc(2026, 8);
    host = world.addMember(0);
    writer = world.addMember(1);
    reader = world.addMember(2);
    other = world.addMember(3);
    root = entry(host);
    reply = entry(writer, parent: root);
  });

  test(
    'Repeated follows keep a channel but re-following opens a different one',
    () {
      relation(writer, reader);
      final original = Json.of(world.follows.single);
      relation(writer, reader);
      expect(world.follows.single, original);
      expect(world.mutual(reader, writer), isFalse);
      relation(reader, writer);
      expect(world.mutual(reader, writer), isTrue);
      relation(writer, reader, enabled: false);
      expect(world.follows.single['actor'], reader);
      relation(writer, reader);
      expect(world.follows.last['id'], isNot(original['id']));
    },
  );

  test(
    'A block removes both follows and cross watches, never third-party edges',
    () {
      final a = entry(reader), b = entry(writer);
      relation(writer, reader);
      relation(reader, writer);
      relation(reader, host);
      mark(reader, b);
      mark(writer, a);
      mark(reader, root);
      mark(other, a);
      relation(reader, writer, block: true);
      relation(reader, writer, block: true);
      expect(world.blocks, hasLength(1));
      expect(world.follows.single['member'], host);
      expect(world.watches.map((row) => row['actor']), [reader, other]);
      expect(() => relation(writer, reader), _error('gh_missing'));
      expect(() => mark(reader, reply, save: true), _error('gh_missing'));
      relation(writer, reader, block: true);
      relation(reader, writer, block: true, enabled: false);
      expect(world.blocked(reader, writer), isTrue);
      relation(writer, reader, block: true, enabled: false);
      expect(world.blocked(reader, writer), isFalse);
      expect(world.mutual(reader, writer), isFalse);
      expect(world.watches, hasLength(2));
    },
  );

  test(
    'Watches retain opt-in time, apply only to roots and do not change saves',
    () {
      expect(() => mark(reader, reply), _error('gh_missing'));
      mark(reader, root);
      final watermark = world.watches.single['created_at'] as String;
      final later = entry(writer, parent: root);
      mark(reader, root);
      expect(world.watches.single['created_at'], watermark);
      expect(
        watermark.compareTo(world.posts[later]!['created_at'] as String),
        isNegative,
      );
      mark(reader, reply, save: true);
      mark(reader, reply, save: true);
      mark(other, reply, save: true);
      mark(reader, root, enabled: false);
      expect(world.watches, isEmpty);
      mark(reader, root);
      expect(world.watches.single['created_at'], isNot(watermark));
      world.posts.remove(reply);
      mark(reader, reply, save: true, enabled: false);
      expect(world.saves.single['actor'], other);
    },
  );

  test('A watch retry at the 80-thread cap remains idempotent', () {
    mark(reader, root);
    for (var i = 1; i < 80; i++) {
      mark(reader, entry(host));
    }
    final next = entry(host);
    mark(reader, root);
    expect(() => mark(reader, next), _error('gh_limit'));
    mark(reader, root, enabled: false);
    mark(reader, next);
    mark(writer, next);
    expect(world.watches, hasLength(81));
  });

  test('All five private reaction kinds work on posts and replies', () {
    for (final (id, owner) in [(root, host), (reply, writer)]) {
      expect(() => react(owner, id, 'relief'), _error('gh_missing'));
      for (final kind in ImpactKind.values) {
        react(reader, id, kind.name);
        final initial = Json.of(world.impacts.single);
        expect(initial['post'], id);
        expect(initial['actor'], reader);
        expect(initial['kind'], kind.name);
        react(reader, id, kind.name);
        expect(world.impacts.single, initial);
        expect(initial['thanked_at'], isNull);
      }
      react(reader, id, null);
      expect(world.impacts, isEmpty);
    }
  });

  test(
    'Private thanks address one immutable reaction, even after a switch back',
    () {
      react(reader, reply, 'perspective');
      final id = world.impacts.single['id'] as String;
      react(other, reply, 'perspective');
      expect(() => thank(other, id), _error('gh_missing'));
      expect(() => thank(reader, id), _error('gh_missing'));
      expect(() => thank(host, id), _error('gh_missing'));
      thank(writer, id);
      final time = world.impacts.first['thanked_at'];
      expect(time, isA<String>());
      expect(world.impacts.last['thanked_at'], isNull);
      thank(writer, id);
      react(reader, reply, 'perspective');
      expect(world.impacts.first['thanked_at'], time);
      thank(writer, id, enabled: false);
      expect(world.impacts.first['thanked_at'], isNull);
      thank(writer, id);
      react(reader, reply, 'support');
      react(reader, reply, 'perspective');
      expect(world.impacts.first['id'], isNot(id));
      expect(world.impacts.first['thanked_at'], isNull);
      expect(() => thank(writer, id), _error('gh_missing'));
      final replacement = world.impacts.first['id'] as String;
      react(reader, reply, null);
      react(reader, reply, 'perspective');
      expect(() => thank(writer, replacement), _error('gh_missing'));
      expect(world.impacts, hasLength(2));
    },
  );

  test('Both parties must retain access to the exact reply and its root', () {
    react(reader, reply, 'laughter');
    final id = world.impacts.single['id'] as String;
    thank(writer, id);
    for (final (a, b) in [(writer, reader), (host, reader), (writer, host)]) {
      relation(a, b, block: true);
      expect(() => thank(writer, id), _error('gh_missing'));
      expect(() => thank(writer, id, enabled: false), _error('gh_missing'));
      relation(a, b, block: true, enabled: false);
    }
    report(writer, root);
    expect(() => thank(writer, id), _error('gh_missing'));
    expect(() => thank(writer, id, enabled: false), _error('gh_missing'));
  });

  test(
    'A root report hides its thread for its reporter and stops their watch',
    () {
      mark(reader, root);
      mark(other, root);
      react(reader, reply, 'support');
      final id = world.impacts.single['id'] as String;
      report(reader, root);
      expect(world.watches.single['actor'], other);
      expect(world.visible(reader, reply), isFalse);
      expect(world.visible(other, reply), isTrue);
      expect(() => thank(writer, id), _error('gh_missing'));
      expect(() => report(reader, root), _error('gh_duplicate'));
      expect(() => report(host, root), _error('gh_missing'));
      expect(() => mark(reader, root), _error('gh_missing'));
      expect(() => react(reader, reply, 'support'), _error('gh_missing'));
      expect(() => mark(reader, reply, save: true), _error('gh_missing'));
      react(reader, reply, null);
      expect(world.impacts, isEmpty);
    },
  );

  test('The report window is per member and rolls after a day', () {
    for (var i = 0; i < 30; i++) {
      report(reader, entry(host));
    }
    expect(() => report(reader, reply), _error('gh_limit'));
    report(other, reply);
    world.clock = DateTime.utc(2026, 8, 3);
    report(reader, reply);
    expect(world.reports, hasLength(32));
  });

  test('Seen receipts are private to the active member', () {
    act(writer, {'op': 'seen'});
    final before = world.seen[writer]!;
    act(reader, {'op': 'seen'});
    expect(world.seen[writer], before);
    expect(world.seen.containsKey(other), isFalse);
    act(writer, {'op': 'seen'});
    expect(world.seen[writer]!.compareTo(before), isPositive);
  });

  test(
    'Reload keeps the correct member’s state and another identity sees no private events',
    () {
      world.examples.addAll([host, writer, reader, other]);
      relation(writer, reader);
      relation(reader, writer);
      react(reader, reply, 'relief');
      final id = world.impacts.single['id'] as String;
      thank(writer, id);
      mark(reader, reply, save: true);
      mark(reader, root);
      act(reader, {'op': 'seen'});
      final before = world.snapshot();
      world = LocalWorld.decode(world.encode());
      expect(world.viewer, reader);
      expect(world.snapshot(), before);
      world.useExample(other);
      final bystander = world.snapshot();
      expect(bystander['my_impacts'], isEmpty);
      expect(bystander['activity'], isEmpty);
      expect(bystander['saved'], isEmpty);
      expect(bystander['watched'], isEmpty);
      expect(bystander['seenAt'], isNull);
      world.useExample(writer);
      expect(
        (world.snapshot()['activity'] as List).cast<Json>().singleWhere(
          (e) => e['id'] == id,
        )['thanked'],
        isTrue,
      );
    },
  );

  test('Malformed input and stale viewers cannot mutate private state', () {
    world.viewer = reader;
    expect(
      () => world.socialAction({'op': 'seen', 'viewer': writer}),
      _error('gh_session'),
    );
    expect(world.seen, isEmpty);
    react(reader, root, 'relief');
    final original = Json.of(world.impacts.single);
    for (final action in <Json>[
      {'op': 'impact', 'post': root},
      {'op': 'impact', 'kind': 'effectSupport', 'post': root},
      {'op': 'follow', 'member': reader, 'enabled': true},
      {'op': 'block', 'member': writer, 'enabled': 1},
      {'op': 'save', 'post': root, 'enabled': 'true'},
      {'op': 'watch', 'post': 'not-an-id', 'enabled': false},
      {'op': 'thank', 'impact': original['id']},
      {'op': 'report', 'post': reply, 'reason': 'anything'},
      {'op': 'unknown'},
    ]) {
      expect(() => world.socialAction(action), _error('gh_invalid'));
    }
    expect(world.impacts.single, original);
    expect([
      ...world.blocks,
      ...world.follows,
      ...world.watches,
      ...world.saves,
      ...world.reports,
    ], isEmpty);
  });
}
