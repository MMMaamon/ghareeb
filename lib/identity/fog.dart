import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'avatar.dart';
import 'character_image.dart'
    if (dart.library.js_interop) 'character_image_web.dart';
import 'look.dart';

/// What the fog has let through so far. Nothing here is a guess: a part that
/// is still unknown is null, because the page was never told it.
@immutable
class Glimpse {
  const Glimpse({this.sky, this.figure, this.scene, this.look});

  /// The sky and the figure as they are drawn, not as they are stored.
  final int? sky, figure, scene;

  /// The whole drawing, known only at the end.
  final int? look;

  /// How much of the fog is gone, from nothing to everything.
  double get clear => look != null
      ? 3
      : figure != null
      ? 2
      : sky != null
      ? 1
      : 0;
}

/// A ghost standing in the fog. The picture clears by itself whenever
/// [glimpse] knows more than it did.
class FogScene extends StatefulWidget {
  const FogScene({
    super.key,
    required this.glimpse,
    this.ghost = 168,
    this.at = Alignment.center,
    this.drift = false,
    this.child,
  });
  final Glimpse glimpse;
  final double ghost;

  /// Where the ghost stands. The rest of the picture belongs to [child].
  final Alignment at;

  /// Moves the fog slowly. Kept for the page where people meet, and always
  /// still for someone who asked for less motion.
  final bool drift;
  final Widget? child;

  static const unknown = (Color(0xff7d7895), Color(0xff2c2843));

  @override
  State<FogScene> createState() => _FogSceneState();
}

class _FogSceneState extends State<FogScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wind = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 46),
  );

  bool get _still => !widget.drift || MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _blow();
  }

  @override
  void didUpdateWidget(FogScene old) {
    super.didUpdateWidget(old);
    _blow();
  }

  void _blow() {
    // Clear air has nothing left to move.
    if (_still || widget.glimpse.clear >= 3) {
      _wind.stop();
    } else if (!_wind.isAnimating) {
      _wind.repeat();
    }
  }

  @override
  void dispose() {
    _wind.dispose();
    super.dispose();
  }

  static double _part(double value, double from, double to) =>
      ((value - from) / (to - from)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final g = widget.glimpse;
    final look = g.look == null ? null : Look.of(g.look!);
    final sky = look?.shownSky ?? g.sky;
    final (light, dark) = sky == null ? FogScene.unknown : Look.colors[sky];
    final scene = look?.scene ?? g.scene ?? 0;
    final figure = look?.figure ?? g.figure;
    final time = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 1100);
    return RepaintBoundary(
      child: ClipRect(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: g.clear, end: g.clear),
          duration: time,
          curve: Curves.easeInOutCubic,
          builder: (context, clear, child) => AnimatedContainer(
            duration: time,
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(widget.at.x, -.35),
                radius: 1.25,
                colors: [light, dark],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (scene > 0)
                  Opacity(
                    opacity: _part(clear, 1, 2),
                    child: _Sky(scene: scene, at: widget.at),
                  ),
                ExcludeSemantics(
                  child: Align(
                    alignment: widget.at,
                    child: SizedBox.square(
                      dimension: widget.ghost,
                      child: _ghost(clear, figure, look),
                    ),
                  ),
                ),
                if (clear < 3)
                  AnimatedBuilder(
                    animation: _wind,
                    builder: (context, _) => CustomPaint(
                      painter: _FogPainter(
                        time: _wind.value,
                        // The first answers thin it. Only the last one lifts it.
                        density:
                            1 -
                            _part(clear, 0, 3) * .55 -
                            _part(clear, 2, 3) * .45,
                        at: widget.at,
                      ),
                    ),
                  ),
                if (child != null) child,
              ],
            ),
          ),
          child: widget.child,
        ),
      ),
    );
  }

  Widget _ghost(double clear, int? figure, Look? look) {
    final known = figure != null;
    Widget image = Image(
      image: characterImage(PersonaAvatar.characterAsset(figure ?? 0)),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    if (look != null && look.item > 0) {
      image = AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          foregroundPainter: ItemPainter(look.item, look.figure),
          child: image,
        ),
      );
    }
    if (!known) {
      // A shape and nothing more: no eyes, no hands, no way to tell who.
      image = ColorFiltered(
        colorFilter: const ColorFilter.mode(Color(0xffe4e0f2), BlendMode.srcIn),
        child: image,
      );
    }
    final blur = switch (clear) {
      < 1 => ui.lerpDouble(9, 7, clear)!,
      < 2 => ui.lerpDouble(7, 2.6, clear - 1)!,
      _ => ui.lerpDouble(2.6, 0, (clear - 2).clamp(0, 1))!,
    };
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 800),
      child: Opacity(
        key: ValueKey(figure),
        opacity: known ? 1 : .72,
        child: blur < .05
            ? image
            : ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: blur * widget.ghost / 168,
                  sigmaY: blur * widget.ghost / 168,
                  tileMode: TileMode.decal,
                ),
                child: image,
              ),
      ),
    );
  }
}

/// The drawn sky is square. It fills the picture around the ghost.
class _Sky extends StatelessWidget {
  const _Sky({required this.scene, required this.at});
  final int scene;
  final Alignment at;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = math.max(
        box.maxHeight,
        math.min(box.maxWidth, box.maxHeight * 1.7),
      );
      return OverflowBox(
        alignment: at,
        minWidth: 0,
        minHeight: 0,
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: SizedBox.square(
          dimension: side,
          child: CustomPaint(painter: ScenePainter(scene)),
        ),
      );
    },
  );
}

class _FogPainter extends CustomPainter {
  const _FogPainter({
    required this.time,
    required this.density,
    required this.at,
  });
  final double time, density;
  final Alignment at;

  // Where each bank starts, how low it hangs, its size and its pace.
  static const _banks = [
    (.05, .92, .62, 1.0),
    (.38, .98, .70, -1.0),
    (.72, .90, .64, 1.0),
    (.98, .97, .58, -1.0),
    (.20, .60, .44, 1.0),
    (.55, .66, .50, -1.0),
    (.86, .56, .42, 1.0),
    (.42, .30, .34, 1.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (density <= .01 || size.isEmpty) return;
    final center = at.alongSize(size);
    for (final (i, (x, y, r, pace)) in _banks.indexed) {
      final radius = size.height * r;
      final sway = math.sin((time * pace + x) * 2 * math.pi) * radius * .34;
      // The banks gather around the ghost and thin out over the words.
      final spread = math.min(size.width, size.height * 1.9);
      final spot = Offset(
        center.dx + (x - .5) * spread + sway,
        size.height * y,
      );
      final alpha =
          density *
          (i < 4
              ? .62
              : i < 7
              ? .42
              : .30);
      canvas.drawCircle(
        spot,
        radius,
        Paint()
          ..shader = ui.Gradient.radial(
            spot,
            radius,
            [
              Color.fromRGBO(226, 222, 240, alpha),
              Color.fromRGBO(214, 209, 232, alpha * .55),
              const Color.fromRGBO(208, 203, 228, 0),
            ],
            const [0, .45, 1],
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_FogPainter old) =>
      old.time != time || old.density != density || old.at != at;
}
