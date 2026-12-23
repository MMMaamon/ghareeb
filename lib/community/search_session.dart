import 'package:flutter/widgets.dart';

/// Transient input belongs to a single signed-in shell. Opening a topic from
/// global search parks one query, never a list of posts or prior searches.
class FeedSearchSession extends ChangeNotifier {
  final input = TextEditingController();
  final focus = FocusNode(debugLabel: 'Discussion search');
  final shortcuts = FocusNode(debugLabel: 'Discussion shortcuts');
  TextEditingValue? _parked;
  bool _active = false;
  bool _browse = false;

  bool get active => _active;
  bool get browsing => _active && _browse;
  String get query => input.text.trim();
  String get parkedQuery => _parked?.text.trim() ?? '';

  void open() {
    if (!_active || query.isEmpty && !_browse) {
      _active = true;
      _browse = query.isEmpty;
      notifyListeners();
    }
    focus.requestFocus();
  }

  void changed(String value) {
    _active = true;
    _browse = false;
    notifyListeners();
  }

  // Moving focus explicitly keeps Esc and keyboard search inside this route.
  void close({bool forgetOrigin = false}) {
    shortcuts.requestFocus();
    if (forgetOrigin) _parked = null;
    if (!_active && input.text.isEmpty) return;
    _active = false;
    _browse = false;
    input.clear();
    notifyListeners();
  }

  void park() {
    _parked = input.value.copyWith(composing: TextRange.empty);
    close();
  }

  void resume() {
    final previous = _parked;
    _parked = null;
    if (previous == null) return;
    input.value = previous;
    _active = true;
    _browse = previous.text.trim().isEmpty;
    notifyListeners();
  }

  void forgetOrigin() => _parked = null;

  @override
  void dispose() {
    shortcuts.dispose();
    focus.dispose();
    input.dispose();
    super.dispose();
  }
}
