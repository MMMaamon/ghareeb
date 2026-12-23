import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'demo_boundary.dart';

/// A dedicated session for a shared demonstration device. Replacing the
/// boundary also replaces navigation, drafts and every account provider.
class GuestSession extends StatefulWidget {
  const GuestSession({super.key, this.child});
  final Widget? child;

  static const idleLimit = Duration(minutes: 10);
  static bool active(BuildContext context) =>
      context.findAncestorWidgetOfExactType<GuestSession>() != null;

  @override
  State<GuestSession> createState() => _GuestSessionState();
}

class _GuestSessionState extends State<GuestSession>
    with WidgetsBindingObserver {
  int _generation = 0;
  Timer? _timer;
  bool _hidden = false;
  DateTime? _deadline;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onKey);
    _arm();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent) _arm();
    return false;
  }

  void _arm() {
    if (_hidden || !mounted) return;
    // A timer can be throttled when a device sleeps.
    if (_deadline != null && !DateTime.now().isBefore(_deadline!)) {
      _reset();
      return;
    }
    _timer?.cancel();
    _deadline = DateTime.now().add(GuestSession.idleLimit);
    _timer = Timer(GuestSession.idleLimit, _reset);
  }

  void _reset() {
    _timer?.cancel();
    _deadline = null;
    if (!mounted) return;
    setState(() => _generation++);
    // The next input restarts the clock. There is no participant yet.
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _hidden = false;
      if (_deadline != null && !DateTime.now().isBefore(_deadline!)) _reset();
    } else if (!_hidden &&
        (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached)) {
      _hidden = true;
      _reset();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _arm(),
    onPointerSignal: (_) => _arm(),
    child: KeyedSubtree(
      key: ValueKey(_generation),
      child: widget.child ?? const DemoBoundary.trial(),
    ),
  );
}
