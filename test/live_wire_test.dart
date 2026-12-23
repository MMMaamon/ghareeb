import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/wire.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _origin = 'http://192.168.1.10:56332';
const _flags = 'pair=1&guest=1';
final _base = Uri.parse('$_origin/?$_flags');
final _host = 'a0' * 32;
final _guest = 'c1' * 32;
const _invite = '100234563';
const _guess = '101234564';
const _result = '104234569';
const _pin = '000045';
const _json = {'content-type': 'application/json; charset=utf-8'};
final _waiting = {
  'state': 'waiting',
  'seconds': 300,
  'token': _host,
  'pin': _pin,
};

http.Response _reply(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: _json);

Matcher _failure(String reason) =>
    throwsA(isA<PairFailure>().having((e) => e.reason, 'reason', reason));

HttpPairWire _wire(MockClientHandler handler) {
  final wire = HttpPairWire(_base, client: MockClient(handler));
  addTearDown(wire.dispose);
  return wire;
}

void main() {
  test('requires the dedicated guest launcher on a private IPv4 address', () {
    for (final address in [
      '10.1.0.2',
      '172.16.0.1',
      '172.31.255.254',
      '192.168.0.3',
    ]) {
      for (final flags in [_flags, 'lite=1&guest=1&pair=1', '$_flags&lite=1']) {
        expect(
          HttpPairWire.supports(Uri.parse('http://$address:56332/?$flags')),
          isTrue,
        );
      }
    }
    for (final url in [
      'https://192.168.1.10:56332/?$_flags',
      'http://user@192.168.1.10:56332/?$_flags',
      'http://192.168.1.10:56331/?$_flags',
      'http://192.168.1.10/?$_flags',
      'file:///Ghareeb.html?$_flags',
      '$_origin/?guest=1',
      '$_origin/?pair=1',
      '$_origin/?$_flags&lite=0',
      '$_origin/?$_flags&pair=1',
      '$_origin/?$_flags&url=example',
      '$_origin/?$_flags#text',
      '$_origin/other?$_flags',
      for (final host in [
        'localhost',
        '127.0.0.1',
        '[::1]',
        '10.0.0.0',
        '10.255.255.255',
        '0.0.0.0',
        '172.15.0.1',
        '172.32.0.1',
        '192.169.0.1',
        '172.16.0.0',
        '192.168.255.255',
        '192.168.1.256',
        '192.168.1.2.test',
        '192.168.01.2',
        '192.168.1',
        'example.com',
      ])
        'http://$host:56332/?$_flags',
    ]) {
      final page = Uri.parse(url);
      expect(HttpPairWire.supports(page), isFalse, reason: url);
      expect(() => HttpPairWire(page), _failure('invalid'));
    }
  });

  test(
    'only the pin, opaque tokens, card codes and explicit consent travel in request bodies',
    () async {
      final sent = <Map<String, Object?>>[];
      final replies = <Object>[
        _waiting,
        {'state': 'joined', 'seconds': 290, 'token': _guest, 'code': _invite},
        {'state': 'joined', 'seconds': 283},
        {'state': 'guessed', 'seconds': 270},
        {'state': 'guessed', 'seconds': 261, 'code': _guess},
        {'state': 'revealed', 'seconds': 241},
        {'state': 'revealed', 'seconds': 240, 'code': _result},
        {'state': 'delivered', 'seconds': 239},
        {'state': 'delivered', 'seconds': 238},
        {'state': 'closed', 'seconds': 0},
      ];
      final wire = _wire((request) async {
        expect(request.method, 'POST');
        expect(request.url, Uri.parse('$_origin/pair/session'));
        expect(request.followRedirects, isFalse);
        expect(request.headers['content-type'], startsWith('application/json'));
        expect(request.headers.containsKey('authorization'), isFalse);
        expect(request.headers.containsKey('cookie'), isFalse);
        sent.add(jsonDecode(request.body) as Map<String, Object?>);
        return _reply(replies.removeAt(0));
      });
      final started = await wire.create(_invite);
      expect(started.token, _host);
      expect(started.pin, _pin);
      expect(started.seconds, 300);
      final joined = await wire.join(started.pin!);
      expect(joined.token, _guest);
      expect(joined.code, _invite);
      expect((await wire.poll(_host)).code, isNull);
      expect((await wire.guess(_guest, _guess)).state, 'guessed');
      expect((await wire.poll(_host)).code, _guess);
      expect(
        (await wire.reveal(_host, _result, consent: true)).state,
        'revealed',
      );
      expect((await wire.poll(_guest)).code, _result);
      expect((await wire.acknowledge(_guest)).state, 'delivered');
      expect((await wire.poll(_host)).state, 'delivered');
      expect((await wire.close(_guest)).state, 'closed');
      final id = matches(RegExp(r'^[0-9a-f]{32}$'));
      expect(sent, [
        {'op': 'create', 'code': _invite, 'request': id},
        {'op': 'join', 'pin': _pin, 'request': id},
        {'op': 'poll', 'token': _host},
        {'op': 'guess', 'token': _guest, 'code': _guess},
        {'op': 'poll', 'token': _host},
        {'op': 'reveal', 'token': _host, 'code': _result, 'consent': true},
        {'op': 'poll', 'token': _guest},
        {'op': 'ack', 'token': _guest},
        {'op': 'poll', 'token': _host},
        {'op': 'close', 'token': _guest},
      ]);
      expect(sent[0]['request'], isNot(sent[1]['request']));
    },
  );

  test(
    'rejects bad inputs and missing consent before starting a request',
    () async {
      final wire = _wire((_) async => fail('must not send'));
      await expectLater(wire.create('a note'), _failure('invalid'));
      await expectLater(wire.join('1234567'), _failure('invalid'));
      await expectLater(wire.guess(_guest, '١٠١٢٣٤٥٦٤'), _failure('invalid'));
      await expectLater(wire.poll('abc'), _failure('invalid'));
      await expectLater(wire.acknowledge('abc'), _failure('invalid'));
      await expectLater(wire.close('0' * 65), _failure('invalid'));
      await expectLater(
        wire.reveal(_host, _result, consent: false),
        _failure('invalid'),
      );
    },
  );

  test(
    'a lost response reuses one request key only within its own attempt',
    () async {
      final attempts = <String>[];
      final wire = _wire((r) async {
        attempts.add(r.body);
        if (attempts.length.isOdd) {
          throw http.ClientException('connection lost');
        }
        return _reply(_waiting);
      });
      await wire.create(_invite);
      await wire.create(_invite);
      expect(attempts, hasLength(4));
      expect(attempts[0], attempts[1]);
      expect(attempts[2], attempts[3]);
      expect(attempts[2], isNot(attempts[0]));
      final failures = <String>[];
      final bad = _wire((r) async {
        failures.add(r.body);
        throw TimeoutException('failed');
      });
      await expectLater(bad.join(_pin), _failure('offline'));
      expect(failures, hasLength(2));
      expect(failures.first, failures.last);
      await expectLater(
        bad.reveal(_host, _result, consent: true),
        _failure('offline'),
      );
      expect(failures, hasLength(3));
      await expectLater(bad.acknowledge(_guest), _failure('offline'));
      expect(failures, hasLength(4));
    },
  );

  test(
    'only protocol rejections survive transport, with no automatic PIN retry',
    () async {
      for (final reason in [
        'gone',
        'busy',
        'wrong',
        'locked',
        'invalid',
        'unexpected error',
      ]) {
        var calls = 0;
        final wire = _wire((_) async {
          calls++;
          return _reply({'error': reason}, 400);
        });
        await expectLater(
          wire.join(_pin),
          _failure(reason == 'unexpected error' ? 'invalid' : reason),
        );
        expect(calls, 1);
      }
    },
  );

  test(
    'malformed, oversized, over-sharing and out-of-turn replies fail closed',
    () async {
      for (final malformed in [
        http.Response('{', 200, headers: _json),
        http.Response(jsonEncode(_waiting), 200),
        _reply([]),
        _reply({..._waiting, 'extra': 'x' * 1100}),
        _reply({..._waiting, 'code': _invite}),
        _reply({..._waiting, 'pin': 123456}),
        _reply({..._waiting, 'token': 'f' * 63}),
        _reply({..._waiting, 'seconds': 301}),
        _reply({..._waiting, 'seconds': 0}),
        _reply({..._waiting, 'seconds': 0.1}),
        _reply({..._waiting, 'state': 'finished'}),
        _reply({'state': 'closed', 'seconds': 0, 'code': _result}),
        _reply({'error': 'gone', 'note': 'private'}, 410),
      ]) {
        final wire = _wire((_) async => malformed);
        await expectLater(wire.create(_invite), _failure('invalid'));
      }
      final wire = _wire(
        (_) async => _reply({'state': 'joined', 'seconds': 200}),
      );
      await expectLater(wire.join(_pin), _failure('invalid'));
      await expectLater(
        wire.reveal(_host, _result, consent: true),
        _failure('invalid'),
      );
      await expectLater(wire.close(_host), _failure('invalid'));
      final stale = _wire((_) async => _reply(_waiting));
      await expectLater(stale.poll(_host), _failure('invalid'));
    },
  );

  test('receipts never carry codes, secrets, or extra metadata', () async {
    for (final extra in [
      {'code': _result},
      {'token': _guest},
      {'pin': _pin},
      {'name': 'guest'},
    ]) {
      final wire = _wire(
        (_) async => _reply({'state': 'delivered', 'seconds': 25, ...extra}),
      );
      await expectLater(wire.acknowledge(_guest), _failure('invalid'));
      await expectLater(wire.poll(_host), _failure('invalid'));
    }
    final wrong = _wire(
      (_) async => _reply({'state': 'revealed', 'seconds': 24}),
    );
    await expectLater(wrong.acknowledge(_guest), _failure('invalid'));
  });

  test('discard replies after disposal and never follow a redirect', () async {
    final pending = Completer<http.Response>();
    final wire = _wire((_) => pending.future);
    final opening = wire.create(_invite);
    wire.dispose();
    pending.complete(_reply(_waiting));
    await expectLater(opening, _failure('offline'));
    await expectLater(wire.poll(_host), _failure('offline'));
    final redirect = _wire(
      (r) async => http.Response(
        '',
        307,
        headers: {'location': 'https://example.invalid'},
      ),
    );
    await expectLater(redirect.join(_pin), _failure('offline'));
  });
}
