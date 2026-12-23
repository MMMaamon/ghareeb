import 'package:flutter/widgets.dart';

/// The main shell is one route. Give Android a synchronous pop disposition
/// for predictive Back, while leaving dialogs and pushed routes in charge
/// of their own pop handling. Nested feed viewports never register a handler.
class TabShell extends StatelessWidget {
  const TabShell({super.key, required this.onBack, required this.child});

  final VoidCallback? onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: onBack == null,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop || !context.mounted || onBack == null) return;
      onBack!();
    },
    child: LayoutBuilder(
      builder: (context, bounds) {
        // When the IME leaves only a strip in landscape, keep the fixed tab
        // controls laid out and let EditableText reveal the focused field.
        // On taller screens the outer scroll view has zero scroll extent.
        final minimum = 240 + 4 * MediaQuery.textScalerOf(context).scale(16);
        return SingleChildScrollView(
          primary: false,
          physics: const ClampingScrollPhysics(),
          child: SizedBox(
            height: bounds.maxHeight < minimum ? minimum : bounds.maxHeight,
            child: child,
          ),
        );
      },
    ),
  );
}

/// Flutter owns the lifetime of mounted elements. The selected destination
/// and the home reset token are supplied by the Riverpod navigation state.
class TabViewport extends StatefulWidget {
  const TabViewport({
    super.key,
    required this.current,
    this.homeEpoch = 0,
    this.compact = false,
    required this.panels,
  }) : assert(current >= 0 && current < panels.length);

  final int current, homeEpoch;
  final bool compact;

  final List<Widget> panels;

  @override
  State<TabViewport> createState() => _TabViewportState();
}

class _TabViewportState extends State<TabViewport> with WidgetsBindingObserver {
  // Only destinations that made it into a Flutter build occupy slots. Several
  // selections in a single frame must not start requests for skipped panels.
  final _mountedTabs = <int>{};
  bool _lowMemory = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateSlots();
  }

  @override
  void didUpdateWidget(TabViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateSlots();
  }

  void _updateSlots() {
    final current = widget.current;
    _mountedTabs.removeWhere((i) => i >= widget.panels.length);
    if (current != 0) {
      _mountedTabs
        ..remove(current)
        ..add(current);
    }
    if (!widget.compact && !_lowMemory) return;
    // Home is permanent. Retain the two most recently visited secondary tabs.
    while (_mountedTabs.length > 2) {
      _mountedTabs.remove(_mountedTabs.first);
    }
  }

  @override
  void didHaveMemoryPressure() {
    setState(() {
      _lowMemory = true;
      _mountedTabs.removeWhere((i) => i != widget.current);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: IndexedStack(
      index: widget.current,
      sizing: StackFit.expand,
      children: [
        for (var i = 0; i < widget.panels.length; i++)
          if (i == 0 || _mountedTabs.contains(i))
            TickerMode(
              key: ValueKey((i, i == 0 ? widget.homeEpoch : 0)),
              enabled: i == widget.current,
              child: widget.panels[i],
            )
          else
            const SizedBox.shrink(),
      ],
    ),
  );
}
