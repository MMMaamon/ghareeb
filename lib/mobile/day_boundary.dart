import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/repository.dart';
import '../scenarios/catalog.dart';

/// Keep the existing navigator (including the editor) mounted when the day
/// rolls over. The account server owns UTC dates, the demo uses device time.
class DayBoundary extends ConsumerStatefulWidget {
  const DayBoundary({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<DayBoundary> createState() => _DayBoundaryState();
}

class _DayBoundaryState extends ConsumerState<DayBoundary>
    with WidgetsBindingObserver {
  Timer? _timer;
  late String _day;

  DateTime get _now => ref.read(repositoryProvider).demo
      ? DateTime.now()
      : DateTime.now().toUtc();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _day = dayIdFor(_now);
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    final now = _now;
    final midnight = now.isUtc
        ? DateTime.utc(now.year, now.month, now.day + 1)
        : DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(
      midnight.difference(now) + const Duration(seconds: 1),
      _check,
    );
  }

  Future<void> _check() async {
    if (!mounted) return;
    final next = dayIdFor(_now);
    if (next != _day) {
      try {
        await ref.read(communityProvider.notifier).refresh();
        _day = next;
      } on CommunityError {
        if (!mounted) return;
        _timer?.cancel();
        _timer = Timer(const Duration(seconds: 5), _check);
        return;
      }
    }
    if (mounted) _arm();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
