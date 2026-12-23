part of 'feed.dart';

enum _FeedJump { top, back }

/// Keep a single, reversible jump inside this list. The controller and its
/// page storage remain owned by the feed; no extra route or global history.
class _FeedReturn extends StatefulWidget {
  const _FeedReturn({
    required this.scroll,
    required this.scope,
    required this.rows,
    required this.child,
  });

  final ScrollController scroll;
  final Object scope;
  final List<DiscussionHit> rows;
  final Widget child;

  @override
  State<_FeedReturn> createState() => _FeedReturnState();
}

class _FeedReturnState extends State<_FeedReturn> {
  double? _origin;
  _FeedJump? _action;
  Object? _flight;
  bool _queued = false;

  ScrollPosition? get _position => widget.scroll.positions.singleOrNull;

  @override
  void didUpdateWidget(_FeedReturn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scroll != widget.scroll ||
        oldWidget.scope != widget.scope ||
        ((_origin != null || _flight != null) && !_sameRows(oldWidget.rows))) {
      _flight = null;
      _origin = null;
      _action = null;
      _syncAfterLayout();
    }
  }

  bool _sameRows(List<DiscussionHit> before) {
    final after = widget.rows;
    if (before.length != after.length) return false;
    for (var i = 0; i < after.length; i++) {
      if (before[i].post.id != after[i].post.id ||
          before[i].reply?.id != after[i].reply?.id) {
        return false;
      }
    }
    return true;
  }

  _FeedJump? _nextAction(ScrollPosition? p) {
    if (p == null || !p.hasContentDimensions || p.viewportDimension < 200) {
      return null;
    }
    if (_origin != null && p.extentBefore < 1 && p.extentAfter > 0) {
      return _FeedJump.back;
    }
    // Leave the last card's actions uncovered at the bottom.
    if (p.extentBefore >= 1.4 * p.viewportDimension && p.extentAfter > 80) {
      return _FeedJump.top;
    }
    return null;
  }

  // Notifications can arrive during layout, including after a resize.
  // Only rebuild when the button changes, never for every scrolling pixel.
  void _syncAfterLayout() {
    if (_queued || _flight != null) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!mounted || _flight != null) return;
      final next = _nextAction(_position);
      if (next != _FeedJump.back) _origin = null;
      if (next != _action) setState(() => _action = next);
    });
  }

  Future<void> _move(_FeedJump action) async {
    if (!mounted) return;
    final p = _position;
    if (p == null ||
        _flight != null ||
        action != _action ||
        action != _nextAction(p) ||
        !canOpenPage(context) ||
        !TickerMode.of(context)) {
      return;
    }

    final flight = Object();
    _flight = flight;
    final start = p.pixels;
    final target = (_origin ?? p.minScrollExtent)
        .clamp(p.minScrollExtent, p.maxScrollExtent)
        .toDouble();
    setState(() => _action = null);
    if (MediaQuery.disableAnimationsOf(context)) {
      p.jumpTo(target);
    } else {
      await p.animateTo(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
    if (!mounted || _flight != flight) return;
    _flight = null;
    // A manual drag can interrupt an animation before reaching the top.
    _origin = action == _FeedJump.top && p == _position && p.extentBefore < 1
        ? start
        : null;
    setState(() => _action = _nextAction(_position));
  }

  @override
  Widget build(BuildContext context) {
    final action = _action;
    final visible =
        action != null &&
        TickerMode.of(context) &&
        ModalRoute.isCurrentOf(context) == true &&
        // Scaffold can consume the keyboard inset before building its body.
        MediaQuery.viewInsetsOf(context).bottom == 0 &&
        View.of(context).viewInsets.bottom == 0;
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (note) {
            if (note.depth == 0) _syncAfterLayout();
            return false;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (note) {
              if (note.depth == 0) _syncAfterLayout();
              return false;
            },
            child: widget.child,
          ),
        ),
        PositionedDirectional(
          end: 14,
          bottom: 14,
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 140),
            child: visible ? _button(context, action) : null,
          ),
        ),
      ],
    );
  }

  Widget _button(BuildContext context, _FeedJump action) {
    final back = action == _FeedJump.back;
    final label = back ? tr('ارجع لمكانك') : tr('أول الخلاصة');
    final icon = Icon(
      back ? Icons.arrow_downward_rounded : Icons.vertical_align_top_rounded,
      size: 20,
    );
    final key = ValueKey(back ? 'feed-go-back' : 'feed-to-top');
    // Leave the reply text readable on compact and enlarged layouts.
    if (MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(14) > 17) {
      return IconButton.filled(
        key: key,
        tooltip: label,
        icon: icon,
        style: IconButton.styleFrom(minimumSize: const Size.square(48)),
        onPressed: () => _move(action),
      );
    }
    return FilledButton.icon(
      key: key,
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        elevation: 3,
        shadowColor: Theme.of(
          context,
        ).colorScheme.shadow.withValues(alpha: .34),
      ),
      icon: icon,
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      onPressed: () => _move(action),
    );
  }
}
