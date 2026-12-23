import 'dart:math';

import 'package:flutter/foundation.dart' show mapEquals;

import '../scenarios/catalog.dart';
import '../scenarios/scenario.dart';

enum CardKind { invite, guess, reveal }

// Fixed wire ordering, independent of calendar rotation and map iteration.
// Never reorder these rows or reuse an old slot for a different prompt.
const _cards = [
  ('outing', ['change', 'ask', 'pair']),
  ('apology', ['message', 'call', 'meet']),
  ('time', ['shorten', 'later', 'walk']),
  ('credit', ['name', 'together', 'write']),
  ('privacy', ['keep', 'ask', 'retake']),
  ('disagreement', ['scene', 'swap', 'change']),
  ('weekend', ['cafe', 'split', 'home']),
  ('listening', ['listen', 'clarify', 'return']),
  ('rain', ['shelter', 'museum', 'postpone']),
  ('recipe', ['taste', 'portion', 'remake']),
  ('ride', ['quiet', 'playlist', 'story']),
  ('puzzle', ['hint', 'demo', 'wait']),
  ('surprise', ['visit', 'voice', 'album']),
  ('garden', ['flowers', 'herbs', 'shade']),
];

Scenario? _canonical(int slot) {
  if (slot < 0 || slot >= _cards.length) return null;
  final (id, options) = _cards[slot];
  final item = scenarios.where((s) => s.id == id).firstOrNull;
  if (item == null || !options.every(item.options.containsKey)) return null;
  return item;
}

/// A manual round between people who trust each other. The tag helps catch
/// mix-ups. Codes can be copied or reconstructed and never prove identity.
/// Timing, consent and cancellation belong to the active screens.
final class CardCode {
  // Three payload digits, five random round digits and a check digit.
  // Each question occupies 13 payloads: invitation, 3 possible guesses,
  // and 3 x 3 ordered pairs of (submitted guess, disclosed answer).
  static const _base = 100;
  static const _stride = 13;
  static const _firstReveal = 4;
  static final _random = Random.secure();

  final Scenario scenario;
  final int _slot, _round, _stage;

  const CardCode._(this.scenario, this._slot, this._round, this._stage);

  factory CardCode.invite(Scenario scenario) {
    final slot = _cards.indexWhere((c) => c.$1 == scenario.id);
    final item = _canonical(slot);
    if (item == null ||
        item.title != scenario.title ||
        item.question != scenario.question ||
        item.comparable != scenario.comparable ||
        !mapEquals(item.options, scenario.options)) {
      throw ArgumentError('Unknown scenario');
    }
    return CardCode._(item, slot, _random.nextInt(100000), 0);
  }

  CardKind get kind => switch (_stage) {
    0 => CardKind.invite,
    < _firstReveal => CardKind.guess,
    _ => CardKind.reveal,
  };

  String? get optionId => switch (kind) {
    CardKind.invite => null,
    CardKind.guess => _cards[_slot].$2[_stage - 1],
    CardKind.reveal => _cards[_slot].$2[(_stage - _firstReveal) % 3],
  };

  String get digits {
    final payload = _base + _slot * _stride + _stage;
    final body = '$payload${_round.toString().padLeft(5, '0')}';
    return '$body${_check(body)}';
  }

  String get formatted {
    final code = digits;
    return '${code.substring(0, 3)} ${code.substring(3, 6)} ${code.substring(6)}';
  }

  int _option(String id) {
    final index = _cards[_slot].$2.indexOf(id);
    if (index == -1) throw ArgumentError('Unknown option');
    return index;
  }

  CardCode guess(String optionId) {
    if (kind != CardKind.invite) throw StateError('Expected an invitation');
    return CardCode._(scenario, _slot, _round, 1 + _option(optionId));
  }

  CardCode reveal(String optionId) {
    if (kind != CardKind.guess) throw StateError('Expected a guess');
    final stage = _firstReveal + (_stage - 1) * 3 + _option(optionId);
    return CardCode._(scenario, _slot, _round, stage);
  }

  bool accepts(CardCode next) {
    if (_slot != next._slot || _round != next._round) return false;
    return switch (kind) {
      CardKind.invite => next.kind == CardKind.guess,
      CardKind.guess =>
        next.kind == CardKind.reveal &&
            (next._stage - _firstReveal) ~/ 3 == _stage - 1,
      CardKind.reveal => false,
    };
  }

  static CardCode? parse(String raw) {
    if (raw.length > 40) return null;
    final value = raw.trim();
    if (!_pattern.hasMatch(value)) return null;
    final code = String.fromCharCodes([
      for (final unit in value.codeUnits)
        if (unit >= 48) 48 + (unit & 15),
    ]);
    if (_check(code) != 0) return null;
    final payload = int.parse(code.substring(0, 3)) - _base;
    if (payload < 0) return null;
    final slot = payload ~/ _stride;
    final item = _canonical(slot);
    if (item == null) return null;
    final round = int.parse(code.substring(3, 8));
    return CardCode._(item, slot, round, payload % _stride);
  }

  // ASCII, Arabic-Indic and Eastern Arabic-Indic digits all share the
  // low nibble. No other character is allowed except group separators.
  static final _pattern = RegExp(r'^[0-9٠-٩۰-۹](?: *(?:- *)?[0-9٠-٩۰-۹]){8}$');
}

// Damm decimal check digit. Detects single-digit errors and adjacent swaps.
const _table = [
  '0317598642',
  '7092154863',
  '4206871359',
  '1750983426',
  '6123045978',
  '3674209581',
  '5869720134',
  '8945362017',
  '9438617205',
  '2581436790',
];

int _check(String body) {
  var state = 0;
  for (final unit in body.codeUnits) {
    state = _table[state].codeUnitAt(unit - 48) - 48;
  }
  return state;
}
