import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The visible route decides which search to open. Ignore key repeats.
bool isSearchShortcut(KeyEvent event) {
  if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyK) {
    return false;
  }
  final keyboard = HardwareKeyboard.instance;
  const ctrl = SingleActivator(LogicalKeyboardKey.keyK, control: true);
  const cmd = SingleActivator(LogicalKeyboardKey.keyK, meta: true);
  return ctrl.accepts(event, keyboard) || cmd.accepts(event, keyboard);
}
