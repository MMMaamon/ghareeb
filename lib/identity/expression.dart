import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../impact/impact.dart';
import 'avatar.dart';
import 'character_image.dart'
    if (dart.library.js_interop) 'character_image_web.dart';

/// Expressions belong to actions. They have no member ID and never change
/// the stable artwork or name chosen for a profile.
enum Expression {
  understood(4, 0xff178d9b),
  perspective(0, 0xffdf921e),
  laughter(3, 0xffe26835),
  support(6, 0xffda4969),
  relief(5, 0xff4e9863),
  wave(1, 0xff7861cf),
  respect(3, 0xffe7a020),
  same(1, 0xff229ca2),
  disagree(7, 0xff835bc0),
  apologize(2, 0xff388ac1),
  learn(0, 0xff478ada),
  thanks(6, 0xffe47834);

  const Expression(this.fallback, this._color);
  final int fallback;
  final int _color;
  String get asset => 'branding/gestures/$name.webp';
  Color get accent => Color(_color);
}

extension ImpactExpression on ImpactKind {
  Expression get expression => switch (this) {
    ImpactKind.understood => Expression.understood,
    ImpactKind.perspective => Expression.perspective,
    ImpactKind.laughter => Expression.laughter,
    ImpactKind.support => Expression.support,
    ImpactKind.relief => Expression.relief,
  };
}

/// One short gesture per activation. A returning reader sees the saved state
/// immediately, without a wall of animated faces on every scroll or refresh.
class ExpressionFace extends StatefulWidget {
  const ExpressionFace(
    this.expression, {
    super.key,
    this.size = 38,
    this.active = false,
    this.playOnOpen = false,
  });

  final Expression expression;
  final double size;
  final bool active, playOnOpen;

  @override
  State<ExpressionFace> createState() => _ExpressionFaceState();
}

class _ExpressionFaceState extends State<ExpressionFace>
    with SingleTickerProviderStateMixin {
  AnimationController? _motion;
  bool _opened = false;
  bool _reduced = false;

  void _play() {
    if (_reduced) return;
    final controller = _motion ??= AnimationController(vsync: this);
    controller.duration = Duration(
      milliseconds: switch (widget.expression) {
        Expression.relief || Expression.apologize => 660,
        Expression.laughter || Expression.respect => 570,
        _ => 485,
      },
    );
    controller.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    if (_reduced) _motion?.value = 1;
    if (!_opened && widget.playOnOpen) _play();
    _opened = true;
  }

  @override
  void didUpdateWidget(ExpressionFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active &&
        (!oldWidget.active || widget.expression != oldWidget.expression)) {
      _play();
    } else if (!widget.active && oldWidget.active) {
      _motion?.value = 1;
    }
  }

  @override
  void dispose() {
    _motion?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final face = widget.expression;
    final size = widget.size;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final visual = ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: (dark ? face.accent : const Color(0xff5b4582))
                    .withValues(alpha: dark ? .26 : .19),
                blurRadius: size * .15,
                spreadRadius: -size * .08,
                offset: Offset(0, size * .06),
              ),
            ],
          ),
          child: Image(
            image: characterImage(face.asset),
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) =>
                CharacterPose(index: face.fallback, size: size, fallback: ''),
          ),
        ),
      ),
    );
    final clock = _motion;
    if (_reduced || clock == null) return visual;
    return AnimatedBuilder(
      animation: clock,
      child: visual,
      builder: (_, child) {
        final t = clock.value;
        if (t >= 1 || t <= 0) return child!;
        final pulse = math.sin(t * math.pi);
        final twice = math.sin(4 * math.pi * t) * pulse;
        // Movement is measured in fractions of the drawing. Keep the whole
        // silhouette intact and leave the tap target stationary.
        final (dx, dy, angle, grow) = switch (face) {
          Expression.understood => (
            .045 * pulse,
            -.035 * pulse,
            .19 * pulse,
            .09 * pulse,
          ),
          Expression.perspective ||
          Expression.learn => (0.0, -.17 * pulse, -.08 * pulse, .14 * pulse),
          Expression.laughter || Expression.respect => (
            .03 * twice,
            -.16 * twice.abs(),
            .17 * twice,
            .08 * pulse,
          ),
          Expression.support || Expression.thanks => (
            0.0,
            -.03 * pulse,
            -.085 * pulse,
            .14 * pulse + .05 * twice,
          ),
          Expression.relief => (0.0, -.08 * pulse, .045 * pulse, .1 * pulse),
          Expression.apologize => (0.0, .08 * pulse, .14 * pulse, -.07 * pulse),
          Expression.disagree => (
            .04 * twice,
            -.04 * pulse,
            -.15 * pulse,
            .06 * pulse,
          ),
          Expression.same || Expression.wave => (
            .05 * pulse,
            -.09 * pulse,
            .2 * twice,
            .06 * pulse,
          ),
        };
        return Transform.translate(
          offset: Offset(size * dx, size * dy),
          child: Transform.rotate(
            angle: angle,
            child: Transform.scale(scale: 1 + grow, child: child),
          ),
        );
      },
    );
  }
}
