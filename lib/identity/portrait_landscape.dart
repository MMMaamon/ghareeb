import 'package:flutter/material.dart';

/// Tiny illustrated worlds behind the eight portraits. Static, deterministic
/// scenery keeps the same identity while the strip is scrolled or rebuilt.
class PortraitLandscape extends CustomPainter {
  const PortraitLandscape(this.id);

  final int id;

  Color get shade =>
      Color.alphaBlend(const Color(0x83121025), Color(_tints[id].$5));

  // Sky, horizon, distant range, near range, foreground.
  static const _tints = [
    (0xff363295, 0xffdc9cf8, 0xff8b6cc7, 0xff564598, 0xff36235f),
    (0xffff754d, 0xffffe795, 0xfff48c5b, 0xffcb5051, 0xff832d55),
    (0xff17b7bd, 0xffcfffcb, 0xff5cc5a2, 0xff259583, 0xff0d5466),
    (0xfff39b36, 0xffffe9a0, 0xffdf8a51, 0xffae5f44, 0xff683747),
    (0xff367fe2, 0xffb7f9ff, 0xff729de5, 0xff4b70b6, 0xff244b8b),
    (0xfff065a0, 0xffffdbd0, 0xffe995b7, 0xffc4569a, 0xff772979),
    (0xff62b260, 0xffffed9c, 0xff8dc06c, 0xff419161, 0xff19594b),
    (0xffc03865, 0xffffbd73, 0xffd76557, 0xffa13a58, 0xff611a56),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final (sky, light, far, mid, near) = _tints[id];
    final paint = Paint();
    const bounds = Rect.fromLTWH(0, 0, 100, 130);
    canvas.save();
    canvas.scale(size.width / 100, size.height / 130);

    void wash(List<Color> colors, List<double> stops) {
      final gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
        stops: stops,
      );
      canvas.drawRect(bounds, paint..shader = gradient.createShader(bounds));
      paint.shader = null;
    }

    void path(Path shape, int color) =>
        canvas.drawPath(shape, paint..color = Color(color));

    void dot(double x, double y, double radius, int color) =>
        canvas.drawCircle(Offset(x, y), radius, paint..color = Color(color));

    void glow(double x, double y) {
      dot(x, y, 21, 0x20fffde4);
      dot(x, y, 15, 0x30fffde4);
      dot(x, y, 10, 0xfffff9d6);
    }

    void sparkle(double x, double y, double r) {
      path(
        Path()
          ..moveTo(x, y - r)
          ..quadraticBezierTo(x + .4, y, x + r * .79, y)
          ..quadraticBezierTo(x, y + .4, x, y + r)
          ..quadraticBezierTo(x - .4, y, x - r * .79, y)
          ..quadraticBezierTo(x, y - .4, x, y - r),
        0xfffff7c8,
      );
    }

    void cloud(double x, double y, double scale) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(scale);
      path(
        Path()
          ..moveTo(-24, 0)
          ..quadraticBezierTo(-23, -4, -14, -3)
          ..cubicTo(-13, -9, -7, -10, -3, -7)
          ..cubicTo(0, -19, 15, -16, 15, -5)
          ..quadraticBezierTo(24, -6, 26, 0)
          ..close(),
        0x90fff7ee,
      );
      canvas.restore();
    }

    void bird(double x, double y, double scale) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(scale);
      path(
        Path()
          ..moveTo(-7, -1)
          ..quadraticBezierTo(-3, -2, 0, 0)
          ..quadraticBezierTo(3, -5, 7, -4)
          ..quadraticBezierTo(2, -2, 0, 3)
          ..quadraticBezierTo(-3, 0, -7, -1),
        0xb2372551,
      );
      canvas.restore();
    }

    // Small branching silhouettes frame the portrait without covering it.
    void branch(double x, double y, double rotation, int color) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rotation);
      path(
        Path()
          ..moveTo(-1, 0)
          ..lineTo(0, -38)
          ..lineTo(1, 0),
        color,
      );
      for (var i = 0; i < 6; i++) {
        canvas.save();
        canvas.translate(0, -5.0 * i);
        canvas.rotate(i.isEven ? -.78 : .72);
        path(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(-6, -6, 0, -14)
            ..quadraticBezierTo(6, -6, 0, 0),
          color,
        );
        canvas.restore();
      }
      canvas.restore();
    }

    void pines(double x, double bottom, double height) {
      canvas.save();
      canvas.translate(x, bottom);
      canvas.scale(height / 36);
      for (var i = 0; i < 4; i++) {
        final top = -36.0 + i * 7;
        path(
          Path()
            ..moveTo(0, top)
            ..lineTo(6.0 + i, top + 15)
            ..lineTo(-6.0 - i, top + 15)
            ..close(),
          near,
        );
      }
      canvas.restore();
    }

    wash([Color(sky), Color(light)], const [0, .56]);
    switch (id) {
      case 0:
        dot(74, 18, 17, 0x25fff5c7);
        path(
          Path()
            ..moveTo(76, 7)
            ..cubicTo(67, 17, 76, 27, 85, 20)
            ..cubicTo(81, 36, 55, 19, 76, 7),
          0xffffefb0,
        );
        sparkle(20, 22, 6);
        sparkle(36, 10, 3);
        sparkle(12, 45, 3);
        for (final (x, y) in const [
          (8, 30),
          (64, 12),
          (48, 19),
          (87, 32),
          (30, 20),
          (91, 13),
          (10, 60),
          (53, 9),
        ]) {
          dot(x.toDouble(), y.toDouble(), 1, 0xfff4e5ff);
        }
      case 1 || 3:
        glow(id == 1 ? 22 : 79, 22);
        cloud(id == 1 ? 0 : 99, 40, .8);
        bird(id == 1 ? 72 : 21, 16, 1);
        bird(id == 1 ? 83 : 36, 21, .65);
      case 2 || 4 || 6:
        cloud(10, 25, 1.1);
        cloud(90, 40, .8);
        if (id == 2) {
          branch(105, 5, -1.9, 0x80337d6c);
          bird(48, 15, .8);
        } else if (id == 4) {
          sparkle(76, 14, 5);
          sparkle(64, 23, 3);
          sparkle(14, 35, 3);
        } else {
          glow(76, 20);
        }
      case 5 || 7:
        cloud(92, 29, .85);
        branch(-4, 0, 1.95, 0x99502d5f);
        for (final (x, y) in const [
          (10, 13),
          (20, 6),
          (28, 18),
          (35, 12),
          (17, 20),
        ]) {
          dot(x.toDouble(), y.toDouble(), 5, id == 5 ? 0xffffbad4 : 0xfff17d4b);
          dot(x + 1.0, y - 2.0, 3, id == 5 ? 0xffffe6dd : 0xffffb36c);
        }
        sparkle(47, 15, 4);
    }

    if (id == 4) {
      path(
        Path()
          ..moveTo(-2, 59)
          ..lineTo(12, 41)
          ..lineTo(48, 73)
          ..lineTo(87, 49)
          ..lineTo(103, 66)
          ..lineTo(105, 130)
          ..lineTo(-2, 130),
        far,
      );
      path(
        Path()
          ..moveTo(0, 56)
          ..lineTo(12, 41)
          ..lineTo(26, 54)
          ..lineTo(16, 51)
          ..lineTo(13, 55)
          ..lineTo(10, 51),
        0xfff7fbff,
      );
      path(
        Path()
          ..moveTo(77, 55)
          ..lineTo(87, 49)
          ..lineTo(100, 63)
          ..lineTo(89, 57)
          ..lineTo(85, 59),
        0xfff7fbff,
      );
    } else {
      path(
        Path()
          ..moveTo(0, 48)
          ..cubicTo(18, 51, 45, 84, 66, 66)
          ..quadraticBezierTo(93, 45, 100, 48)
          ..lineTo(100, 130)
          ..lineTo(0, 130),
        far,
      );
    }
    path(
      Path()
        ..moveTo(0, 61)
        ..cubicTo(20, 58, 34, 89, 63, 77)
        ..quadraticBezierTo(95, 58, 100, 66)
        ..lineTo(100, 130)
        ..lineTo(0, 130),
      mid,
    );
    path(
      Path()
        ..moveTo(0, 80)
        ..cubicTo(24, 78, 46, 110, 100, 76)
        ..lineTo(100, 130)
        ..lineTo(0, 130),
      near,
    );
    if (id == 0 || id == 3 || id == 4) {
      pines(3, 89, 39);
      pines(13, 94, 29);
      pines(96, 93, 38);
      pines(85, 100, 22);
    } else {
      branch(0, 98, .37, near);
      branch(103, 100, -.45, near);
      branch(92, 101, .12, near);
    }
    sparkle(19, 85, 3.8);
    sparkle(78, 91, 2.8);
    dot(10, 72, 1.4, 0xffffedb7);
    dot(88, 78, 1.4, 0xfffff4c0);
    wash(
      const [Color(0x0013102c), Color(0x6613102c), Color(0xb513102c)],
      const [.55, .76, 1],
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(PortraitLandscape oldDelegate) => id != oldDelegate.id;
}
