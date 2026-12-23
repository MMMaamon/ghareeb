import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/passage.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

const _post = 'صاحبي كان بيحكي وفجأة سكت. فضلت مستني لحد ما كمّل.';
const _first = 'وقفت جنبه وسألته. كان محتاج حد يسمع كلامه للآخر.';
const _response = 'فكرة إنك استنيته خلتني أراجع نفسي.';
const _note = 'لأني زمان كنت بقاطعه من غير ما أخد بالي.';

Matcher _fails(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

void main() {
  late LocalWorld w;
  late String host, speaker, writer, reader, root, original;

  void act(String who, String op, Json params) {
    w.useExample(who);
    w.mutate({'op': op, 'viewer': who, ...params});
  }

  String publish(
    String who, {
    Object? passage,
    String? target,
    String? parent,
    String? intent,
    String? id,
    String? quote,
    String topic = 'life',
    String body = _response,
    Json extra = const {},
  }) {
    final key = id ?? w.uuid();
    act(who, 'publish', {
      'id': key,
      'topic': topic,
      'kind': parent == null ? 'story' : 'reply',
      'parent': parent,
      'replyTo': target,
      'quoteId': quote,
      'body': body,
      'intent': intent,
      if (passage != null) 'passage': passage,
      ...extra,
    });
    return key;
  }

  String reply({
    String? id,
    Object? passage = 1,
    String? intent,
    String body = _response,
  }) => publish(
    writer,
    id: id,
    parent: root,
    target: original,
    passage: passage,
    intent: intent,
    body: body,
  );

  Json feed(String who) {
    w.useExample(who);
    return w.feed();
  }

  Json row(String who, String id) =>
      (feed(who)['posts'] as List<Json>).singleWhere((e) => e['id'] == id);

  Json? event(String who, String id) => (feed(who)['activity'] as List<Json>)
      .where((e) => e['id'] == id)
      .firstOrNull;

  void expectDetached(String who, String id) {
    final item = row(who, id);
    expect(item['reply_target_unavailable'], isTrue);
    expect(item, isNot(contains('reply_to')));
    expect(item, isNot(contains('passage')));
    expect(event(who, id), isNull);
    expect(jsonEncode(feed(who)['picks']), isNot(contains(_note)));
  }

  void pick(String id) =>
      act(writer, 'pick', {'post': id, 'lens': 'retry', 'note': _note});

  setUp(() {
    w = LocalWorld();
    host = w.addMember(0);
    speaker = w.addMember(1);
    writer = w.addMember(2);
    reader = w.addMember(3);
    w.examples.addAll(w.members.keys);
    root = publish(host, body: _post);
    original = publish(speaker, parent: root, body: _first);
  });

  test(
    'An exact sentence on a post and on a reply survives switching and reload',
    () {
      final onPost = publish(writer, parent: root, passage: 0, intent: 'ask');
      final onReply = reply(intent: 'disagree');
      final followUp = publish(
        speaker,
        parent: root,
        target: onReply,
        passage: 0,
        intent: 'rethink',
        body: 'كنت شايف إن السكوت صعب لكن عرفت قد إيه ساعده.',
      );
      w = LocalWorld.decode(w.encode());
      expect(row(reader, onPost)['passage'], 0);
      expect(row(reader, onPost)['reply_to'], isNull);
      expect(row(reader, onReply)['reply_to'], original);
      expect(row(reader, onReply)['passage'], 1);
      expect(row(reader, onReply)['intent'], 'disagree');
      expect(row(reader, followUp)['reply_to'], onReply);
      expect(row(reader, followUp)['passage'], 0);
      expect(row(reader, original), isNot(contains('passage')));
      expect(event(host, onPost)?['kind'], 'reply');
      expect(event(host, onReply), isNull);
      expect(event(speaker, onReply)?['kind'], 'reply');
      expect(event(writer, followUp)?['kind'], 'reply');
    },
  );

  test(
    'The selected words are never copied from the caller or into alerts',
    () {
      act(reader, 'watch', {'enabled': true, 'post': root});
      final id = publish(
        writer,
        parent: root,
        target: original,
        passage: 1,
        extra: {
          'excerpt': 'تزوير',
          'selectedText': 'تزوير',
          'author_id': speaker,
        },
      );
      expect(w.posts[id]?['author_id'], writer);
      final selected = splitPassages(_first)[1];
      for (final record in [
        w.posts[id],
        row(reader, id),
        event(reader, id),
        event(speaker, id),
      ]) {
        expect(jsonEncode(record), isNot(contains(selected)));
        expect(jsonEncode(record), isNot(contains('تزوير')));
      }
      expect(event(reader, id)?['kind'], 'watch');
      expect(event(speaker, id)?['post'], id);
      expect(w.impacts, isEmpty);
    },
  );

  test(
    'Retry must preserve index, recipient, and sentence mode in both directions',
    () {
      final id = reply();
      final stamp = w.posts[id]!['created_at'];
      expect(reply(id: id), id);
      expect(w.posts[id]!['created_at'], stamp);
      expect(w.posts.length, 3);
      expect(() => reply(id: id, passage: 0), _fails('gh_invalid'));
      expect(() => reply(id: id, passage: null), _fails('gh_invalid'));
      expect(
        () => publish(writer, id: id, parent: root, passage: 1),
        _fails('gh_invalid'),
      );
      final ordinary = reply(passage: null);
      expect(() => reply(id: ordinary), _fails('gh_invalid'));
      act(writer, 'withdraw', {'post': id});
      expect(() => reply(id: id), _fails('gh_invalid'));
    },
  );

  test(
    'Malformed selectors, incompatible intent and a non-reply are rejected',
    () {
      for (final value in <Object>[
        -1,
        0.5,
        true,
        '1',
        2,
        100000,
        {'index': 1},
        [0],
      ]) {
        expect(() => reply(passage: value), _fails('gh_invalid'));
      }
      for (final intent in ['careAsk', 'groundFollow', 'groundSplit']) {
        expect(() => reply(intent: intent), _fails('gh_invalid'));
      }
      expect(() => publish(writer, passage: 0), _fails('gh_invalid'));
      expect(
        () => publish(writer, quote: original, passage: 0),
        _fails('gh_invalid'),
      );
      expect(w.posts.length, 2);
    },
  );

  test(
    'The response is screened independently and bounded in Unicode code points',
    () {
      for (final body in [
        'كلامي',
        'ي' * 601,
        _first,
        splitPassages(_first)[1],
      ]) {
        expect(() => reply(body: body), _fails('gh_invalid'));
      }
      expect(() => reply(body: 'اتصل ٠١٢٣٤٥٦٧٨٩'), _fails('gh_contact'));
      expect(reply(body: 'السؤال'), isNotEmpty);
      expect(reply(body: "ك${'🤝' * 599}"), isNotEmpty);
    },
  );

  test('Sentence replies require a different speaker on the exact branch', () {
    final other = publish(host, body: 'حكاية مختلفة تمامًا.');
    expect(() => publish(host, parent: root, passage: 0), _fails('gh_missing'));
    expect(
      () => publish(speaker, parent: root, target: original, passage: 0),
      _fails('gh_missing'),
    );
    expect(
      () => publish(writer, parent: other, target: original, passage: 0),
      _fails('gh_missing'),
    );
    expect(
      () => publish(writer, parent: root, topic: 'work', passage: 0),
      _fails('gh_missing'),
    );
    expect(
      () => publish(writer, parent: root, target: root, passage: 0),
      _fails('gh_missing'),
    );
    expect(
      () =>
          publish(writer, parent: root, passage: 0, extra: {'viewer': speaker}),
      _fails('gh_session'),
    );
    expect(
      publish(host, parent: root, target: original, passage: 0),
      isNotEmpty,
    );
  });

  test(
    'Listen-only requests allow support and plain words, not advice or public effects',
    () {
      final quiet = publish(host, body: _post, intent: 'listen');
      for (final intent in [
        'ask',
        'disagree',
        'rethink',
        'relate',
        'effectPerspective',
      ]) {
        expect(
          () => publish(writer, parent: quiet, passage: 1, intent: intent),
          _fails('gh_invalid'),
        );
      }
      final response = publish(
        writer,
        parent: quiet,
        passage: 0,
        intent: 'support',
      );
      expect(publish(reader, parent: quiet, passage: 1), isNotEmpty);
      final ack = publish(
        host,
        parent: quiet,
        target: response,
        passage: 0,
        intent: 'effectUnderstood',
        body: _first,
      );
      expect(row(reader, ack)['passage'], 0);
      expect(
        () => publish(
          host,
          parent: quiet,
          target: response,
          passage: 0,
          intent: 'effectPerspective',
          body: _first,
        ),
        _fails('gh_duplicate'),
      );
    },
  );

  test(
    'Withdrawal never reattaches an orphan to the root or a neighboring reply',
    () {
      final id = reply();
      pick(id);
      final sibling = publish(reader, parent: root, body: _first);
      act(speaker, 'withdraw', {'post': original});
      w = LocalWorld.decode(w.encode());
      expectDetached(reader, id);
      expect(row(writer, id)['body'], _response);
      expect(row(writer, sibling)['body'], _first);
      expect(() => reply(id: id), _fails('gh_missing'));
      expect(() => reply(), _fails('gh_missing'));
      expect(() => pick(id), _fails('gh_missing'));
      expect(
        () =>
            publish(reader, parent: root, target: id, passage: 0, body: _first),
        _fails('gh_missing'),
      );
    },
  );

  test(
    'A block severs linked turns even for a third reader watching both authors',
    () {
      act(reader, 'watch', {'enabled': true, 'post': root});
      final id = reply();
      pick(id);
      final back = publish(
        speaker,
        parent: root,
        target: id,
        passage: 0,
        body: 'فعلاً كان محتاج يسمع نفسه.',
      );
      act(speaker, 'block', {'member': writer, 'enabled': true});
      expectDetached(reader, id);
      expectDetached(reader, back);
      expect(() => reply(id: id), _fails('gh_missing'));
      expect(
        () => publish(reader, parent: root, target: back, passage: 0),
        _fails('gh_missing'),
      );
    },
  );

  test(
    'Reports hide only the relevant audiences and remove affected links from picks',
    () {
      final id = reply();
      pick(id);
      act(reader, 'report', {'post': original, 'reason': 'privacy'});
      expectDetached(reader, id);
      expect(row(host, id)['passage'], 1);
      expect(event(speaker, id)?['kind'], 'reply');
      act(speaker, 'report', {'post': id, 'reason': 'privacy'});
      expectDetached(host, id);
      expect(() => reply(id: id), _fails('gh_missing'));
    },
  );

  test('Unlinking a quote removes sentence links further down that branch', () {
    final link = publish(
      host,
      quote: original,
      body: 'وقتها حاولت أسمع كويس. المرة دي استنيت أكتر.',
    );
    final id = publish(writer, parent: link, passage: 1);
    pick(id);
    expect(row(reader, id)['passage'], 1);
    act(speaker, 'unlink', {'post': link});
    expectDetached(reader, id);
    expect(
      () => publish(reader, parent: link, passage: 0),
      _fails('gh_missing'),
    );
    expect(
      () => publish(writer, parent: link, id: id, passage: 1),
      _fails('gh_missing'),
    );
  });

  test(
    'An invalid selector from old or corrupt storage cannot project invented words',
    () {
      final id = reply();
      pick(id);
      for (final bad in <Object>[
        '0',
        -1,
        100,
        {'excerpt': 'كلام مزيف'},
      ]) {
        w.posts[id]!['passage'] = bad;
        w = LocalWorld.decode(w.encode());
        expectDetached(reader, id);
        expect(row(reader, original), isNot(contains('passage')));
      }
    },
  );
}
