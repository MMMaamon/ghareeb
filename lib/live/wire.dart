import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

abstract interface class PairWire {
  Future<PairReply> create(String code);
  Future<PairReply> join(String pin);
  Future<PairReply> poll(String token);
  Future<PairReply> guess(String token, String code);
  Future<PairReply> reveal(String token, String code, {required bool consent});
  Future<PairReply> close(String token);
  void dispose();
}

/// A receipt confirms the client decoded the result, not that a person read it.
abstract interface class ReceiptWire {
  Future<PairReply> acknowledge(String token);
}

final class PairReply {
  const PairReply({
    required this.state,
    required this.seconds,
    this.token,
    this.code,
    this.pin,
  });

  final String state;
  final int seconds;
  final String? token, code, pin;
}

final class PairFailure implements Exception {
  const PairFailure(this.reason);
  final String reason;
}

const _invalid = PairFailure('invalid');
const _offline = PairFailure('offline');
final _token = RegExp(r'^[a-f0-9]{64}$');
final _code = RegExp(r'^[0-9]{9}$');
final _pin = RegExp(r'^[0-9]{6}$');

/// The separate, opt-in LAN launcher must serve both the page and its API.
/// The private Site, regular loopback server and standalone files never qualify.
final class HttpPairWire implements PairWire, ReceiptWire {
  factory HttpPairWire(Uri url, {http.Client? client}) {
    if (!supports(url)) throw _invalid;
    return HttpPairWire._(
      url.resolve('/pair/session'),
      client ?? http.Client(),
    );
  }

  HttpPairWire._(this._endpoint, this._client);

  final Uri _endpoint;
  final http.Client _client;
  bool _disposed = false;

  static bool supports(Uri url) {
    if (url.scheme != 'http' ||
        url.port != 56332 ||
        url.authority != '${url.host}:56332' ||
        url.path != '/' ||
        url.hasFragment) {
      return false;
    }
    final octets = url.host.split('.');
    if (octets.length != 4) return false;
    for (final octet in octets) {
      final n = int.tryParse(octet);
      if (n == null || n < 0 || n > 255 || n.toString() != octet) {
        return false;
      }
    }
    final second = int.parse(octets[1]);
    final private = switch (octets[0]) {
      '10' => true,
      '172' => second >= 16 && second <= 31,
      '192' => second == 168,
      _ => false,
    };
    const endpoints = {
      '10.0.0.0',
      '10.255.255.255',
      '172.16.0.0',
      '172.31.255.255',
      '192.168.0.0',
      '192.168.255.255',
    };
    if (!private || endpoints.contains(url.host)) return false;
    final flags = url.query.split('&')..sort();
    return switch (flags) {
      ['guest=1', 'pair=1'] || ['guest=1', 'lite=1', 'pair=1'] => true,
      _ => false,
    };
  }

  static String _requestId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  @override
  Future<PairReply> create(String code) => _post('create', code: code);
  @override
  Future<PairReply> join(String pin) => _post('join', pin: pin);
  @override
  Future<PairReply> poll(String token) => _post('poll', token: token);
  @override
  Future<PairReply> guess(String token, String code) =>
      _post('guess', token: token, code: code);
  @override
  Future<PairReply> reveal(
    String token,
    String code, {
    required bool consent,
  }) async {
    if (!consent) throw _invalid;
    return _post('reveal', token: token, code: code);
  }

  @override
  Future<PairReply> acknowledge(String token) => _post('ack', token: token);

  @override
  Future<PairReply> close(String token) => _post('close', token: token);

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _client.close();
  }

  Future<PairReply> _post(
    String op, {
    String? token,
    String? pin,
    String? code,
  }) async {
    if ((token != null && !_token.hasMatch(token)) ||
        (pin != null && !_pin.hasMatch(pin)) ||
        (code != null && !_code.hasMatch(code))) {
      throw _invalid;
    }
    // One request id survives a lost response, but never a second user action.
    final opening = op == 'create' || op == 'join';
    final body = jsonEncode({
      'op': op,
      if (opening) 'request': _requestId(),
      if (token != null) 'token': token,
      if (pin != null) 'pin': pin,
      if (code != null) 'code': code,
      if (op == 'reveal') 'consent': true,
    });
    for (var attempt = 0; ; attempt++) {
      if (_disposed) throw _offline;
      final abort = Completer<void>();
      final request =
          http.AbortableRequest('POST', _endpoint, abortTrigger: abort.future)
            ..followRedirects = false
            ..headers['content-type'] = 'application/json'
            ..body = body;
      try {
        final reply = await _send(op, request).timeout(
          const Duration(seconds: 3),
          onTimeout: () {
            abort.complete();
            throw TimeoutException('pair');
          },
        );
        if (_disposed) throw _offline;
        return reply;
      } on PairFailure {
        rethrow;
      } on FormatException {
        throw _invalid;
      } on Exception {
        if (!opening || attempt > 0) throw _offline;
      }
    }
  }

  Future<PairReply> _send(String op, http.Request request) async {
    final response = await _client.send(request);
    const limit = 1024;
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > limit) throw _invalid;
      bytes.add(chunk);
    }
    final status = response.statusCode;
    if (status != 200 && (status < 400 || status >= 500)) throw _offline;
    final mime = response.headers['content-type']?.split(';').first.trim();
    if (mime?.toLowerCase() != 'application/json') throw _invalid;
    final Object? data = jsonDecode(utf8.decode(bytes.takeBytes()));
    if (data is! Map<String, Object?>) throw _invalid;
    if (status != 200) {
      final reason = data['error'];
      const errors = {'gone', 'busy', 'wrong', 'invalid', 'locked'};
      if (data.length == 1 && reason is String && errors.contains(reason)) {
        throw PairFailure(reason);
      }
      throw _invalid;
    }
    return _parse(op, data);
  }

  static PairReply _parse(String op, Map<String, Object?> data) {
    final state = data['state'];
    final seconds = data['seconds'];
    if (state is! String || seconds is! int) throw _invalid;
    if (state == 'closed' && seconds == 0 && data.length == 2) {
      return const PairReply(state: 'closed', seconds: 0);
    }
    if (seconds < 1 || seconds > 300) throw _invalid;
    final valid = switch (op) {
      'create' ||
      'poll' => const {'waiting', 'joined', 'guessed', 'revealed', 'delivered'},
      'join' => const {'joined', 'guessed', 'revealed'},
      'guess' => const {'guessed', 'revealed'},
      'reveal' => const {'revealed', 'delivered'},
      'ack' => const {'delivered'},
      _ => const <String>{},
    };
    if (!valid.contains(state)) throw _invalid;
    // A poll can be for either role. The round controller checks the card
    // against the role, current turn and question before using it.
    final hasCode = switch (op) {
      'poll' =>
        state != 'waiting' && state != 'delivered' && data.containsKey('code'),
      'join' || 'guess' => state == 'joined' || state == 'revealed',
      _ => state == 'guessed',
    };
    var fields = 2;
    String? field(String key, RegExp pattern, bool required) {
      if (!required) return null;
      final value = data[key];
      if (value is! String || !pattern.hasMatch(value)) throw _invalid;
      fields++;
      return value;
    }

    final reply = PairReply(
      state: state,
      seconds: seconds,
      token: field('token', _token, op == 'join' || op == 'create'),
      code: field('code', _code, hasCode),
      pin: field('pin', _pin, state == 'waiting'),
    );
    if (data.length != fields) throw _invalid;
    return reply;
  }
}
