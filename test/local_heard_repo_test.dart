import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/heard.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/voice.dart';
import 'package:ghareeb/local/world.dart';

const _post = 'كان فيه حد مش عارف يكمّل كلامه.';
const _source = 'كنت محتاج وقت أرتب كلامي.';
const _line = 'هكمّل الكلام مكانك.';
const _why = 'افتكرت إنك مستني مساعدة.';
const _first = '$_line\n\n$_why';
const _feeling = 'حسّيت إن فرصتي في الكلام راحت.';
const _need = 'كان يهمني إنك تسألني الأول.';
const _note = '$_feeling\n\n$_need';
const _newLine = 'تحب تستنى شوية ولا نرجع لك بعدين؟';
const _again = '$_newLine\n\nعشان تختار وقتك بنفسك.';
const _pick = 'اتعلمت أستأذن قبل ما أتدخل.';

Matcher _fails(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

void main() {
  late LocalWorld w;
  late String host, a, b, reader, root, source, reply;

  void act(String actor, String op, Json args) {
    w.useExample(actor);
    w.mutate({'op': op, 'viewer': actor, ...args});
  }

  String publish(
    String actor,
    String body, {
    String? parent,
    String? target,
    String? intent,
    String? key,
    Json extra = const {},
  }) {
    final id = key ?? w.uuid();
    act(actor, 'publish', {
      'id': id,
      'kind': parent == null ? 'story' : 'reply',
      'topic': 'work',
      'parent': parent,
      'replyTo': target,
      'intent': intent,
      'body': body,
      ...extra,
    });
    return id;
  }

  String write(
    String who,
    String target,
    Heard mode, {
    String? key,
    String? body,
    Json extra = const {},
  }) => publish(
    who,
    body ?? (mode == Heard.note ? _note : _again),
    parent: root,
    target: target,
    intent: mode.wire,
    key: key,
    extra: extra,
  );

  Json feed(String who) {
    w.useExample(who);
    return w.feed();
  }

  Entry read(String who, String id) =>
      Community.fromJson(feed(who)).entries[id]!;
  Json? notice(String who, String id) => (feed(who)['activity'] as List<Json>)
      .where((event) => event['id'] == id)
      .firstOrNull;

  void detached(String who, String id) {
    final row = read(who, id);
    expect(row.body, isIn([_note, _again]));
    expect(row.heard, isNull);
    expect(row.replyTo, isNull);
    expect(row.replyTargetUnavailable, isTrue);
    expect(notice(who, id), isNull);
    expect(jsonEncode(feed(who)['picks']), isNot(contains(_pick)));
  }

  setUp(() {
    w = LocalWorld();
    host = w.addMember(0);
    a = w.addMember(1);
    b = w.addMember(2);
    reader = w.addMember(3);
    w.examples.addAll(w.members.keys);
    root = publish(host, _post);
    source = publish(a, _source, parent: root);
    reply = publish(
      b,
      _first,
      parent: root,
      target: source,
      intent: VoiceLine.wire,
    );
  });

  test(
    'A nested voice and its two authors retain exact links and notifications',
    () {
      act(reader, 'watch', {'post': root, 'enabled': true});
      final note = write(a, reply, Heard.note, extra: {'author_id': host});
      final again = write(b, note, Heard.again);
      w = LocalWorld.decode(w.encode());
      expect(read(reader, reply).isVoice, isTrue);
      final first = read(reader, note), second = read(reader, again);
      expect(first.heard, Heard.note);
      expect(first.body, _note);
      expect(first.replyTo, reply);
      expect(first.parent, root);
      expect(first.authorId, a);
      expect(second.heard, Heard.again);
      expect(second.body, _again);
      expect(second.replyTo, note);
      expect(second.authorId, b);
      expect(second.parent, root);
      expect(notice(b, note)?['kind'], 'reply');
      expect(notice(a, again)?['post'], again);
      expect(notice(a, again)?['actor'], b);
      expect(notice(reader, again)?['kind'], 'watch');
      expect(notice(host, note), isNull);
      expect(notice(host, again), isNull);
      expect(jsonEncode(notice(b, note)), isNot(contains(_feeling)));
      expect(w.impacts, isEmpty);
    },
  );

  test('A direct reply to a post works independently of its siblings', () {
    final other = publish(b, _line, parent: root);
    final note = write(host, other, Heard.note);
    final again = write(b, note, Heard.again);
    expect(read(a, note).replyTo, other);
    expect(read(a, again).replyTo, note);
    expect(notice(host, again)?['kind'], 'reply');
    expect(write(a, reply, Heard.note), isNotEmpty);
  });

  test('Only the two direct participants can speak for themselves', () {
    for (final actor in [host, reader, b]) {
      expect(() => write(actor, reply, Heard.note), _fails('gh_missing'));
    }
    final self = publish(a, _line, parent: root, target: source);
    expect(() => write(a, self, Heard.note), _fails('gh_missing'));
    expect(() => write(a, reply, Heard.again), _fails('gh_missing'));
    expect(
      () => write(a, reply, Heard.note, extra: {'viewer': host}),
      _fails('gh_session'),
    );
    final other = publish(host, _post);
    expect(
      () => write(a, reply, Heard.note, extra: {'parent': other}),
      _fails('gh_missing'),
    );
    final note = write(a, reply, Heard.note);
    for (final actor in [host, reader, a]) {
      expect(() => write(actor, note, Heard.again), _fails('gh_missing'));
    }
    expect(() => write(b, note, Heard.note), _fails('gh_missing'));
    final again = write(b, note, Heard.again);
    for (final mode in Heard.values) {
      expect(() => write(a, again, mode), _fails('gh_missing'));
    }
  });

  test(
    'A turn cannot quote the other speaker or repeat the first phrasing',
    () {
      expect(
        () => write(a, reply, Heard.note, body: '$_feeling\n\n$_why'),
        _fails('gh_missing'),
      );
      final note = write(a, reply, Heard.note);
      for (final body in [
        _first,
        _note,
        '$_line\n\n$_newLine',
        '$_newLine\n\n$_why',
        '$_need\n\n$_newLine',
        'هكمّل   الكلام مكانك.\n\n$_newLine',
      ]) {
        expect(
          () => write(b, note, Heard.again, body: body),
          _fails('gh_missing'),
        );
      }
    },
  );

  test('Invalid shape and incompatible links fail before publishing', () {
    for (final body in [
      '',
      _feeling,
      'قصير\n\n$_need',
      '$_need\n\nقصير',
      '$_need\n\n$_need',
      '$_feeling\n$_need',
      '$_note\n\n$_line',
      '$_note\u2029',
      '$_note\u0001',
      '${'ع' * 301}\n\n$_need',
      '$_need\n\n${'ع' * 301}',
    ]) {
      expect(
        () => write(a, reply, Heard.note, body: body),
        _fails('gh_invalid'),
      );
    }
    for (final extra in <Json>[
      {'body': false},
      {'replyTo': null},
      {'parent': null},
      {'passage': 0},
      {'quoteId': source},
    ]) {
      expect(
        () => write(a, reply, Heard.note, extra: extra),
        _fails('gh_invalid'),
      );
    }
    expect(
      () => publish(a, _note, intent: Heard.note.wire),
      _fails('gh_invalid'),
    );
    expect(w.posts, hasLength(3));
  });

  test(
    'Both paragraphs use rune limits and screen contact across the separator',
    () {
      final body = 'ك${'👐' * 299}\n\n${'ع' * 300}';
      expect(Heard.validate(body), body);
      expect(Heard.validate(' أسألهم \n\n أحترمه '), 'أسألهم\n\nأحترمه');
      for (final text in [
        'اتصل على ٠١٢٣\n\n٤٥٦٧ وهقولك',
        '$_need\n\nتابعني على www.example.com',
        'ftp: نص الكلام\n\n$_need',
      ]) {
        expect(
          () => write(a, reply, Heard.note, body: text),
          _fails('gh_contact'),
        );
      }
    },
  );

  test(
    'Each turn is unique and retries never modify or resurrect the original',
    () {
      final note = write(a, reply, Heard.note);
      final again = write(b, note, Heard.again);
      final created = w.posts[again]!['created_at'];
      expect(write(a, reply, Heard.note, key: note), note);
      expect(write(b, note, Heard.again, key: again), again);
      expect(w.posts[again]!['created_at'], created);
      expect(() => write(a, reply, Heard.note), _fails('gh_duplicate'));
      expect(() => write(b, note, Heard.again), _fails('gh_duplicate'));
      expect(
        () => write(b, note, Heard.again, key: again, body: '$_again!'),
        _fails('gh_invalid'),
      );
      act(b, 'withdraw', {'post': again});
      expect(
        () => write(b, note, Heard.again, key: again),
        _fails('gh_invalid'),
      );
      expect(write(b, note, Heard.again), isNot(again));
    },
  );

  test(
    'Ordinary replies, passage replies, private reactions and saves still work',
    () {
      final note = write(a, reply, Heard.note);
      final again = write(b, note, Heard.again);
      final back = publish(reader, _post, parent: root, target: note);
      final detail = publish(
        reader,
        _post,
        parent: root,
        target: again,
        extra: {'passage': 1},
      );
      expect(read(host, back).heard, isNull);
      expect(notice(a, back)?['kind'], 'reply');
      expect(read(host, detail).passage, 1);
      act(reader, 'impact', {'post': note, 'kind': 'support'});
      final impact = w.impacts.single['id'] as String;
      expect(notice(a, impact)?['post'], note);
      expect(notice(host, impact), isNull);
      act(reader, 'save', {'post': again, 'enabled': true});
      expect(feed(reader)['saved'], contains(again));
      expect(feed(host)['saved'], isEmpty);
    },
  );

  test('A listening-only post or original prevents the invitation', () {
    w.posts[source]!['intent'] = 'listen';
    expect(() => write(a, reply, Heard.note), _fails('gh_missing'));
    root = publish(host, _post, intent: 'listen');
    final nested = publish(a, _source, parent: root, intent: 'support');
    final toA = publish(b, _line, parent: root, target: nested);
    expect(() => write(a, toA, Heard.note), _fails('gh_missing'));
  });

  test(
    'Withdrawing the first reply breaks the chain despite a matching sibling',
    () {
      final note = write(a, reply, Heard.note);
      final again = write(b, note, Heard.again);
      act(b, 'pick', {'post': again, 'lens': 'retry', 'note': _pick});
      publish(b, _first, parent: root, target: source);
      act(b, 'withdraw', {'post': reply});
      w = LocalWorld.decode(w.encode());
      detached(reader, note);
      detached(reader, again);
      detached(a, again);
      expect(
        () => write(a, reply, Heard.note, key: note),
        _fails('gh_missing'),
      );
      expect(
        () => write(b, note, Heard.again, key: again),
        _fails('gh_missing'),
      );
    },
  );

  test(
    'Reports are viewer-specific and blocks break the exchange for bystanders',
    () {
      final note = write(a, reply, Heard.note);
      final again = write(b, note, Heard.again);
      act(reader, 'report', {'post': source, 'reason': 'privacy'});
      detached(reader, note);
      detached(reader, again);
      expect(read(host, again).heard, Heard.again);
      act(a, 'block', {'member': b, 'enabled': true});
      detached(host, note);
      detached(host, again);
      expect(
        () => write(b, note, Heard.again, key: again),
        _fails('gh_missing'),
      );
    },
  );

  test('Unlinking a quotation at the root removes later contextual links', () {
    root = publish(host, _post, extra: {'quoteId': source});
    final direct = publish(b, _line, parent: root);
    final note = write(host, direct, Heard.note);
    final again = write(b, note, Heard.again);
    expect(read(reader, again).heard, Heard.again);
    act(a, 'unlink', {'post': root});
    detached(reader, note);
    detached(reader, again);
    expect(
      () => write(host, direct, Heard.note, key: note),
      _fails('gh_missing'),
    );
  });

  test(
    'Restored malformed rows, duplicates and forged roles cannot reattach',
    () {
      final note = write(a, reply, Heard.note);
      final again = write(b, note, Heard.again);
      final copy = w.uuid();
      w.posts[copy] = {...w.posts[again]!, 'id': copy, 'created_at': w.now()};
      w = LocalWorld.decode(w.encode());
      expect(Community.fromJson(feed(reader)).entries, isNot(contains(copy)));
      expect(notice(a, copy), isNull);
      w.posts.remove(copy);
      w.posts[again]!['author_id'] = host;
      detached(reader, again);
      w.posts[again]!['author_id'] = b;
      for (final body in <Object>[
        '$_feeling\n\nwww.example.com',
        _line,
        false,
      ]) {
        w.posts[note]!['body'] = body;
        w = LocalWorld.decode(w.encode());
        expect(Community.fromJson(feed(reader)).entries, isNot(contains(note)));
        expect(notice(b, note), isNull);
        detached(reader, again);
      }
    },
  );

  test(
    'A malformed ordinary predecessor cannot lend its identity to a turn',
    () {
      final direct = publish(b, _line, parent: root);
      final note = write(host, direct, Heard.note);
      final again = write(b, note, Heard.again);
      final original = w.posts[direct]!;
      for (final invalid in <Json>[
        {'id': source},
        {'body': false},
        {'created_at': 'bad date'},
        {'reply_to': 1},
      ]) {
        w.posts[direct] = {...original, ...invalid};
        w = LocalWorld.decode(w.encode());
        detached(reader, note);
        detached(reader, again);
        expect(
          () => write(host, direct, Heard.note, key: note),
          _fails('gh_missing'),
        );
      }
    },
  );
}
