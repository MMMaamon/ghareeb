import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

// Opaque fixtures for the wire contract. Encryption is performed by the
// existing vault before the adapter receives an envelope.
final _box = 'a2' * 60;
final _another = '3f' * 64;
Matcher _error(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));
List<Json> _rows(Json data, [String key = 'messages']) =>
    (data[key] as List<dynamic>).cast<Json>();

class _Pair {
  final w = LocalWorld()..clock = DateTime.utc(2026, 9, 1, 12);
  late final String a, b, c;
  _Pair() {
    a = w.addMember(0);
    b = w.addMember(1);
    c = w.addMember(2);
    w.publicKeys.addAll({
      a: '04${'11' * 64}',
      b: '04${'22' * 64}',
      c: '04${'33' * 64}',
    });
    link(a, b);
    link(b, a);
  }

  void link(String me, String peer, {bool enabled = true, bool block = false}) {
    w.viewer = me;
    w.socialAction({
      'op': block ? 'block' : 'follow',
      'viewer': me,
      'member': peer,
      'enabled': enabled,
    });
  }

  Json read(String me, [String? peer, int? before]) {
    w.viewer = me;
    return w.direct(peer, before: before);
  }

  Json send(String me, String peer, {String? id, String? box}) {
    final request = <String, dynamic>{
      'op': 'send',
      'id': id ?? w.uuid(),
      'viewer': me,
      'member': peer,
      'box': box ?? _box,
      'channel': read(me, peer)['channel'],
    };
    expect(w.direct(peer, write: request), {'ok': true});
    return request;
  }

  void action(
    String me,
    String peer,
    String op,
    Json message, {
    String? reason,
  }) {
    w.viewer = me;
    w.direct(
      peer,
      write: {
        'viewer': me,
        'member': peer,
        'op': op,
        'id': message['id'],
        if (reason != null) 'reason': reason,
      },
    );
  }
}

void main() {
  late _Pair p;
  late LocalWorld w;
  late String a, b, c;
  setUp(() {
    p = _Pair();
    w = p.w;
    a = p.a;
    b = p.b;
    c = p.c;
  });

  test(
    'Direct access requires a current identity, mutual consent and both keys',
    () {
      expect(() => p.read('', a), _error('gh_login'));
      expect(() => p.read(a, a), _error('gh_forbidden'));
      p.link(c, a);
      expect(() => p.read(a, c), _error('gh_forbidden'));
      expect(() => p.read(c, a), _error('gh_forbidden'));
      final origin = p.read(a, b);
      expect(origin['pub'], w.publicKeys[b]);
      expect(p.read(b, a)['channel'], origin['channel']);
      expect((origin['channel'] as String).length, 73);
      final input = <String, dynamic>{
        'op': 'send',
        'viewer': a,
        'member': b,
        'channel': origin['channel'],
        'id': w.uuid(),
        'box': _box,
      };
      expect(() => w.direct(b, write: input), _error('gh_session'));
      w.viewer = a;
      expect(() => w.direct(c, write: input), _error('gh_session'));
      w.publicKeys.remove(b);
      expect(() => w.direct(b, write: input), _error('gh_key'));
      expect(() => p.read(b, a), _error('gh_key'));
      expect(() => p.read(a, b), _error('gh_key'));
      expect(w.messages, isEmpty);
    },
  );

  test(
    'Ciphertext is the only message data accepted, with bounded hex sizes',
    () {
      final request = <String, dynamic>{
        'op': 'send',
        'channel': p.read(a, b)['channel'],
        'viewer': a,
        'member': b,
        'id': w.uuid(),
        'box': _box,
      };
      for (final value in <Object?>[
        null,
        12,
        {},
        'ef' * 28,
        'ff' * 4829,
        'aa0' * 21,
        'FF' * 40,
        'gh' * 30,
      ]) {
        expect(
          () => w.direct(b, write: {...request, 'box': value}),
          _error('gh_invalid'),
        );
      }
      expect(
        () => w.direct(b, write: {...request, 'body': 'خاص'}),
        _error('gh_invalid'),
      );
      expect(
        () => w.direct(b, write: {...request, 'id': 'invalid'}),
        _error('gh_invalid'),
      );
      expect(w.messages, isEmpty);
      for (final n in [29, 4828]) {
        final box = 'a1' * n;
        p.send(a, b, box: box);
        expect(_rows(p.read(b, a)).first['box'], box);
      }
      expect(w.messages.any((m) => m.containsKey('body')), isFalse);
      expect(() => p.read(b, a, -1), _error('gh_invalid'));
    },
  );

  test(
    'Switching personas delivers only to the selected peer and leaves no previews',
    () {
      final original = p.send(a, b);
      final copy = p.send(a, b, id: original['id'] as String);
      expect(copy, original);
      expect(w.messages, hasLength(1));
      expect(
        () => w.direct(b, write: {...original, 'box': _another}),
        _error('gh_invalid'),
      );
      expect(w.hasUnread(b), isTrue);
      expect(w.hasUnread(a), isFalse);
      expect(w.hasUnread(c), isFalse);
      final inbox = p.read(b);
      expect(_rows(inbox, 'conversations').single, {
        'member': a,
        'unread': true,
        'lastAt': w.messages.single['created_at'],
      });
      expect(w.feed()['hasUnreadDirect'], isTrue);
      for (final snapshot in [w.feed(), inbox, p.read(a)]) {
        final text = jsonEncode(snapshot);
        for (final field in [
          original['id'],
          _box,
          original['channel'],
          ...w.publicKeys.values,
        ]) {
          expect(text, isNot(contains(field)));
        }
      }
      p.link(c, a);
      p.link(a, c);
      expect(_rows(p.read(c, a)), isEmpty);
      expect(() => p.action(c, a, 'seen', original), _error('gh_missing'));
      expect(
        () => p.action(c, a, 'report', original, reason: 'spam'),
        _error('gh_missing'),
      );
      expect(_rows(p.read(b, a)).single['mine'], isFalse);
      final reply = p.send(b, a, box: _another);
      expect(_rows(p.read(a, b)).map((row) => row['id']), [
        reply['id'],
        original['id'],
      ]);
      expect(_rows(p.read(a, b)).map((row) => row['mine']), [false, true]);
    },
  );

  test('A persisted conversation still belongs to the original pair', () {
    final people = LocalWorld.seeded();
    final first = people.examples[0], second = people.examples[1];
    people.publicKeys[first] = w.publicKeys[a]!;
    people.publicKeys[second] = w.publicKeys[b]!;
    people.useExample(first);
    final session = people.direct(second);
    final id = people.uuid();
    people.direct(
      second,
      write: {
        'op': 'send',
        'id': id,
        'viewer': first,
        'member': second,
        'channel': session['channel'],
        'box': _box,
      },
    );
    final restored = LocalWorld.decode(people.encode());
    restored.useExample(second);
    final page = restored.direct(first);
    expect(page['channel'], session['channel']);
    expect(_rows(page).single['box'], _box);
    expect(_rows(page).single['id'], id);
    expect(restored.snapshot()['hasUnreadDirect'], isTrue);
    expect(jsonEncode(restored.snapshot()), isNot(contains(_box)));
    restored.useExample(people.examples.last);
    expect(() => restored.direct(first), _error('gh_forbidden'));
    expect(restored.snapshot()['hasUnreadDirect'], isFalse);
  });

  test(
    'Inbox badges follow each channel independently when an envelope disappears',
    () {
      p.link(c, b);
      p.link(b, c);
      final first = p.send(a, b);
      w.clock = w.clock!.add(const Duration(seconds: 1));
      final second = p.send(c, b, box: _another);
      final inbox = _rows(p.read(b), 'conversations');
      expect(inbox.map((line) => line['member']), [c, a]);
      expect(inbox.every((line) => line['unread'] == true), isTrue);
      p.action(c, b, 'withdraw', second);
      expect(w.hasUnread(b), isTrue);
      final newer = _rows(p.read(b), 'conversations');
      expect(newer.first['member'], a);
      expect(newer.last, {'member': c, 'unread': false, 'lastAt': null});
      p.action(b, a, 'seen', first);
      expect(w.hasUnread(b), isFalse);
      expect(w.feed()['hasUnreadDirect'], isFalse);
    },
  );

  test(
    'Only the latest outgoing envelope gets a boolean receipt on explicit read',
    () {
      final older = p.send(a, b);
      final newest = p.send(a, b, box: _another);
      expect(
        _rows(
          p.read(b, a),
        ).every((m) => m['unread'] == true && !m.containsKey('seen')),
        isTrue,
      );
      p.action(b, a, 'seen', older);
      expect(w.hasUnread(b), isTrue);
      final sent = _rows(p.read(a, b));
      expect(sent.first['seen'], isFalse);
      expect(sent.last.containsKey('seen'), isFalse);
      p.action(b, a, 'seen', newest);
      expect(w.hasUnread(b), isFalse);
      expect(_rows(p.read(a, b)).first['seen'], isTrue);
      expect(() => p.action(b, a, 'seen', newest), _error('gh_missing'));
      expect(() => p.action(a, b, 'seen', newest), _error('gh_missing'));
    },
  );

  test('Reports are asymmetric, and withdrawal tombstones prevent replay', () {
    final msg = p.send(a, b);
    expect(() => p.action(b, a, 'withdraw', msg), _error('gh_missing'));
    expect(
      () => p.action(a, b, 'report', msg, reason: 'privacy'),
      _error('gh_missing'),
    );
    expect(
      () => p.action(b, a, 'report', msg, reason: 'other'),
      _error('gh_invalid'),
    );
    p.action(b, a, 'report', msg, reason: 'privacy');
    expect(_rows(p.read(b, a)), isEmpty);
    expect(w.hasUnread(b), isFalse);
    expect(_rows(p.read(a, b)).single.containsKey('reason'), isFalse);
    expect(() => p.action(b, a, 'seen', msg), _error('gh_missing'));
    p.action(a, b, 'withdraw', msg);
    expect(_rows(p.read(a, b)), isEmpty);
    expect(w.messages.single['box'], isNull);
    expect(() => w.direct(b, write: msg), _error('gh_invalid'));
  });

  for (final block in [true, false]) {
    test(
      'Starting over after ${block ? 'blocking' : 'unfollowing'} never restores history or accepts an old channel',
      () {
        final old = p.send(a, b);
        p.link(a, b, enabled: block, block: block);
        expect(w.hasUnread(b), isFalse);
        expect(_rows(p.read(a), 'conversations'), isEmpty);
        expect(_rows(p.read(b), 'conversations'), isEmpty);
        expect(() => p.read(a, b), _error('gh_forbidden'));
        expect(() => p.read(b, a), _error('gh_forbidden'));
        if (block) {
          p.link(a, b, enabled: false, block: true);
          p.link(b, a);
        }
        p.link(a, b);
        expect(_rows(p.read(b, a)), isEmpty);
        expect(p.read(a, b)['channel'], isNot(old['channel']));
        expect(
          () => w.direct(b, write: {...old, 'id': w.uuid()}),
          _error('gh_forbidden'),
        );
      },
    );
  }

  test(
    'The send cap includes withdrawn ciphertext and permits exact retries',
    () {
      final first = p.send(a, b);
      p.action(a, b, 'withdraw', first);
      for (var i = 0; i < 29; i++) {
        p.send(a, b);
      }
      final newest = w.messages.last;
      p.send(a, b, id: newest['id'] as String);
      expect(() => p.send(a, b), _error('gh_limit'));
      expect(_rows(p.read(b, a)), hasLength(29));
    },
  );

  test(
    'History pages do not repeat boundary rows and older receipts stay scoped',
    () {
      final first = p.send(b, a);
      p.action(a, b, 'seen', first);
      final ids = [first['id']];
      for (var i = 0; i < 84; i++) {
        if (i % 28 == 0) {
          w.clock = w.clock!.add(const Duration(minutes: 12));
        }
        ids.add(p.send(a, b)['id']);
      }
      final page = p.read(b, a);
      final recent = _rows(page);
      expect(recent, hasLength(80));
      final older = _rows(p.read(b, a, page['before'] as int));
      expect(older, hasLength(5));
      expect(older.last['seen'], isTrue);
      expect([...recent, ...older].map((row) => row['id']), ids.reversed);
      p.action(b, a, 'seen', older.first);
      expect(w.hasUnread(b), isTrue);
      p.action(b, a, 'seen', recent.first);
      expect(w.hasUnread(b), isFalse);
    },
  );
}
