@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/session.dart';
import 'package:ghareeb/live/wire.dart';
import 'package:ghareeb/relay/codes.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// Only substitute the socket. Both participants use the production JSON
// protocol against the same disposable Python room, one request at a time.
const _bridge = r'''
import json, sys
from live_pair import Sessions, ERRORS
sessions = Sessions()
print("ready")
for line in sys.stdin:
    data = sessions.execute(json.loads(line))
    print(json.dumps([ERRORS.get(data.get("error"), 200), data]))
''';

bool _available() {
  if (!File('tool/live_pair.py').existsSync()) return false;
  try {
    return Process.runSync('python3', [
          '-B',
          '-c',
          'import sys; sys.exit(sys.version_info < (3, 9))',
        ]).exitCode ==
        0;
  } on ProcessException {
    return false;
  }
}

void main() {
  test(
    'two Dart peers share or withdraw through the Python room',
    () async {
      final process = await Process.start('python3', [
        '-B',
        '-u',
        '-c',
        _bridge,
      ], workingDirectory: 'tool');
      final output = StreamIterator(
        process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      );
      final errors = process.stderr.drain<void>();
      addTearDown(() async {
        await process.stdin.close();
        await output.cancel();
        expect(await process.exitCode, 0);
        await errors;
      });
      expect(await output.moveNext(), isTrue);
      expect(output.current, 'ready');

      var acks = 0;
      PairWire wire({required bool guest}) => HttpPairWire(
        Uri.parse('http://192.168.1.10:56332/?pair=1&guest=1'),
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/pair/session');
          process.stdin.writeln(request.body);
          expect(await output.moveNext(), isTrue);
          final response = jsonDecode(output.current) as List<Object?>;
          final body = response[1] as Map<String, Object?>;
          final sent = jsonDecode(request.body) as Map<String, Object?>;
          if (sent['op'] == 'ack') {
            expect(guest, isTrue);
            expect(sent.keys, unorderedEquals(['op', 'token']));
            expect(body['state'], 'delivered');
            expect(body.keys, unorderedEquals(['state', 'seconds']));
            acks++;
            // Lose the first response after the real Python room has already
            // committed the receipt. Only a duplicate ack should follow.
            if (acks == 1) throw TimeoutException('lost receipt');
          }
          // Verify the raw reply, before client-side filtering.
          if (guest && body['state'] == 'joined') {
            final card = CardCode.parse(body['code']! as String)!;
            expect(card.kind, CardKind.invite);
            expect(card.optionId, isNull);
          }
          if (guest && body['state'] == 'guessed') {
            expect(body.containsKey('code'), isFalse);
          }
          return http.Response(
            jsonEncode(body),
            response.first! as int,
            headers: const {'content-type': 'application/json'},
          );
        }),
      );

      for (final withdraw in [true, false]) {
        final host = LiveSession.host(
          wire(guest: false),
          scenarios.first,
          'ask',
        );
        final guest = LiveSession.guest(wire(guest: true));
        addTearDown(host.dispose);
        addTearDown(guest.dispose);
        await host.start(consent: true);
        await host.poll();
        expect(host.step, LiveStep.waiting);
        await guest.start(consent: true, pin: host.pin!);
        await guest.poll();
        await host.poll();
        expect(host.step, LiveStep.paired);
        expect(guest.question, scenarios.first);
        expect(guest.answer, isNull);
        await guest.submitGuess('change');
        await host.poll();
        await host.poll();
        expect(host.step, LiveStep.review);
        expect(host.guess, 'change');
        await host.share(consent: false);
        await guest.poll();
        expect(guest.step, LiveStep.sent);
        expect(guest.answer, isNull);
        if (withdraw) {
          await host.end();
          await guest.poll();
          expect(acks, 0);
          expect(guest.answer, isNull);
          expect(guest.question, isNull);
        } else {
          await host.share(consent: true);
          expect(host.step, LiveStep.result);
          expect(host.delivered, isFalse);
          await host.poll();
          expect(host.delivered, isFalse);
          await guest.poll();
          expect(guest.step, LiveStep.result);
          expect(guest.answer, 'ask');
          expect(guest.delivered, isFalse);
          expect(guest.error, isNotNull);
          expect(acks, 1);
          await guest.poll();
          expect(guest.delivered, isTrue);
          expect(guest.error, isNull);
          expect(acks, 2);
          await guest.end();
          await host.poll();
          expect(host.delivered, isTrue);
          expect(host.step, LiveStep.result);
          await host.end();
        }
        expect(guest.step, LiveStep.closed);
        expect(host.step, LiveStep.closed);
      }
    },
    skip: _available() ? false : 'Requires Python 3.9+ and tool/live_pair.py',
  );
}
