import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/voice.dart';
import 'package:ghareeb/local/world.dart';

const _post = 'زميلي وقف في نص كلامه والناس بدأت تردّ.';
const _answer = 'طلبت منهم يسيبوه يكمل كلامه.';
const _line = 'لو تحب تكمّل، أنا سامعك.';
const _reason = 'عشان يختار هو يتكلم ولا يستنى شوية.';
const _words = '$_line\n\n$_reason';
const _note = 'دي المرة اللي افتكرت فيها أستأذن.';

Matcher _fails(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

void main() {
  late LocalWorld w;
  late String host, speaker, writer, reader, root, source;

  void act(String person, String op, Json args) {
    w.useExample(person);
    w.mutate({'op': op, 'viewer': person, ...args});
  }

  String publish(
    String actor,
    String text, {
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
      'body': text,
      ...extra,
    });
    return id;
  }

  String speak(
    String person,
    String to, {
    String? key,
    String body = _words,
    Json extra = const {},
  }) => publish(
    person,
    body,
    parent: root,
    target: to == root ? null : to,
    intent: VoiceLine.wire,
    key: key,
    extra: extra,
  );

  Json feed(String person) {
    w.useExample(person);
    return w.feed();
  }

  Entry read(String person, String id) =>
      Community.fromJson(feed(person)).entries[id]!;
  Json? notice(String person, String id) =>
      (feed(person)['activity'] as List<Json>)
          .where((a) => a['id'] == id)
          .firstOrNull;

  void pick(String post) =>
      act(writer, 'pick', {'post': post, 'lens': 'retry', 'note': _note});

  void detached(String who, String id) {
    final row = read(who, id);
    expect(row.body, _words);
    expect(row.isVoice, isFalse);
    expect(row.spokenLine, isEmpty);
    expect(row.spokenReason, isEmpty);
    expect(row.replyTo, isNull);
    expect(row.replyTargetUnavailable, isTrue);
    expect(notice(who, id), isNull);
    expect(jsonEncode(feed(who)['picks']), isNot(contains(_note)));
  }

  setUp(() {
    w = LocalWorld();
    host = w.addMember(0);
    speaker = w.addMember(1);
    writer = w.addMember(2);
    reader = w.addMember(3);
    w.examples.addAll(w.members.keys);
    root = publish(host, _post);
    source = publish(speaker, _answer, parent: root);
  });

  test(
    'Different perspectives on the same reply retain their exact recipient and author',
    () {
      act(reader, 'watch', {'post': root, 'enabled': true});
      final onPost = speak(writer, root);
      final first = speak(
        writer,
        source,
        extra: {'author_id': speaker, 'selectedText': 'تزوير'},
      );
      final second = speak(
        host,
        source,
        body: 'مين حابب يسمع الباقي؟\n\nهسيب له وقت يلمّ أفكاره.',
      );
      w = LocalWorld.decode(w.encode());
      final voice = read(reader, first);
      expect(voice.isVoice, isTrue);
      expect(voice.spokenLine, _line);
      expect(voice.spokenReason, _reason);
      expect(voice.authorId, writer);
      expect(voice.replyTo, source);
      expect(voice.parent, root);
      expect(read(reader, second).authorId, host);
      expect(read(reader, second).replyTo, source);
      expect(read(reader, onPost).replyTo, isNull);
      expect(notice(host, onPost)?['kind'], 'reply');
      expect(notice(host, first), isNull);
      expect(notice(speaker, first)?['post'], first);
      expect(notice(speaker, second)?['actor'], host);
      expect(notice(reader, first)?['kind'], 'watch');
      expect(jsonEncode(notice(speaker, first)), isNot(contains(_line)));
      expect(w.encode(), isNot(contains('تزوير')));
      expect(w.impacts, isEmpty);
    },
  );

  test(
    'At most one active voice per speaker per target and retries never replace words',
    () {
      final id = speak(writer, source);
      final created = w.posts[id]!['created_at'];
      expect(speak(writer, source, key: id), id);
      expect(w.posts[id]!['created_at'], created);
      expect(w.posts, hasLength(3));
      expect(() => speak(writer, source), _fails('gh_duplicate'));
      expect(() => speak(writer, root, key: id), _fails('gh_invalid'));
      expect(
        () => speak(writer, source, key: id, body: '$_words!'),
        _fails('gh_invalid'),
      );
      expect(
        () => publish(writer, _words, parent: root, target: source, key: id),
        _fails('gh_invalid'),
      );
      act(writer, 'withdraw', {'post': id});
      expect(() => speak(writer, source, key: id), _fails('gh_invalid'));
      expect(speak(writer, source), isNot(id));
    },
  );

  test(
    'A response remains open to ordinary replies, sentence replies and private reactions',
    () {
      final id = speak(writer, root);
      expect(() => speak(reader, id), _fails('gh_missing'));
      final back = publish(speaker, _answer, parent: root, target: id);
      final sentence = publish(
        host,
        _post,
        parent: root,
        target: id,
        extra: {'passage': 1},
      );
      expect(notice(writer, back)?['kind'], 'reply');
      expect(read(reader, back).isVoice, isFalse);
      expect(read(reader, sentence).passage, 1);
      act(speaker, 'impact', {'post': id, 'kind': 'support'});
      expect(notice(writer, w.impacts.single['id'] as String)?['post'], id);
      expect(notice(reader, w.impacts.single['id'] as String), isNull);
    },
  );

  test('Malformed shapes and incompatible fields are rejected', () {
    for (final body in [
      '',
      _line,
      '$_line\n$_reason',
      'ناقص\n\n$_reason',
      '$_line\n\nقصير',
      '$_line\n\n$_line',
      '$_line\n\n$_reason\n\n$_answer',
      '$_line\n\n$_reason\r',
      '$_line\n\n$_reason\u2029$_answer',
      '$_line\n\n$_reason\u0001',
      '${'ك' * 241}\n\n$_reason',
      '$_line\n\n${'أ' * 301}',
    ]) {
      expect(() => speak(writer, root, body: body), _fails('gh_invalid'));
    }
    for (final extra in <Json>[
      {'body': false},
      {'kind': 'ask'},
      {'parent': null},
      {'passage': 0},
      {'quoteId': source},
    ]) {
      expect(() => speak(writer, root, extra: extra), _fails('gh_invalid'));
    }
    expect(
      () => publish(writer, _words, intent: VoiceLine.wire),
      _fails('gh_invalid'),
    );
    expect(w.posts, hasLength(2));
  });

  test(
    'Limits use Unicode code points and text is screened across both fields',
    () {
      final upper = 'ك${'👐' * 239}\n\nل${'🙂' * 299}';
      final id = speak(writer, root, body: upper);
      expect(read(reader, id).spokenLine.runes, hasLength(240));
      expect(read(reader, id).spokenReason.runes, hasLength(300));
      expect(VoiceLine.validate(' أسألهم \n\n أحترمه '), 'أسألهم\n\nأحترمه');
      for (final body in [
        'اتصل على ٠١٢٣\n\n٤٥٦٧ وهقولك',
        '$_line\n\nتابعني على www.example.com',
        'ftp: نص الكلام\n\n$_reason',
      ]) {
        expect(() => speak(writer, source, body: body), _fails('gh_contact'));
      }
    },
  );

  test(
    'No self answer, cross-thread attribution, copied paragraph or impersonation',
    () {
      final other = publish(host, _line);
      final split = publish(speaker, '$_answer\n\n$_post', parent: root);
      expect(() => speak(host, root), _fails('gh_missing'));
      expect(() => speak(speaker, source), _fails('gh_missing'));
      expect(
        () => speak(writer, source, extra: {'parent': other}),
        _fails('gh_missing'),
      );
      expect(
        () => speak(writer, source, extra: {'topic': 'life'}),
        _fails('gh_missing'),
      );
      expect(
        () => speak(writer, source, extra: {'viewer': host}),
        _fails('gh_session'),
      );
      expect(
        () => speak(writer, source, body: '$_answer\n\n$_reason'),
        _fails('gh_missing'),
      );
      expect(
        () => speak(writer, split, body: '$_line\n\n$_post'),
        _fails('gh_missing'),
      );
    },
  );

  test('Listening-only roots are honored even on nested replies', () {
    root = publish(host, _post, intent: 'listen');
    final nested = publish(speaker, _answer, parent: root, intent: 'support');
    expect(() => speak(writer, root), _fails('gh_missing'));
    expect(() => speak(writer, nested), _fails('gh_missing'));
    expect(publish(writer, _line, parent: root, target: nested), isNotEmpty);
  });

  test(
    'Withdrawn exact source cannot be substituted by a matching sibling',
    () {
      final id = speak(writer, source);
      pick(id);
      final sibling = publish(speaker, _answer, parent: root);
      act(speaker, 'withdraw', {'post': source});
      w = LocalWorld.decode(w.encode());
      detached(reader, id);
      expect(() => pick(id), _fails('gh_missing'));
      expect(() => speak(writer, source, key: id), _fails('gh_missing'));
      expect(speak(writer, sibling), isNotEmpty);
    },
  );

  test(
    'A block on any turn of the branch severs the exchange for bystanders',
    () {
      final nested = publish(host, _post, parent: root, target: source);
      final id = speak(writer, nested);
      pick(id);
      act(reader, 'watch', {'post': root, 'enabled': true});
      act(speaker, 'block', {'member': writer, 'enabled': true});
      detached(reader, id);
      expect(() => speak(writer, nested, key: id), _fails('gh_missing'));
      expect(() => speak(writer, nested), _fails('gh_missing'));
    },
  );

  test(
    'Reports remove only affected links, and unlinking a quotation revokes later replies',
    () {
      final id = speak(writer, source);
      act(reader, 'report', {'post': source, 'reason': 'privacy'});
      detached(reader, id);
      expect(read(host, id).isVoice, isTrue);
      root = publish(host, _post, extra: {'quoteId': source});
      final linked = speak(writer, root);
      pick(linked);
      expect(read(speaker, linked).isVoice, isTrue);
      act(speaker, 'unlink', {'post': root});
      detached(speaker, linked);
      expect(() => speak(writer, root, key: linked), _fails('gh_missing'));
      expect(() => speak(speaker, root), _fails('gh_missing'));
    },
  );

  test(
    'Corrupt stored voice records cannot bypass screening or invent a new anchor',
    () {
      final id = speak(writer, source);
      pick(id);
      for (final raw in <Object>['$_line\n\nwww.example.com', _line, false]) {
        w.posts[id]!['body'] = raw;
        w = LocalWorld.decode(w.encode());
        final board = Community.fromJson(feed(reader));
        expect(board.entries, isNot(contains(id)));
        expect(notice(speaker, id), isNull);
        expect(jsonEncode(feed(reader)['picks']), isNot(contains(_note)));
      }
    },
  );

  test('A restored duplicate is never presented as another perspective', () {
    final id = speak(writer, source);
    final copy = w.uuid();
    w.posts[copy] = {...w.posts[id]!, 'id': copy, 'created_at': w.now()};
    w = LocalWorld.decode(w.encode());
    final board = Community.fromJson(feed(reader));
    expect(board.entries[id]!.isVoice, isTrue);
    expect(board.entries, isNot(contains(copy)));
    expect(notice(speaker, copy), isNull);
    act(reader, 'report', {'post': id, 'reason': 'privacy'});
    expect(Community.fromJson(feed(reader)).entries, isNot(contains(copy)));
  });
}
