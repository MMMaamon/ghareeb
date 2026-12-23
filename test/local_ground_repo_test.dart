import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

const _post = 'زميلي اتلخبط وهو بيشرح والناس بدأت تقاطعه.';
const _reply = 'طلبت من الناس يسيبوه يكمّل.';
const _agreed = 'من حقه ياخد وقته في الكلام.';
const _alternative = 'هسأله على جنب لو محتاج مساعدة قبل ما أتدخّل.';
const _pair = '$_agreed\n\n$_alternative';
const _follow = 'المرة الجاية هاسأله الأول ونختار مع بعض.';

Matcher _failure(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

void main() {
  late LocalWorld w;
  late String host, speaker, writer, reader, root, source;

  void act(String actor, String op, Json input) {
    w.useExample(actor);
    w.mutate({'op': op, 'viewer': actor, ...input});
  }

  String add(
    String actor,
    String body, {
    String? parent,
    String? target,
    String? intent,
    String? key,
    String? quote,
    String topic = 'work',
  }) {
    final id = key ?? w.uuid();
    act(actor, 'publish', {
      'kind': parent == null ? 'story' : 'reply',
      'id': id,
      'body': body,
      'topic': topic,
      'intent': intent,
      'parent': parent,
      'replyTo': target,
      'quoteId': quote,
    });
    return id;
  }

  String split(String actor, String id, {String body = _pair, String? key}) =>
      add(
        actor,
        body,
        parent: root,
        target: id == root ? null : id,
        intent: 'groundSplit',
        key: key,
      );

  String follow(
    String actor,
    String id, {
    String body = _follow,
    String? key,
  }) => add(
    actor,
    body,
    parent: root,
    target: id,
    intent: 'groundFollow',
    key: key,
  );

  void withdraw(String actor, String id) =>
      act(actor, 'withdraw', {'post': id});
  void watch(String actor) =>
      act(actor, 'watch', {'post': root, 'enabled': true});
  Json feed(String actor) {
    w.useExample(actor);
    return w.feed();
  }

  Json? notice(String actor, String id) =>
      (feed(actor)['activity'] as List<Json>)
          .where((e) => e['id'] == id)
          .firstOrNull;
  Json row(String actor, String id) =>
      (feed(actor)['posts'] as List<Json>).singleWhere((e) => e['id'] == id);

  setUp(() {
    w = LocalWorld();
    host = w.addMember(0);
    speaker = w.addMember(1);
    writer = w.addMember(2);
    reader = w.addMember(3);
    w.examples.addAll(w.members.keys);
    root = add(host, _post);
    source = add(speaker, _reply, parent: root);
  });

  test('Post and reply have separate splits and exact speaker rights', () {
    final onPost = split(writer, root);
    final onReply = split(writer, source);
    expect(() => follow(speaker, onPost), _failure('gh_missing'));
    expect(() => follow(host, onReply), _failure('gh_missing'));
    expect(() => follow(writer, onReply), _failure('gh_missing'));
    expect(() => follow(reader, onReply), _failure('gh_missing'));
    final first = follow(host, onPost);
    final second = follow(speaker, onReply);
    w = LocalWorld.decode(w.encode());
    expect(row(reader, onPost)['reply_to'], isNull);
    expect(row(reader, onReply)['reply_to'], source);
    expect(row(reader, first)['reply_to'], onPost);
    expect(row(reader, second)['reply_to'], onReply);
    expect(row(reader, onReply)['body'], _pair);
    expect(row(reader, second)['intent'], 'groundFollow');
  });

  test('Retries are safe and withdrawing a turn allows a new one', () {
    final id = split(writer, source);
    expect(split(writer, source, key: id), id);
    expect(() => split(writer, source), _failure('gh_duplicate'));
    final back = follow(speaker, id);
    expect(follow(speaker, id, key: back), back);
    expect(() => follow(speaker, id), _failure('gh_duplicate'));
    withdraw(speaker, back);
    final newer = follow(speaker, id);
    expect(newer, isNot(back));
    withdraw(writer, id);
    expect(() => split(writer, source, key: id), _failure('gh_invalid'));
    final other = split(writer, source);
    expect(row(host, newer)['reply_target_unavailable'], isTrue);
    expect(row(host, newer), isNot(contains('reply_to')));
    expect(row(host, follow(speaker, other))['reply_to'], other);
  });

  test('Ordinary replies, disagreement and care remain separate', () {
    final plain = add(
      writer,
      _reply,
      parent: root,
      target: source,
      intent: 'disagree',
    );
    add(
      writer,
      'عملت إيه بعدها؟',
      parent: root,
      target: source,
      intent: 'careAsk',
    );
    expect(() => follow(speaker, plain), _failure('gh_missing'));
    final id = split(writer, source);
    final ordinary = add(reader, _alternative, parent: root, target: id);
    expect(row(host, ordinary)['intent'], isNull);
    expect(row(host, ordinary)['reply_to'], id);
    expect(row(host, split(reader, source))['reply_to'], source);
    expect(row(host, follow(speaker, id))['reply_to'], id);
  });

  test(
    'Only the exact addressee gets reply activity and others must watch',
    () {
      watch(reader);
      watch(speaker);
      final id = split(writer, source);
      final back = follow(speaker, id);
      expect(notice(speaker, id)?['kind'], 'reply');
      expect(notice(writer, back)?['kind'], 'reply');
      for (final turn in [id, back]) {
        expect(notice(host, turn), isNull);
        expect(notice(reader, turn)?['kind'], 'watch');
        expect(notice(reader, turn)?['post'], turn);
      }
      expect(notice(writer, id), isNull);
      expect(notice(speaker, back), isNull);
    },
  );

  test(
    'Reject self, nested Ground, wrong topic or thread and listen roots',
    () {
      expect(() => split(host, root), _failure('gh_missing'));
      expect(() => split(speaker, source), _failure('gh_missing'));
      final id = split(writer, source);
      final back = follow(speaker, id);
      expect(() => split(reader, id), _failure('gh_missing'));
      expect(() => split(reader, back), _failure('gh_missing'));
      expect(() => follow(reader, back), _failure('gh_missing'));
      expect(
        () => add(
          reader,
          _pair,
          parent: root,
          topic: 'life',
          intent: 'groundSplit',
        ),
        _failure('gh_missing'),
      );
      final old = root;
      root = add(host, 'محتاج حد يسمعني بس.', intent: 'listen');
      expect(() => split(reader, root), _failure('gh_missing'));
      expect(() => split(reader, source), _failure('gh_missing'));
      expect(() => split(reader, old), _failure('gh_missing'));
      final under = add(speaker, _reply, parent: root);
      expect(row(host, split(reader, under))['reply_to'], under);
    },
  );

  test(
    'Two different handwritten passages are screened separately and together',
    () {
      for (final mode in ['groundSplit', 'groundFollow']) {
        expect(() => add(writer, _pair, intent: mode), _failure('gh_invalid'));
      }
      for (final body in [
        _agreed,
        '$_agreed\n$_alternative',
        '$_agreed\n\n $_agreed ',
        '$_agreed\n\n$_alternative\n\n$_follow',
        '$_agreed\n\n$_alternative\n$_reply',
        '$_agreed\n\n$_alternative\u2028$_reply',
        '$_agreed\n\n!!!!!!',
        'قصير\n\n$_alternative',
        '${'ك' * 300}\n\n$_alternative',
        '$_agreed\n\n${'ك' * 300}',
      ]) {
        expect(() => split(writer, source, body: body), _failure('gh_invalid'));
      }
      for (final body in [
        '$_agreed\n\nhttps://foo',
        'موافق ٠١٢٣\n\n٤٥٦٧ جدًا',
      ]) {
        expect(() => split(writer, source, body: body), _failure('gh_contact'));
      }
      for (final body in ['$_reply\n\n$_alternative', '$_agreed\n\n$_reply']) {
        expect(() => split(writer, source, body: body), _failure('gh_missing'));
      }
      final max = 'أ${'🌱' * 298}\n\nب${'🌱' * 298}';
      expect(row(reader, split(writer, root, body: max))['body'], max);
      expect(
        row(host, split(writer, source, body: 'موافقك\n\nهنستنى'))['intent'],
        'groundSplit',
      );
    },
  );

  test('Follow-up uses the author’s own words and accepts 6 to 600 runes', () {
    final id = split(writer, source);
    for (final body in [_reply, _agreed, _alternative, _pair]) {
      expect(() => follow(speaker, id, body: body), _failure('gh_missing'));
    }
    for (final body in ['تمام', 'ك' * 601]) {
      expect(() => follow(speaker, id, body: body), _failure('gh_invalid'));
    }
    expect(
      () => follow(speaker, id, body: 'بعتلك على ٠١٢٣٤٥٦٧٨٩'),
      _failure('gh_contact'),
    );
    final max = 'أ${'🌱' * 599}';
    final back = follow(speaker, id, body: max);
    expect(row(host, back)['body'], max);
    withdraw(speaker, back);
    expect(row(host, follow(speaker, id, body: 'هنستنى'))['body'], 'هنستنى');
  });

  test(
    'Losing a distant ancestor detaches both turns and all dependent links',
    () {
      watch(reader);
      final branch = add(host, _reply, parent: root, target: source);
      final id = split(writer, branch);
      final back = follow(host, id);
      final quote = add(reader, _alternative, quote: back);
      final check = add(
        speaker,
        'النقاش خلص على إيه؟',
        parent: root,
        target: id,
        intent: 'careAsk',
      );
      expect(row(reader, quote)['quote_id'], back);
      withdraw(speaker, source);
      for (final turn in [id, back, check]) {
        expect(row(reader, turn)['reply_target_unavailable'], isTrue);
        expect(row(reader, turn), isNot(contains('reply_to')));
        expect(notice(reader, turn), isNull);
      }
      expect(row(writer, quote)['quote_unavailable'], isTrue);
      expect(() => split(reader, branch), _failure('gh_missing'));
    },
  );

  test(
    'A block between participants removes links even for a third reader',
    () {
      watch(reader);
      final id = split(writer, source);
      final back = follow(speaker, id);
      act(speaker, 'block', {'member': writer, 'enabled': true});
      for (final turn in [id, back]) {
        expect(row(reader, turn)['reply_target_unavailable'], isTrue);
        expect(notice(reader, turn), isNull);
      }
      expect(notice(writer, back), isNull);
      expect(() => split(reader, source, body: _pair), returnsNormally);
    },
  );

  test(
    'A report hides the source for that viewer and retires invalid links',
    () {
      final id = split(writer, source);
      final back = follow(speaker, id);
      act(reader, 'report', {'post': source, 'reason': 'privacy'});
      expect(row(reader, id)['reply_target_unavailable'], isTrue);
      expect(row(reader, back)['reply_target_unavailable'], isTrue);
      expect(notice(speaker, id)?['kind'], 'reply');
      act(speaker, 'report', {'post': id, 'reason': 'privacy'});
      expect(notice(speaker, id), isNull);
      expect(row(host, back)['reply_target_unavailable'], isTrue);
      expect(notice(writer, back), isNull);
      expect(() => follow(speaker, id), _failure('gh_missing'));
    },
  );
}
