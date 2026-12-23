import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/session.dart';
import 'package:ghareeb/live/wire.dart';
import 'package:ghareeb/relay/codes.dart';
import 'package:ghareeb/scenarios/catalog.dart';

final _hostKey = 'a' * 64;
final _guestKey = 'b' * 64;
const _pin = '182043';
final _waiting = PairReply(
  state: 'waiting',
  seconds: 300,
  token: _hostKey,
  pin: _pin,
);

PairReply _join(String code) =>
    PairReply(state: 'joined', seconds: 280, token: _guestKey, code: code);

/// This fake has no linked room or owner data. In particular, the only
/// information a guest receives is what the test forwards from the host.
class _Wire implements PairWire {
  final calls = <String>[];
  final closed = <String>[];
  late FutureOr<PairReply> reply;
  PairFailure? failOnce;
  String? invite, guessCode, resultCode, entered, role;
  bool? allowed;
  final onDisposed = Completer<void>();

  Future<PairReply> _send(String op) async {
    calls.add(op);
    final failure = failOnce;
    failOnce = null;
    if (failure != null) throw failure;
    return reply;
  }

  @override
  Future<PairReply> create(String code) {
    invite = code;
    return _send('create');
  }

  @override
  Future<PairReply> join(String pin) {
    entered = pin;
    return _send('join');
  }

  @override
  Future<PairReply> poll(String token) {
    role = token;
    return _send('poll');
  }

  @override
  Future<PairReply> guess(String token, String code) {
    role = token;
    guessCode = code;
    return _send('guess');
  }

  @override
  Future<PairReply> reveal(String token, String code, {required bool consent}) {
    role = token;
    resultCode = code;
    allowed = consent;
    return _send('reveal');
  }

  @override
  Future<PairReply> close(String token) async {
    expect(onDisposed.isCompleted, isFalse);
    closed.add(token);
    return const PairReply(state: 'closed', seconds: 0);
  }

  @override
  void dispose() => onDisposed.complete();
}

const _delivered = PairReply(state: 'delivered', seconds: 112);

class _ConfirmWire extends _Wire implements ReceiptWire {
  int tries = 0;
  bool failFirst = false;
  Completer<PairReply>? ackPending;

  @override
  Future<PairReply> acknowledge(String token) async {
    expect(token, _guestKey);
    tries++;
    if (failFirst && tries == 1) throw const PairFailure('offline');
    if (ackPending != null) return ackPending!.future;
    return _delivered;
  }
}

Future<LiveSession> _sent(_ConfirmWire wire) async {
  final guest = LiveSession.guest(wire);
  addTearDown(guest.dispose);
  final invite = CardCode.parse('100234563')!;
  wire.reply = _join(invite.digits);
  await guest.start(consent: true, pin: _pin);
  wire.reply = const PairReply(state: 'guessed', seconds: 225);
  await guest.submitGuess('change');
  expect(wire.tries, 0);
  wire.reply = PairReply(
    state: 'revealed',
    code: invite.guess('change').reveal('ask').digits,
    seconds: 121,
  );
  return guest;
}

void _expectCleared(LiveSession session) {
  expect(session.delivered, isFalse);
  expect(session.step, LiveStep.closed);
  expect([
    session.pin,
    session.question,
    session.guess,
    session.answer,
  ], everyElement(isNull));
}

Future<CardCode> _review(LiveSession owner, _Wire wire) async {
  await owner.start(consent: true);
  final invite = CardCode.parse(wire.invite!)!;
  wire.reply = PairReply(
    state: 'guessed',
    seconds: 191,
    code: invite.guess('change').digits,
  );
  await owner.poll();
  expect(owner.step, LiveStep.review);
  return invite;
}

void main() {
  test(
    'both roles opt in and only a separate permission releases the answer',
    () async {
      final a = _Wire()..reply = _waiting;
      final b = _Wire();
      final owner = LiveSession.host(a, scenarios.first, 'ask');
      final guest = LiveSession.guest(b);
      addTearDown(owner.dispose);
      addTearDown(guest.dispose);

      await owner.start(consent: false);
      await guest.start(consent: false, pin: _pin);
      await owner.share(consent: true);
      await guest.submitGuess('ask');
      expect(a.calls, isEmpty);
      expect(b.calls, isEmpty);

      await owner.start(consent: true);
      expect(owner.step, LiveStep.waiting);
      expect(owner.pin, _pin);
      final invite = CardCode.parse(a.invite!)!;
      expect(invite.kind, CardKind.invite);
      expect(invite.optionId, isNull);
      expect(owner.answer, isNull);
      b.reply = _join(invite.digits);
      await guest.start(consent: true, pin: _pin);
      expect(b.entered, _pin);
      expect(guest.step, LiveStep.choose);
      expect(guest.question, scenarios.first);
      expect(guest.answer, isNull);

      a.reply = const PairReply(state: 'joined', seconds: 270);
      await owner.poll();
      expect(a.role, _hostKey);
      expect(owner.step, LiveStep.paired);
      expect(owner.answer, isNull);

      await guest.submitGuess('other');
      await guest.submitGuess('unknown');
      expect(b.calls, ['join']);
      b.reply = const PairReply(state: 'guessed', seconds: 260);
      await guest.submitGuess('change');
      await guest.submitGuess('ask');
      expect(b.calls, ['join', 'guess']);
      expect(b.role, _guestKey);
      expect(guest.step, LiveStep.sent);
      expect(guest.answer, isNull);
      final guess = invite.guess('change');
      expect(b.guessCode, guess.digits);

      a.reply = PairReply(state: 'guessed', seconds: 250, code: b.guessCode);
      await owner.poll();
      expect(owner.step, LiveStep.review);
      expect(owner.guess, 'change');
      expect(owner.answer, 'ask');
      await owner.share(consent: false);
      expect(a.calls, ['create', 'poll', 'poll']);
      expect(a.resultCode, isNull);
      expect(guest.answer, isNull);

      a.reply = const PairReply(state: 'revealed', seconds: 240);
      await owner.share(consent: true);
      expect(owner.step, LiveStep.result);
      expect(a.allowed, isTrue);
      expect(a.role, _hostKey);
      expect(a.resultCode, guess.reveal('ask').digits);
      expect(guest.answer, isNull);
      b.reply = PairReply(state: 'revealed', seconds: 230, code: a.resultCode);
      await guest.poll();
      expect(guest.step, LiveStep.result);
      expect(guest.guess, 'change');
      expect(guest.answer, 'ask');
      await owner.end();
      await guest.end();
      _expectCleared(owner);
      _expectCleared(guest);
    },
  );

  test('malformed PINs never consume a server attempt', () async {
    final wire = _Wire()..reply = _join('100234563');
    final guest = LiveSession.guest(wire);
    addTearDown(guest.dispose);
    for (final pin in ['', '12345', '1234567', '12x345', '123.45']) {
      await guest.start(consent: true, pin: pin);
      expect(guest.step, LiveStep.setup);
      expect(wire.calls, isEmpty);
    }
    await guest.start(consent: true, pin: '١٨٢ ٠٤٣');
    expect(wire.entered, _pin);
    expect(wire.calls, ['join']);
    await guest.end();
  });

  test(
    'host cannot accept another question or disclose after cancellation',
    () async {
      final wire = _Wire()..reply = _waiting;
      final owner = LiveSession.host(wire, scenarios.first, 'ask');
      addTearDown(owner.dispose);
      await owner.start(consent: true);
      final other = CardCode.invite(scenarios[1]).guess('call');
      wire.reply = PairReply(
        state: 'guessed',
        seconds: 270,
        code: other.digits,
      );
      await owner.poll();
      _expectCleared(owner);
      await owner.share(consent: true);
      expect(wire.resultCode, isNull);
    },
  );

  test('result codes cannot stand in for a guest invitation', () async {
    final invitation = CardCode.parse('100234563')!;
    final wire = _Wire()
      ..reply = _join(invitation.guess('change').reveal('ask').digits);
    final guest = LiveSession.guest(wire);
    addTearDown(guest.dispose);
    await guest.start(consent: true, pin: _pin);
    _expectCleared(guest);
    expect(wire.closed, [_guestKey]);
  });

  test('guest cannot see a reveal made for a different guess', () async {
    final invite = CardCode.parse('100234563')!;
    final wire = _ConfirmWire()..reply = _join(invite.digits);
    final guest = LiveSession.guest(wire);
    addTearDown(guest.dispose);
    await guest.start(consent: true, pin: _pin);
    wire.reply = const PairReply(state: 'guessed', seconds: 260);
    await guest.submitGuess('change');
    wire.reply = PairReply(
      state: 'revealed',
      seconds: 240,
      code: invite.guess('ask').reveal('ask').digits,
    );
    await guest.poll();
    _expectCleared(guest);
    expect(wire.tries, 0);
  });

  test(
    'a lost receipt retries only the acknowledgement after local validation',
    () async {
      final wire = _ConfirmWire()..failFirst = true;
      final guest = await _sent(wire);
      await guest.poll();
      expect(wire.tries, 1);
      expect(guest.step, LiveStep.result);
      expect(guest.answer, 'ask');
      expect(guest.error, isNotNull);
      expect(guest.delivered, isFalse);
      await guest.poll();
      await guest.poll();
      expect(wire.tries, 2);
      expect(guest.error, isNull);
      expect(guest.delivered, isTrue);
      expect(wire.calls, ['join', 'guess', 'poll']);
      await guest.end();
      _expectCleared(guest);
    },
  );

  test(
    'a pending receipt never blocks exit or restores a cleared result',
    () async {
      final pending = Completer<PairReply>();
      final wire = _ConfirmWire()..ackPending = pending;
      final guest = await _sent(wire);
      final polling = guest.poll();
      await Future<void>.delayed(Duration.zero);
      expect(guest.step, LiveStep.result);
      expect(guest.delivered, isFalse);
      await guest.poll();
      expect(wire.tries, 1);
      await guest.end();
      expect(wire.closed, [_guestKey]);
      pending.complete(_delivered);
      await polling;
      _expectCleared(guest);
      await guest.poll();
      expect(wire.tries, 1);
    },
  );

  test(
    'host keeps polling through timeouts until receipt without resending',
    () async {
      final wire = _ConfirmWire()..reply = _waiting;
      final owner = LiveSession.host(wire, scenarios.first, 'ask');
      addTearDown(owner.dispose);
      await _review(owner, wire);
      wire.reply = const PairReply(state: 'revealed', seconds: 135);
      await owner.share(consent: true);
      expect(owner.delivered, isFalse);
      wire.failOnce = const PairFailure('offline');
      await owner.poll();
      expect(owner.step, LiveStep.result);
      expect(owner.error, isNotNull);
      await owner.poll();
      expect(owner.error, isNull);
      expect(owner.delivered, isFalse);
      wire.reply = _delivered;
      await owner.poll();
      await owner.poll();
      expect(owner.delivered, isTrue);
      expect(owner.step, LiveStep.result);
      expect(owner.answer, 'ask');
      expect(wire.calls, ['create', 'poll', 'reveal', 'poll', 'poll', 'poll']);
      expect(wire.tries, 0);
      await owner.end();
      _expectCleared(owner);
    },
  );

  for (final consent in [false, true]) {
    test(
      'host accepts a receipt after a lost reply only with consent ($consent)',
      () async {
        final wire = _Wire()..reply = _waiting;
        final owner = LiveSession.host(wire, scenarios.first, 'ask');
        addTearDown(owner.dispose);
        await _review(owner, wire);
        if (consent) wire.failOnce = const PairFailure('offline');
        await owner.share(consent: consent);
        expect(owner.step, LiveStep.review);
        wire.reply = _delivered;
        await owner.poll();
        if (consent) {
          expect(owner.delivered, isTrue);
          expect(owner.step, LiveStep.result);
          await owner.end();
        } else {
          _expectCleared(owner);
          expect(wire.resultCode, isNull);
        }
      },
    );
  }

  for (final hosting in [true, false]) {
    test(
      'closing during ${hosting ? 'creation' : 'join'} drops the late response and revokes the room',
      () async {
        final lateReply = Completer<PairReply>();
        final wire = _Wire()..reply = lateReply.future;
        final session = hosting
            ? LiveSession.host(wire, scenarios.first, 'ask')
            : LiveSession.guest(wire);
        addTearDown(session.dispose);
        final starting = session.start(consent: true, pin: hosting ? '' : _pin);
        expect(session.busy, isTrue);
        final again = session.start(consent: true, pin: hosting ? '' : _pin);
        final closing = session.end();
        _expectCleared(session);
        lateReply.complete(hosting ? _waiting : _join('100234563'));
        await Future.wait([starting, again, closing]);
        _expectCleared(session);
        expect(wire.calls, [hosting ? 'create' : 'join']);
        expect(wire.closed, [hosting ? _hostKey : _guestKey]);
      },
    );
  }

  test(
    'late guess cannot restore the owner’s answer after local exit',
    () async {
      final wire = _Wire()..reply = _waiting;
      final owner = LiveSession.host(wire, scenarios.first, 'ask');
      addTearDown(owner.dispose);
      await owner.start(consent: true);
      final incoming = Completer<PairReply>();
      wire.reply = incoming.future;
      final polling = owner.poll();
      final closing = owner.end();
      final code = CardCode.parse(wire.invite!)!.guess('ask');
      incoming.complete(
        PairReply(state: 'guessed', seconds: 265, code: code.digits),
      );
      await Future.wait([polling, closing]);
      _expectCleared(owner);
      expect(wire.closed, [_hostKey]);
      expect(wire.resultCode, isNull);
    },
  );

  test(
    'wrong PIN can be corrected but locked rooms do not accept further attempts',
    () async {
      final wire = _Wire()..failOnce = const PairFailure('wrong');
      final guest = LiveSession.guest(wire);
      addTearDown(guest.dispose);
      await guest.start(consent: true, pin: _pin);
      expect(guest.step, LiveStep.setup);
      expect(guest.question, isNull);
      expect(guest.error, isNotNull);
      wire.failOnce = const PairFailure('locked');
      await guest.start(consent: true, pin: _pin);
      _expectCleared(guest);
      await guest.start(consent: true, pin: _pin);
      expect(wire.calls, ['join', 'join']);
    },
  );

  test('a lost guess reply only permits retrying the same card', () async {
    final wire = _Wire()..reply = _join('100234563');
    final guest = LiveSession.guest(wire);
    addTearDown(guest.dispose);
    await guest.start(consent: true, pin: _pin);
    wire.failOnce = const PairFailure('offline');
    await guest.submitGuess('pair');
    final original = wire.guessCode;
    expect(original, isNotNull);
    expect(guest.error, isNotNull);
    expect(guest.answer, isNull);
    wire.reply = const PairReply(
      state: 'joined',
      seconds: 200,
      code: '100234563',
    );
    await guest.poll();
    expect(guest.step, LiveStep.choose);
    wire.reply = const PairReply(state: 'guessed', seconds: 190);
    await guest.submitGuess('ask');
    expect(wire.calls, ['join', 'guess', 'poll']);
    await guest.submitGuess('pair');
    expect(wire.calls, ['join', 'guess', 'poll', 'guess']);
    expect(wire.guessCode, original);
    expect(guest.step, LiveStep.sent);
    expect(guest.error, isNull);
    await guest.end();
  });

  test(
    'lost disclosure confirmation never triggers an automatic second reveal',
    () async {
      final wire = _Wire()..reply = _waiting;
      final owner = LiveSession.host(wire, scenarios.first, 'ask');
      addTearDown(owner.dispose);
      await _review(owner, wire);
      expect(owner.pin, isNull);
      wire.failOnce = const PairFailure('offline');
      await owner.share(consent: true);
      expect(owner.error, isNotNull);
      await owner.poll();
      expect(owner.step, LiveStep.review);
      await owner.share(consent: false);
      wire.reply = const PairReply(state: 'revealed', seconds: 175);
      await owner.poll();
      expect(owner.step, LiveStep.result);
      expect(wire.calls, ['create', 'poll', 'reveal', 'poll', 'poll']);
      await owner.end();
    },
  );

  test(
    'remote cancellation clears host review before stale disclosure',
    () async {
      final wire = _Wire()..reply = _waiting;
      final owner = LiveSession.host(wire, scenarios.first, 'ask');
      addTearDown(owner.dispose);
      await _review(owner, wire);
      wire.failOnce = const PairFailure('gone');
      await owner.poll();
      _expectCleared(owner);
      await owner.share(consent: true);
      expect(wire.resultCode, isNull);
      expect(wire.closed, [_hostKey]);
    },
  );

  test('a repeated joined poll cannot swap the invitation', () async {
    final wire = _Wire()..reply = _join('100234563');
    final guest = LiveSession.guest(wire);
    addTearDown(guest.dispose);
    await guest.start(consent: true, pin: _pin);
    wire.reply = const PairReply(
      state: 'joined',
      seconds: 240,
      code: '100123452',
    );
    await guest.poll();
    _expectCleared(guest);
    expect(wire.guessCode, isNull);
  });

  test('a new guess for the same invitation invalidates the review', () async {
    final wire = _Wire()..reply = _waiting;
    final owner = LiveSession.host(wire, scenarios.first, 'ask');
    addTearDown(owner.dispose);
    final invite = await _review(owner, wire);
    wire.reply = PairReply(
      state: 'guessed',
      seconds: 180,
      code: invite.guess('pair').digits,
    );
    await owner.poll();
    _expectCleared(owner);
    await owner.share(consent: true);
    expect(wire.resultCode, isNull);
  });

  test(
    'an explicit guess during a poll is sent when the card is confirmed',
    () async {
      final wire = _Wire()..reply = _join('100234563');
      final guest = LiveSession.guest(wire);
      addTearDown(guest.dispose);
      await guest.start(consent: true, pin: _pin);
      final pending = Completer<PairReply>();
      wire.reply = pending.future;
      final polling = guest.poll();
      final submitting = guest.submitGuess('change');
      expect(wire.calls, ['join', 'poll']);
      wire.reply = const PairReply(state: 'guessed', seconds: 220);
      pending.complete(
        const PairReply(state: 'joined', seconds: 230, code: '100234563'),
      );
      await Future.wait([polling, submitting]);
      expect(wire.calls, ['join', 'poll', 'guess']);
      expect(wire.guessCode, '101234564');
      expect(guest.step, LiveStep.sent);
      await guest.end();
    },
  );

  for (final cancelled in [true, false]) {
    test(
      'share during a poll waits and rechecks the room (cancelled: $cancelled)',
      () async {
        final wire = _Wire()..reply = _waiting;
        final owner = LiveSession.host(wire, scenarios.first, 'ask');
        addTearDown(owner.dispose);
        final invite = await _review(owner, wire);
        final pending = Completer<PairReply>();
        wire.reply = pending.future;
        final polling = owner.poll();
        final sharing = owner.share(consent: true);
        expect(wire.resultCode, isNull);
        wire.reply = const PairReply(state: 'revealed', seconds: 170);
        final guess = invite.guess('change');
        pending.complete(
          cancelled
              ? const PairReply(state: 'closed', seconds: 0)
              : PairReply(state: 'guessed', seconds: 180, code: guess.digits),
        );
        await Future.wait([polling, sharing]);
        if (cancelled) {
          _expectCleared(owner);
          expect(wire.resultCode, isNull);
        } else {
          expect(owner.step, LiveStep.result);
          expect(wire.resultCode, guess.reveal('ask').digits);
          expect(wire.allowed, isTrue);
          await owner.end();
        }
      },
    );
  }

  test(
    'leaving during creation keeps transport alive until revocation',
    () async {
      final pending = Completer<PairReply>();
      final wire = _Wire()..reply = pending.future;
      final owner = LiveSession.host(wire, scenarios.first, 'ask');
      final creating = owner.start(consent: true);
      owner.dispose();
      _expectCleared(owner);
      expect(wire.onDisposed.isCompleted, isFalse);
      pending.complete(_waiting);
      await creating;
      expect(wire.closed, [_hostKey]);
      await wire.onDisposed.future;
    },
  );

  test(
    'a stale tap before review cannot disclose a newly arrived guess',
    () async {
      final wire = _Wire()..reply = _waiting;
      final owner = LiveSession.host(wire, scenarios.first, 'ask');
      addTearDown(owner.dispose);
      await owner.start(consent: true);
      final guess = CardCode.parse(wire.invite!)!.guess('change');
      final pending = Completer<PairReply>();
      wire.reply = pending.future;
      final polling = owner.poll();
      final sharing = owner.share(consent: true);
      wire.reply = const PairReply(state: 'revealed', seconds: 170);
      pending.complete(
        PairReply(state: 'guessed', seconds: 180, code: guess.digits),
      );
      await Future.wait([polling, sharing]);
      expect(owner.step, LiveStep.review);
      expect(wire.resultCode, isNull);
      await owner.end();
    },
  );
}
