import 'package:flutter/material.dart';

/// Check the live route, not just mounted. An outgoing page remains mounted
/// during its animation and may receive another activation in the same frame.
bool canOpenPage(BuildContext context) =>
    context.mounted && ModalRoute.of<Object?>(context)?.isCurrent == true;

/// Open once from the visible page. Private handoffs and personal history
/// must never leave a snapshot or animate over an answer underneath.
Future<T?> pushPage<T extends Object?>(
  BuildContext context,
  WidgetBuilder builder, {
  bool private = false,
}) async {
  if (!canOpenPage(context)) return null;
  FocusManager.instance.primaryFocus?.unfocus();
  final route = private
      ? PageRouteBuilder<T>(
          allowSnapshotting: false,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (context, _, _) => builder(context),
        )
      : MaterialPageRoute<T>(builder: builder);
  return Navigator.of(context).push<T>(route);
}

/// Close only the page that owns this button. A second tap on an outgoing
/// dialog must not pop the page underneath.
void closePage<T extends Object?>(BuildContext context, [T? result]) {
  if (!context.mounted) return;
  final route = ModalRoute.of<Object?>(context);
  if (route == null || !route.isCurrent || route.isFirst) return;
  route.navigator!.pop<T>(result);
}

/// Complete an asynchronous operation on its own route, even when a newer
/// dialog covers it. Never dismiss a different route or pop the root.
void finishPage<T extends Object?>(BuildContext context, [T? result]) {
  if (!context.mounted) return;
  final route = ModalRoute.of<Object?>(context);
  if (route == null || !route.isActive || route.isFirst) return;
  final navigator = route.navigator!;
  if (route.isCurrent) {
    navigator.pop<T>(result);
  } else {
    navigator.removeRoute<Object?>(route, result);
  }
}

/// Ignore rapid repeated activations, but allow a dialog to present its own
/// confirmation from the new, current context.
Future<T?> showPageDialog<T extends Object?>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
}) async {
  if (!canOpenPage(context)) return null;
  // Keep a dialog in the session that opened it. A nested navigator (e.g.
  // two local profiles side by side) owns its own providers and overlay.
  return showDialog<T>(
    context: context,
    useRootNavigator: false,
    builder: builder,
    barrierDismissible: barrierDismissible,
    barrierColor: barrierColor,
  );
}

Future<T?> showPageSheet<T extends Object?>({
  required BuildContext context,
  required WidgetBuilder builder,
  BoxConstraints? constraints,
  bool? showDragHandle,
}) async {
  if (!canOpenPage(context)) return null;
  return showModalBottomSheet<T>(
    context: context,
    builder: builder,
    constraints: constraints,
    showDragHandle: showDragHandle,
    useSafeArea: true,
    isScrollControlled: true,
  );
}
