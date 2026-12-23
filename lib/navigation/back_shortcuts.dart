import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Modal focus can move to the Navigator itself when the keyboard closes.
/// Observe the actual top route instead of inferring it from primaryFocus.
class BackShortcuts extends NavigatorObserver {
  Route<dynamic>? _current;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _current = topRoute;
  }

  void _dismiss() {
    final route = _current;
    if (route == null || !route.isCurrent) return;
    // Non-dismissible dialogs own their confirmation and keyboard rules.
    if (route is PopupRoute && !route.barrierDismissible) return;
    navigator?.maybePop();
  }

  Widget wrap(BuildContext context, Widget? child) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): _dismiss},
    child: child!,
  );
}
