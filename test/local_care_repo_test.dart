import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

const _story = 'بعد فترة من الغياب رجعت أقابل أصحابي.';
const _reply = 'أنا كمان اتشجعت أكلم صاحبي بعد غياب طويل.';
const _ask = 'فاكر إنك كنت متردد. حابب تحكي عملت إيه؟';
const _update = 'قعدنا سوا وسمعنا بعض لحد آخر الكلام.';

Matcher _failure(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

void main() {
  late LocalWorld w;
  late String host, speaker, asker, reader, root, original;
  void act(String actor, String op, Json data) {
    w.useExample(actor);
    w.mutate({'viewer': actor, 'op': op, ...data});
  }

  String publish(
    String actor,
    String body, {
    String? intent,
    String? parent,
    String? target,
    String? key,
    String topic = 'life',
  }) {
    final id = key ?? w.uuid();
    act(actor, 'publish', {
      'kind': parent == null ? 'story' : 'reply',
      'topic': topic,
      'id': id,
      'body': body,
      if (parent != null) 'parent': parent,
      if (target != null) 'replyTo': target,
      if (intent != null) 'intent': intent,
    });
    return id;
  }

  String ask(String actor, String source, {String? key, String body = _ask}) =>
      publish(
        actor,
        body,
        parent: root,
        target: source == root ? null : source,
        intent: 'careAsk',
        key: key,
      );
  String answer(String actor, String question, {String body = _update}) =>
      publish(
        actor,
        body,
        parent: root,
        target: question,
        intent: 'careUpdate',
      );

  void plan(String actor, String source, {bool enabled = true}) =>
      act(actor, 'later', {'post': source, 'enabled': enabled});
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
    asker = w.addMember(2);
    reader = w.addMember(3);
    w.examples.addAll(w.members.keys);
    root = publish(host, _story);
    original = publish(speaker, _reply, parent: root, intent: 'relate');
  });

  test('Later is private, ordered and independent of saves and watches', () {
    final beforeHost = feed(host);
    final beforeSpeaker = feed(speaker);
    plan(asker, root);
    plan(asker, original);
    plan(asker, root);
    expect(w.later, hasLength(2));
    expect(feed(asker)['later'], [original, root]);
    expect(feed(asker)['saved'], isEmpty);
    expect(feed(asker)['watched'], isEmpty);
    expect(feed(host), beforeHost);
    expect(feed(speaker), beforeSpeaker);
    expect(feed(reader)['later'], isEmpty);
    plan(reader, original);
    act(asker, 'save', {'post': original, 'enabled': true});
    plan(asker, original, enabled: false);
    plan(asker, original, enabled: false);
    expect(feed(asker)['saved'], [original]);
    expect(feed(asker)['later'], [root]);
    expect(feed(reader)['later'], [original]);
  });

  test('Older tabs and current tabs restore without mixing queues', () {
    plan(asker, original);
    final encoded = w.encode();
    final old = (jsonDecode(encoded) as Json)..remove('later');
    w = LocalWorld.decode(jsonEncode(old));
    expect(feed(asker)['later'], isEmpty);
    expect(row(asker, original)['body'], _reply);
    w = LocalWorld.decode(encoded);
    expect(w.viewer, asker);
    expect(feed(asker)['later'], [original]);
    expect(feed(speaker)['later'], isEmpty);
    expect(
      () => act(asker, 'later', {
        'post': original,
        'viewer': reader,
        'enabled': false,
      }),
      _failure('gh_session'),
    );
    expect(
      () => act(asker, 'later', {'post': original, 'enabled': 0}),
      _failure('gh_invalid'),
    );
    expect(feed(asker)['later'], [original]);
  });

  test('Only the exact successful ask consumes its author’s reminder', () {
    plan(asker, root);
    plan(asker, original);
    plan(reader, original);
    publish(asker, _ask, parent: root, target: original);
    expect(() => ask(asker, original, body: 'إزيك؟'), _failure('gh_invalid'));
    expect(feed(asker)['later'], [original, root]);
    final q = ask(asker, original);
    expect(ask(asker, original, key: q), q);
    expect(() => ask(asker, original), _failure('gh_duplicate'));
    expect(feed(asker)['later'], [root]);
    expect(feed(reader)['later'], [original]);
    expect(() => plan(asker, original), _failure('gh_missing'));
    final another = ask(reader, original);
    expect(another, isNot(q));
    expect(feed(reader)['later'], isEmpty);
    expect(feed(asker)['later'], [root]);
    withdraw(asker, q);
    plan(asker, original);
    expect(ask(asker, original), isNot(q));
  });

  test(
    'Ordinary replies do not answer a check-in or impersonate the speaker',
    () {
      final q = ask(asker, original);
      publish(speaker, _update, parent: root, target: q, intent: 'support');
      publish(reader, _update, parent: root, target: q);
      for (final other in [host, reader, asker]) {
        expect(() => answer(other, q), _failure('gh_missing'));
      }
      expect(() => answer(speaker, original), _failure('gh_missing'));
      expect(() => answer(speaker, q, body: _reply), _failure('gh_missing'));
      expect(() => answer(speaker, q, body: _ask), _failure('gh_missing'));
      final update = answer(speaker, q);
      expect(row(reader, update)['reply_to'], q);
      expect(() => answer(speaker, q), _failure('gh_duplicate'));
      withdraw(speaker, update);
      expect(answer(speaker, q), isNot(update));
      final onRoot = ask(asker, root);
      final returned = answer(host, onRoot);
      expect(row(speaker, returned)['reply_to'], onRoot);
      expect(notice(host, onRoot)?['kind'], 'reply');
      expect(notice(asker, returned)?['kind'], 'reply');
    },
  );

  test(
    'Only the intended recipient gets a reply alert, watchers get watch',
    () {
      watch(reader);
      final sibling = publish(
        speaker,
        'وفي نفس اليوم رجعت أكلم جارنا.',
        parent: root,
      );
      final q = ask(asker, original);
      final other = ask(asker, sibling);
      final update = answer(speaker, q);
      expect(row(reader, q)['reply_to'], original);
      expect(row(reader, other)['reply_to'], sibling);
      expect(row(reader, update)['reply_to'], q);
      for (final (id, recipient, actor) in [
        (q, speaker, asker),
        (update, asker, speaker),
      ]) {
        expect(notice(recipient, id), containsPair('kind', 'reply'));
        expect(notice(recipient, id), containsPair('actor', actor));
        expect(notice(recipient, id), containsPair('post', id));
        expect(notice(host, id), isNull);
        expect(notice(actor, id), isNull);
        expect(notice(reader, id)?['kind'], 'watch');
      }
    },
  );

  test(
    'No self-asks, nested inquiries, cross-thread links or unwanted asks',
    () {
      final listen = publish(host, 'محتاج حد يسمعني بس.', intent: 'listen');
      final q = ask(asker, original);
      final update = answer(speaker, q);
      for (final id in [listen, q, update]) {
        expect(() => plan(reader, id), _failure('gh_missing'));
        expect(
          () => publish(
            reader,
            _ask,
            intent: 'careAsk',
            parent: id == listen ? listen : root,
            target: id == listen ? null : id,
          ),
          _failure('gh_missing'),
        );
      }
      expect(() => ask(host, root), _failure('gh_missing'));
      expect(() => plan(speaker, original), _failure('gh_missing'));
      expect(() => ask(speaker, original), _failure('gh_missing'));
      expect(
        () => publish(
          reader,
          _ask,
          parent: listen,
          target: original,
          intent: 'careAsk',
        ),
        _failure('gh_missing'),
      );
      expect(
        () => publish(
          reader,
          _ask,
          parent: root,
          intent: 'careAsk',
          topic: 'work',
        ),
        _failure('gh_missing'),
      );
      final underListen = publish(asker, _reply, parent: listen);
      plan(reader, underListen);
      final child = publish(
        reader,
        _ask,
        intent: 'careAsk',
        parent: listen,
        target: underListen,
      );
      expect(row(reader, child)['reply_to'], underListen);
    },
  );

  test(
    'Both check-in intents screen text and only allow 6–600 runes on replies',
    () {
      for (final mode in ['careAsk', 'careUpdate']) {
        expect(
          () => publish(reader, _reply, intent: mode),
          _failure('gh_invalid'),
        );
      }
      expect(() => ask(asker, original, body: _reply), _failure('gh_missing'));
      expect(
        () => ask(asker, original, body: 'كلّمني على ٠١٢٣٤٥٦٧٨٩'),
        _failure('gh_contact'),
      );
      expect(
        () => ask(asker, original, body: 'ك' * 601),
        _failure('gh_invalid'),
      );
      final q = ask(asker, original, body: 'ي${'🌱' * 599}');
      expect(() => answer(speaker, q, body: 'تمام'), _failure('gh_invalid'));
      expect(() => answer(speaker, q, body: 'ب' * 601), _failure('gh_invalid'));
      expect(
        () => answer(speaker, q, body: 'كويس http://test'),
        _failure('gh_contact'),
      );
      final update = answer(speaker, q, body: 'كويسين');
      expect(row(reader, update)['body'], 'كويسين');
    },
  );

  test(
    'No participant or watcher sees a reconstructed exchange after withdrawal',
    () {
      watch(reader);
      final branch = publish(
        reader,
        'رجعت أكلمه وسألته محتاج إيه.',
        parent: root,
        target: original,
      );
      final q = ask(asker, branch);
      final update = answer(reader, q);
      plan(host, branch);
      withdraw(speaker, original);
      expect(feed(host)['later'], isEmpty);
      expect(() => ask(host, branch), _failure('gh_missing'));
      expect(() => plan(host, branch), _failure('gh_missing'));
      for (final id in [q, update]) {
        for (final person in [host, reader, asker]) {
          final item = row(person, id);
          expect(item['reply_target_unavailable'], isTrue);
          expect(item.containsKey('reply_to'), isFalse);
          expect(notice(person, id), isNull);
        }
      }
      expect(jsonEncode(feed(host)), isNot(contains(original)));
    },
  );

  test(
    'A block between participants detaches links for an independent reader',
    () {
      watch(reader);
      final q = ask(asker, original);
      final update = answer(speaker, q);
      act(speaker, 'block', {'member': asker, 'enabled': true});
      for (final id in [q, update]) {
        expect(row(reader, id)['reply_target_unavailable'], isTrue);
        expect(notice(reader, id), isNull);
      }
      expect(notice(asker, update), isNull);
      expect(() => plan(asker, original), _failure('gh_missing'));
    },
  );

  test(
    'A report hides the source, its queue item and previously addressed care links',
    () {
      final q = ask(asker, original);
      plan(reader, original);
      act(reader, 'report', {'post': original, 'reason': 'privacy'});
      expect(feed(reader)['later'], isEmpty);
      expect(row(reader, q)['reply_target_unavailable'], isTrue);
      expect(notice(speaker, q)?['kind'], 'reply');
      act(speaker, 'report', {'post': q, 'reason': 'privacy'});
      expect(() => answer(speaker, q), _failure('gh_missing'));
      expect(row(host, q)['reply_target_unavailable'], isTrue);
      expect(notice(speaker, q), isNull);
    },
  );
}
