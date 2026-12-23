import 'dart:async';

import 'package:flutter/foundation.dart';

import '../l10n/catalog.dart';
import '../relay/round.dart';
import '../scenarios/scenario.dart';
import 'wire.dart';

enum LiveStep { setup, waiting, paired, choose, review, sent, result, closed }

/// Only the short-lived server knows both tokens. Each client validates the
/// same card chain as a manual round before it can move to the next step.
class LiveSession extends ChangeNotifier {
  LiveSession.host(this._wire, Scenario scenario, String option)
    : _round = RelayRound.host(scenario, option),
      isHost = true;
  LiveSession.guest(this._wire) : _round = RelayRound.guest(), isHost = false;

  final PairWire _wire;
  final RelayRound _round;
  final bool isHost;
  LiveStep _step = LiveStep.setup;
  LiveStep get step => _step;
  bool _busy = false, _polling = false, _disposed = false;
  bool get busy => _busy && !_polling;
  bool _delivered = false;

  /// The guest validated the result, and the local server accepted the receipt.
  bool get delivered => active && _delivered;
  String? _token, _pin, _error;
  String? get pin => _pin;
  String? get error => _error;
  String? get answer => _round.answer;
  String? get guess => _round.guess;
  Scenario? get question => _round.question;
  int _seconds = 300;
  String? _received;
  Completer<void>? _pending;
  Future<void>? _closing;
  int get seconds => _seconds;
  bool get active => _step != LiveStep.closed && !_disposed;

  void _update() {
    if (!_disposed) notifyListeners();
  }

  static String? _parsePin(String text) {
    final s = text.trim().replaceAll(' ', '');
    if (!RegExp(r'^[0-9٠-٩۰-۹]{6}$').hasMatch(s)) return null;
    return String.fromCharCodes(s.codeUnits.map((d) => 48 + (d & 15)));
  }

  Future<void> start({required bool consent, String pin = ''}) async {
    if (_step != LiveStep.setup || !consent || _busy || !active) return;
    final normalized = _parsePin(pin);
    if (!isHost && normalized == null) {
      _error = tr('اكتب الست أرقام اللي على شاشة صاحبك.');
      _update();
      return;
    }
    await _run(
      () => isHost
          ? _wire.create(_round.display!.digits)
          : _wire.join(normalized!),
    );
  }

  Future<void> poll() async {
    if (!active || _token == null || _busy || delivered) return;
    if (!isHost && _step == LiveStep.result) {
      // A lost receipt is the only thing to retry. Never request a second
      // answer or resend a guess after decoding the result.
      if (_wire case final ReceiptWire receipts) {
        await _run(() => receipts.acknowledge(_token!), polling: true);
      }
      return;
    }
    await _run(() => _wire.poll(_token!), polling: true);
  }

  Future<void> submitGuess(String option) async {
    if (!active || _step != LiveStep.choose || busy) return;
    if (_polling) {
      await _pending!.future;
      if (!active || _busy || _step != LiveStep.choose) return;
    }
    if (_round.turn == Turn.choose && !_round.commitGuess(option)) return;
    // After a lost response, retry the identical code, never a different pick.
    if (_round.guess != option) return;
    await _run(() => _wire.guess(_token!, _round.display!.digits));
  }

  Future<void> share({required bool consent}) async {
    if (!consent || !active || _step != LiveStep.review) return;
    if (_polling) await _pending!.future;
    if (!active || _busy || _step != LiveStep.review) return;
    if (_round.turn == Turn.permission && !_round.disclose(consent: consent)) {
      return;
    }
    await _run(
      () => _wire.reveal(_token!, _round.display!.digits, consent: consent),
    );
  }

  Future<void> _run(
    Future<PairReply> Function() call, {
    bool polling = false,
  }) async {
    _pending = Completer<void>();
    _polling = polling;
    _busy = true;
    if (!polling) {
      _error = null;
      _update();
    }
    try {
      if (!active) return;
      final reply = await call();
      if (!active) {
        // A create/join may finish after the page was closed.
        if (reply.token != null) await _closeToken(reply.token!);
        return;
      }
      final firstResult =
          !isHost && _step != LiveStep.result && reply.state == 'revealed';
      _apply(reply);
      if (_wire case final ReceiptWire receipts
          when firstResult && _step == LiveStep.result) {
        // Only a validated, matching card reaches result. Publish it locally
        // before the round trip, and cancel if the page has already gone away.
        _update();
        if (!active) return;
        final receipt = await receipts.acknowledge(_token!);
        if (active) _apply(receipt);
      }
    } on PairFailure catch (failure) {
      if (!active) return;
      switch (failure.reason) {
        case 'offline':
          _error = switch (_step) {
            LiveStep.result => tr(
              'الاتصال انقطع. هنحاول نأكّد الاستلام تلقائيًا لحد ما الوقت يخلص.',
            ),
            LiveStep.review when _round.turn == Turn.answer => tr(
              'تأكيد الإرسال ما وصلش. النتيجة ممكن تكون وصلت. راجع الاتصال وحاول تاني.',
            ),
            _ => tr(
              'الاتصال انقطع. اتأكد إنكم على نفس الشبكة وإن البرنامج شغّال.',
            ),
          };
        case 'wrong' when _step == LiveStep.setup:
          _error = tr(
            'الرمز غير صحيح أو انتهى. راجعه مع صاحبك قبل ما تحاول تاني.',
          );
        case 'busy' when _step == LiveStep.setup:
          _error = tr('فيه جولة شغالة. استنوا لحد ما تخلص.');
        case 'locked':
          await end(tr('انتهت الجولة بعد محاولات دخول غير صحيحة.'));
        default:
          await end(
            _step == LiveStep.result && isHost
                ? tr('انتهت الجولة من غير ما يوصل تأكيد الاستلام.')
                : tr('الجولة انتهت أو مش متاحة دلوقتي.'),
          );
      }
    } finally {
      _busy = _polling = false;
      _pending!.complete();
      _pending = null;
      if (active) _update();
    }
  }

  void _apply(PairReply reply) {
    if (reply.state == 'closed' || reply.seconds <= 0) {
      unawaited(end(tr('انتهت الجولة على الجهاز التاني أو خلص وقتها.')));
      return;
    }
    if (reply.seconds < _seconds) _seconds = reply.seconds;
    if (_step == LiveStep.setup) {
      _token = reply.token;
      if (_token == null || _token!.isEmpty) return _invalid();
    }
    if (reply.state == 'delivered') {
      final awaitingHostReceipt =
          isHost &&
          _round.turn == Turn.answer &&
          (_step == LiveStep.review || _step == LiveStep.result);
      final awaitingGuestReceipt =
          !isHost && _step == LiveStep.result && _round.turn == Turn.result;
      if ((!awaitingHostReceipt && !awaitingGuestReceipt) ||
          reply.code != null ||
          reply.pin != null ||
          reply.token != null) {
        return _invalid();
      }
      _step = LiveStep.result;
      _delivered = true;
      _error = null;
      return;
    }
    final receivesCard = isHost
        ? reply.state == 'guessed'
        : reply.state == 'joined' || reply.state == 'revealed';
    if ((reply.code != null) != receivesCard) return _invalid();
    if (reply.state == 'joined' && !isHost ||
        reply.state == 'guessed' && isHost) {
      if (reply.code == null ||
          (_received != null && _received != reply.code)) {
        return _invalid();
      }
      _received = reply.code;
    }
    if (!_polling ||
        (_round.turn != Turn.answer && _round.turn != Turn.waitForAnswer) ||
        reply.state == 'revealed' ||
        reply.state == 'guessed' && !isHost) {
      _error = null;
    }
    if (isHost) {
      switch (reply.state) {
        case 'waiting'
            when _step == LiveStep.setup || _step == LiveStep.waiting:
          if (reply.pin == null ||
              _parsePin(reply.pin!) == null ||
              (_pin != null && reply.pin != _pin)) {
            return _invalid();
          }
          _pin = reply.pin;
          _step = LiveStep.waiting;
        case 'joined'
            when _step == LiveStep.waiting || _step == LiveStep.paired:
          _pin = null;
          _step = LiveStep.paired;
        case 'guessed'
            when _step == LiveStep.waiting ||
                _step == LiveStep.paired ||
                _step == LiveStep.review:
          _pin = null;
          if (_step != LiveStep.review && !_round.receive(reply.code ?? '')) {
            return _invalid();
          }

          _step = LiveStep.review;
        case 'revealed'
            when (_step == LiveStep.review || _step == LiveStep.result) &&
                _round.turn == Turn.answer:
          _step = LiveStep.result;
        default:
          _invalid();
      }
    } else {
      switch (reply.state) {
        case 'joined' when _step == LiveStep.setup:
          if (!_round.receive(reply.code ?? '', consent: true)) {
            return _invalid();
          }
          _step = LiveStep.choose;
        case 'joined' when _step == LiveStep.choose:
          return;
        case 'guessed' when _round.turn == Turn.waitForAnswer:
          _step = LiveStep.sent;
        case 'revealed' when _round.turn == Turn.waitForAnswer:
          if (!_round.receive(reply.code ?? '')) return _invalid();
          _step = LiveStep.result;
        default:
          _invalid();
      }
    }
  }

  void _invalid() =>
      unawaited(end(tr('الرد مش مطابق للجولة. ابدأوا من جديد.')));
  Future<void> _closeToken(String token) async {
    try {
      await _wire.close(token);
    } on PairFailure {
      // Local state is already cleared. The host enforces an independent TTL.
    }
  }

  Future<void> end([String? reason]) async {
    if (!active) return;
    final token = _token;
    _step = LiveStep.closed;
    _round.clear();
    _pin = _token = _received = null;
    _error = reason;
    _update();
    if (token != null) await (_closing = _closeToken(token));
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final token = _token;
    _step = LiveStep.closed;
    _round.clear();
    _pin = _token = _received = _error = null;
    if (token != null) _closing = _closeToken(token);
    final pending = _pending;
    unawaited(
      Future.wait<void>([
        if (pending != null) pending.future,
        if (_closing != null) _closing!,
      ]).whenComplete(_wire.dispose),
    );
    super.dispose();
  }
}
