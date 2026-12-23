import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

const _note = 'المرة دي سبت لصحبي فرصة يشرح.';
const _reply = 'سمعته للآخر وسيبته يقول رأيه من غير مقاطعة.';

Matcher _fails(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

void main() {
  late LocalWorld w;
  late String host, writer, friend, reader, root, first, reply;
  void act(String who, String op, Json params) {
    w.useExample(who);
    w.mutate({'op': op, 'viewer': who, ...params});
  }

  String post(
    String who,
    String body, {
    String? parent,
    String? target,
    String? quote,
    String? intent,
  }) {
    final id = w.uuid();
    act(who, 'publish', {
      'id': id,
      'kind': parent == null ? 'story' : 'reply',
      'body': body,
      'topic': 'work',
      'parent': parent,
      'replyTo': target,
      'quoteId': quote,
      'intent': intent,
    });
    return id;
  }

  void pick(
    String id, {
    String? who,
    Object? note = _note,
    String lens = 'support',
  }) {
    act(who ?? writer, 'pick', {'post': id, 'lens': lens, 'note': note});
  }

  List<Json> seen(String person) {
    w.useExample(person);
    return (w.snapshot()['picks'] as List<dynamic>).cast<Json>();
  }

  List<String> eligible(String person) {
    w.useExample(person);
    return (w.snapshot()['pickSources'] as List<dynamic>).cast<String>();
  }

  setUp(() {
    w = LocalWorld();
    host = w.addMember(0);
    writer = w.addMember(1);
    friend = w.addMember(2);
    reader = w.addMember(3);
    w.examples.addAll([host, writer, friend, reader]);
    root = post(host, 'اتسرعت في الحكم على اللي حصل في الاجتماع.');
    first = post(friend, 'طلبت منه يشرح وجهة نظره للكل.', parent: root);
    reply = post(writer, _reply, parent: root, target: first);
  });

  test(
    'A chosen reply is a reference, with no copied text or new activity',
    () {
      expect(eligible(writer), [reply]);
      expect(eligible(host), [root]);
      expect(eligible(reader), isEmpty);
      final before = w.snapshot();
      pick(reply);
      final item = seen(reader).single;
      expect(item['post'], reply);
      expect(item['author'], writer);
      expect(item['lens'], 'support');
      expect(item['note'], _note);
      expect(
        item.keys,
        unorderedEquals(['author', 'post', 'lens', 'note', 'created_at']),
      );
      expect(w.snapshot()['activity'], before['activity']);
      expect(w.snapshot()['posts'], before['posts']);
      expect(jsonEncode(w.picks), isNot(contains(_reply)));
      item['note'] = 'تغيير من قارئ';
      expect(seen(writer).single['note'], _note);
    },
  );

  test('Only owners can curate, including across a persona switch', () {
    expect(() => pick(first), _fails('gh_missing'));
    expect(() => pick(root), _fails('gh_missing'));
    expect(() => pick(w.uuid()), _fails('gh_missing'));
    expect(() => pick('wrong-id'), _fails('gh_invalid'));
    expect(
      () => act(writer, 'pick', {
        'post': reply,
        'author': friend,
        'lens': 'support',
      }),
      _fails('gh_session'),
    );
    pick(reply);
    w.useExample(reader);
    expect(
      () => w.mutate({'op': 'unpick', 'viewer': writer, 'post': reply}),
      _fails('gh_session'),
    );
    expect(() => act(reader, 'unpick', {'post': reply}), _fails('gh_missing'));
    expect(seen(reader).single['post'], reply);
  });

  test('Notes are optional, screened and bounded by Unicode code points', () {
    pick(reply, note: null);
    expect(seen(reader).single['note'], isEmpty);
    pick(reply, note: '  حروفنا  ');
    expect(seen(reader).single['note'], 'حروفنا');
    final longest = '${'ح' * 179}🌱';
    pick(reply, note: longest);
    for (final bad in ['حرفان', _reply, 22, 'ح' * 181]) {
      expect(() => pick(reply, note: bad), _fails('gh_invalid'));
    }
    expect(() => pick(reply, lens: 'fake'), _fails('gh_invalid'));
    expect(
      () => pick(reply, note: 'كلموني على ٠١٢٣٤٥٦٧٨٩'),
      _fails('gh_contact'),
    );
    expect(() => pick(reply, note: 'انته يا غبي'), _fails('gh_abuse'));
    expect(seen(reader).single['note'], longest);
  });

  test(
    'Three per author, idempotent edits, unpick keeps original discussion',
    () {
      final second = post(writer, 'طلبت أسمع رأي الناس في اللي حصل.');
      final third = post(writer, 'قلت حقك عليا واتفقنا نبدأ من الأول.');
      final fourth = post(writer, 'قعدت مع زميلي بعد الشغل.');
      pick(reply);
      final original = w.encode();
      pick(reply);
      expect(w.encode(), original);
      pick(second);
      pick(third);
      pick(first, who: friend);
      expect(() => pick(fourth), _fails('gh_limit'));
      pick(
        second,
        note: 'كنت محتاج حد يشوف الموضوع بطريقة مختلفة.',
        lens: 'decision',
      );
      expect(
        seen(reader).where((p) => p['author'] == writer).map((p) => p['post']),
        [reply, second, third],
      );
      expect(
        w.picks.singleWhere((p) => p['post'] == second)['lens'],
        'decision',
      );
      for (var i = 0; i < 2; i++) {
        act(writer, 'unpick', {'post': reply});
      }
      expect(w.posts[reply]!['body'], _reply);
      pick(fourth);
      expect(seen(reader), hasLength(4));
    },
  );

  test('A reorder must be an exact permutation and persist on reload', () {
    final other = post(writer, 'بدأت أسأل قبل ما أقترح حل.');
    pick(reply);
    pick(other);
    pick(root, who: host);
    void order(Object? value) => act(writer, 'orderPicks', {'posts': value});
    for (final bad in <Object?>[
      null,
      3,
      [reply],
      [reply, reply],
      [root, reply],
      [reply, other, first],
    ]) {
      expect(() => order(bad), _fails('gh_invalid'));
    }
    order([other, reply]);
    w = LocalWorld.decode(w.encode());
    expect(
      seen(reader).where((p) => p['author'] == writer).map((p) => p['post']),
      [other, reply],
    );
    expect(seen(reader).singleWhere((p) => p['author'] == host)['post'], root);
  });

  test('Old tabs keep their exact discussions with no selections', () {
    final old = jsonDecode(w.encode()) as Json;
    old.remove('picks');
    w = LocalWorld.decode(jsonEncode(old));
    expect(seen(reader), isEmpty);
    expect(eligible(writer), [reply]);
    expect(w.posts[reply]!['body'], _reply);
  });

  test(
    'A reader reporting an ancestor cannot see the note, other readers can',
    () {
      pick(reply);
      act(reader, 'report', {'post': first, 'reason': 'privacy'});
      expect(seen(reader), isEmpty);
      expect(jsonEncode(w.snapshot()), isNot(contains(_note)));
      expect(seen(host).single['post'], reply);
      act(writer, 'report', {'post': root, 'reason': 'privacy'});
      expect(seen(host), isEmpty);
      expect(() => pick(reply), _fails('gh_missing'));
    },
  );

  test('A block anywhere in the addressed branch also protects bystanders', () {
    pick(reply);
    act(friend, 'block', {'member': host, 'enabled': true});
    expect(w.visible(reader, reply), isTrue);
    expect(seen(reader), isEmpty);
    expect(eligible(writer), isEmpty);
    expect(() => pick(reply), _fails('gh_missing'));
  });

  test('Withdrawing the exact turn or its target removes that selection', () {
    pick(reply);
    pick(first, who: friend);
    pick(root, who: host);
    act(friend, 'withdraw', {'post': first});
    expect(w.picks.any((p) => p['post'] == first), isFalse);
    expect(seen(reader).single['post'], root);
    expect(eligible(writer), isEmpty);
    expect(w.posts.containsKey(reply), isTrue);
    act(host, 'withdraw', {'post': root});
    expect(seen(reader), isEmpty);
  });

  test('Unlinking a quote hides both the choice and nested annotations', () {
    final linked = post(host, 'عندي تجربة شبه دي مع جاري.', quote: reply);
    final child = post(friend, 'حصلت لي في موقف تاني برضه.', parent: linked);
    pick(linked, who: host);
    pick(child, who: friend);
    expect(seen(reader), hasLength(2));
    act(writer, 'unlink', {'post': linked});
    expect(seen(reader), isEmpty);
    expect(eligible(host), isNot(contains(linked)));
    expect(eligible(friend), isNot(contains(child)));
    expect(() => pick(linked, who: host), _fails('gh_missing'));
  });

  test(
    'Malformed local records never leak hidden fields or bypass screening',
    () {
      pick(reply);
      final row = w.picks.single;
      row['private'] = 'نص خاص';
      w.picks.addAll([
        {...row},
        {...row, 'author': host},
        {...row, 'post': root, 'author': host, 'created_at': 1},
        {...row, 'post': root, 'author': host, 'note': 'https://example.com'},
        {...row, 'post': first, 'author': friend, 'lens': 'unknown'},
      ]);
      w = LocalWorld.decode(w.encode());
      expect(seen(reader).single.containsKey('private'), isFalse);
      expect(seen(reader).single['post'], reply);
    },
  );
}
