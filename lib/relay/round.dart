import '../scenarios/scenario.dart';
import 'codes.dart';

enum Turn {
  receive,
  choose,
  waitForAnswer,
  waitForGuess,
  permission,
  answer,
  result,
  closed,
}

/// Each person has a separate, short-lived round. No preferences, shared
/// repository or clipboard state. Only public catalog choices cross devices.
final class RelayRound {
  RelayRound.guest() : _turn = Turn.receive;
  RelayRound.host(Scenario scenario, String option)
    : _turn = Turn.waitForGuess {
    if (!scenario.options.containsKey(option) || option == 'other') {
      throw ArgumentError('A specific confirmed choice is required');
    }
    _answer = option;
    _invite = CardCode.invite(scenario);
  }

  Turn _turn;
  Turn get turn => _turn;
  CardCode? _invite, _guess, _reveal;
  String? _answer;
  Scenario? get question => _invite?.scenario;
  String? get guess => _guess?.optionId;
  String? get answer => switch (_turn) {
    Turn.permission || Turn.answer => _answer,
    Turn.result => _reveal?.optionId,
    _ => null,
  };
  CardCode? get display => switch (_turn) {
    Turn.waitForGuess => _invite,
    Turn.waitForAnswer => _guess,
    Turn.answer => _reveal,
    _ => null,
  };

  /// Invalid input leaves the current turn and displayed code untouched.
  bool receive(String input, {bool consent = false}) {
    final incoming = CardCode.parse(input);
    if (incoming == null) return false;
    switch (_turn) {
      case Turn.receive:
        if (!consent || incoming.kind != CardKind.invite) return false;
        _invite = incoming;
        _turn = Turn.choose;
      case Turn.waitForGuess:
        if (!_invite!.accepts(incoming)) return false;
        _guess = incoming;
        _turn = Turn.permission;
      case Turn.waitForAnswer:
        if (!_guess!.accepts(incoming)) return false;
        _reveal = incoming;
        _turn = Turn.result;
      default:
        return false;
    }
    return true;
  }

  bool commitGuess(String id) {
    if (_turn != Turn.choose ||
        id == 'other' ||
        !question!.options.containsKey(id)) {
      return false;
    }
    _guess = _invite!.guess(id);
    _turn = Turn.waitForAnswer;
    return true;
  }

  bool disclose({required bool consent}) {
    if (_turn != Turn.permission || !consent) return false;
    _reveal = _guess!.reveal(_answer!);
    _turn = Turn.answer;
    return true;
  }

  void clear() {
    _turn = Turn.closed;
    _invite = _guess = _reveal = null;
    _answer = null;
  }
}
