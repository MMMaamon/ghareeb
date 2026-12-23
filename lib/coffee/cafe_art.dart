import 'package:flutter/material.dart';

/// A decorative illustration for the physical left edge of the café banner.
/// The transparent edge lets the banner's own gradient continue under its text.
class CafeArt extends StatelessWidget {
  const CafeArt({super.key});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: const LinearGradient(
        colors: [Colors.white, Colors.transparent],
        stops: [.79, 1],
      ).createShader,
      child: const CustomPaint(size: Size(300, 180), painter: _CafePainter()),
    ),
  );
}

class _CafePainter extends CustomPainter {
  const _CafePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Keep the cup round. The scenery, rather than the porcelain, expands on
    // wider screens. All coordinates are relative to the centre of the cup.
    final scale = size.aspectRatio < 166 / 158
        ? size.width / 166
        : size.height / 158;
    final origin = Offset(size.width * .455, size.height * .69);
    final bounds = (-origin / scale) & (size / scale);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(scale);
    final scene = _CafeScene(canvas);
    scene.evening(bounds);
    scene.counter(bounds);
    scene.porcelain();
    scene.steam();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CafePainter oldDelegate) => false;
}

class _CafeScene {
  _CafeScene(this.canvas);

  final Canvas canvas;
  final _brush = Paint();

  Paint _ink(int color) => _brush
    ..shader = null
    ..color = Color(color);

  Paint _wash(Rect rect, List<Color> shades, {bool vertical = false}) =>
      _ink(0xffffffff)
        ..shader = LinearGradient(
          begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
          end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
          colors: shades,
        ).createShader(rect);

  void _glow(double x, double y, double radius, int color) {
    final area = Rect.fromCircle(center: Offset(x, y), radius: radius);
    canvas.drawOval(
      area,
      _ink(0xffffffff)
        ..shader = RadialGradient(
          colors: [Color(color), Color(color).withAlpha(0)],
        ).createShader(area),
    );
  }

  void _oval(double x, double y, double w, double h, int color) =>
      canvas.drawOval(Rect.fromLTWH(x, y, w, h), _ink(color));

  void _star(double x, double y, double r) {
    canvas.drawPath(
      Path()
        ..moveTo(x, y - r)
        ..quadraticBezierTo(x + .5, y - .5, x + r * .8, y)
        ..quadraticBezierTo(x + .5, y + .5, x, y + r)
        ..quadraticBezierTo(x - .5, y + .5, x - r * .8, y)
        ..quadraticBezierTo(x - .5, y - .5, x, y - r),
      _ink(0xffffdf9a),
    );
  }

  void evening(Rect bounds) {
    canvas.drawRect(
      bounds,
      _wash(Rect.fromLTRB(bounds.left, -103, bounds.right, 4), const [
        Color(0xff30134f),
        Color(0xff744289),
        Color(0xffff9380),
      ], vertical: true),
    );
    _glow(-44, -75, 34, 0x72ff9f5e);
    canvas.drawPath(
      Path()
        ..moveTo(-41, -87)
        ..cubicTo(-57, -79, -42, -58, -29, -70)
        ..cubicTo(-42, -66, -48, -79, -41, -87),
      _ink(0xffffe5a0),
    );
    for (final point in const [
      Offset(-91, -68),
      Offset(-61, -93),
      Offset(-55, -56),
      Offset(-26, -88),
      Offset(-1, -94),
      Offset(27, -63),
      Offset(34, -91),
      Offset(72, -70),
      Offset(82, -39),
    ]) {
      canvas.drawCircle(point, 1, _ink(0xccffe9be));
    }
    _star(-67, -70, 4);
    _star(32, -79, 5);
    _star(-26, -48, 4);
    _star(39, -45, 3);

    // Two staggered rows of rooftops beyond the counter.
    for (var i = -9; i <= 9; i++) {
      final x = i * 15.0;
      final roof = -24.0 - (i * 7 % 14);
      canvas.drawRect(Rect.fromLTRB(x, roof, x + 15, 7), _ink(0xff864273));
      final front = -11.0 - (i * 5 % 17);
      canvas.drawRect(Rect.fromLTRB(x + 4, front, x + 19, 7), _ink(0xff492052));
      for (final dx in [7.0, 12.0]) {
        canvas.drawRect(
          Rect.fromLTWH(x + dx, front + 5, 2, 4),
          _ink(0xffec9069),
        );
      }
    }
    _tower(-62, -52);
    _tower(82, -43);
    canvas.drawPath(
      Path()
        ..moveTo(-58, -23)
        ..cubicTo(-58, -36, -48, -36, -45, -44)
        ..cubicTo(-42, -36, -32, -36, -32, -23)
        ..lineTo(-32, 6)
        ..lineTo(-58, 6),
      _ink(0xff532158),
    );
    _lamp(bounds.top);
  }

  void _tower(double x, double y) {
    final wall = _ink(0xff54215c);
    canvas.drawPath(
      Path()
        ..moveTo(x - 4, 7)
        ..lineTo(x - 3, y + 12)
        ..lineTo(x - 5, y + 9)
        ..lineTo(x - 3, y + 9)
        ..lineTo(x - 3, y)
        ..lineTo(x, y - 9)
        ..lineTo(x + 3, y)
        ..lineTo(x + 3, y + 9)
        ..lineTo(x + 5, y + 9)
        ..lineTo(x + 3, y + 12)
        ..lineTo(x + 4, 7),
      wall,
    );
    _oval(x - 1, y + 1, 2, 7, 0xffffc284);
    _oval(x - 1, y + 17, 2, 6, 0xffe58068);
  }

  void _lamp(double top) {
    _glow(56, -65, 30, 0x8aff9246);
    canvas.drawRect(Rect.fromLTRB(55.3, top, 56.7, -82), _ink(0xffbd755d));
    _oval(53.5, -86, 5, 5, 0xffffce79);
    final lamp = Path()
      ..moveTo(56, -83)
      ..lineTo(65, -74)
      ..lineTo(62, -56)
      ..lineTo(56, -51)
      ..lineTo(50, -56)
      ..lineTo(47, -74)
      ..close();
    canvas.drawPath(
      lamp,
      _wash(lamp.getBounds(), const [
        Color(0xff8e4450),
        Color(0xffffbe66),
        Color(0xff8a3851),
      ]),
    );
    canvas.drawPath(
      Path()
        ..moveTo(51, -73)
        ..lineTo(61, -73)
        ..lineTo(59, -58)
        ..lineTo(53, -58),
      _ink(0xffffe28b),
    );
    _glow(56, -65, 12, 0xfffff7ae);
    _oval(54, -70, 4, 10, 0xfffffbd2);
    _oval(54.5, -52, 3, 4, 0xffffc472);
  }

  void counter(Rect bounds) {
    final wood = Rect.fromLTRB(bounds.left, 6, bounds.right, bounds.bottom);
    canvas.drawRect(
      wood,
      _wash(wood, const [
        Color(0xffd26d60),
        Color(0xff843855),
        Color(0xff411a40),
      ], vertical: true),
    );
    _oval(-89, 8, 160, 1.6, 0x77ffca80);
    _oval(-112, 16, 68, 1, 0x88ffd693);
    _oval(48, 24, 65, 1, 0x88ffb581);
    _oval(-75, 28, 153, 16, 0x77290731);
    // A footed saucer with a fine gilt lip.
    const plate = Rect.fromLTWH(-66, 10, 132, 30);
    canvas.drawOval(
      plate.shift(const Offset(0, 5)),
      _wash(plate, const [
        Color(0xffe88361),
        Color(0xffffc381),
        Color(0xffa35365),
      ]),
    );
    canvas.drawOval(plate, _ink(0xffffe3a6));
    canvas.drawOval(
      plate.deflate(2),
      _wash(plate, const [
        Color(0xffe69a7c),
        Color(0xffad4964),
        Color(0xffffc288),
      ]),
    );
    _oval(-43, 17, 88, 18, 0x995a2044);
    _bean(-65, 39, .38);
    _bean(-78, 34, -.48);
    _bean(60, 39, -.6);
  }

  void _bean(double x, double y, double angle) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angle);
    _oval(-6, -3, 12, 9, 0xff3f1732);
    _oval(-6, -4, 12, 7, 0xff8f4641);
    canvas.drawPath(
      Path()
        ..moveTo(-6, 0)
        ..cubicTo(-1, -3, 1, 1, 6, -1)
        ..cubicTo(1, 3, -1, -2, -6, 0),
      _ink(0xff41182f),
    );
    _oval(-3, -3, 5, 1, 0xffea8960);
    canvas.restore();
  }

  void porcelain() {
    final handle = Path()
      ..moveTo(42, -12)
      ..cubicTo(75, -30, 73, 14, 34, 14);
    for (final (dy, width, color) in const [
      (2.0, 10.0, 0xffcd6e60),
      (0.0, 8.0, 0xffffba77),
      (-2.0, 3.0, 0xffffe8ad),
    ]) {
      canvas.drawPath(
        handle.shift(Offset(0, dy)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = Color(color),
      );
    }

    _oval(-24, 18, 48, 13, 0xffdf8661);
    final cup = Path()
      ..moveTo(-46, -20)
      ..cubicTo(-46, 13, -24, 28, 0, 28)
      ..cubicTo(24, 28, 46, 13, 46, -20)
      ..close();
    canvas.drawPath(
      cup,
      _wash(cup.getBounds(), const [
        Color(0xffffbe75),
        Color(0xffffeec6),
        Color(0xffffdca7),
        Color(0xffffb878),
        Color(0xffde7760),
      ]),
    );
    // The same pair of slanted eyes as the Ghareeb character.
    for (final sign in [-1, 1]) {
      final x = 9.0 * sign;
      _glow(2 * x, 13, 8, 0xcaff7e76);
      canvas.save();
      canvas.translate(x, 8);
      canvas.rotate(.23);
      _oval(-2.5, -5, 5, 10, 0xff49204c);
      canvas.restore();
    }
    _oval(-46, -36, 92, 32, 0xfffff3d2);
    _oval(-42, -33, 84, 26, 0xffb95642);
    _oval(-41, -30, 82, 23, 0xff6b2731);
    _oval(-37, -28, 74, 20, 0xffba5b37);
    _oval(-32, -27, 64, 17, 0xffdf8348);
    // Latte art follows the same perspective as the rim.
    canvas.drawPath(
      Path()
        ..moveTo(0, -13)
        ..cubicTo(-8, -15, -27, -19, -16, -23)
        ..quadraticBezierTo(-8, -26, 0, -21)
        ..quadraticBezierTo(8, -26, 16, -23)
        ..cubicTo(27, -19, 8, -15, 0, -13),
      _ink(0xffffeab4),
    );
  }

  void steam() {
    final mist = _wash(const Rect.fromLTRB(-30, -92, 30, -22), const [
      Color(0x00fff1dd),
      Color(0xfaffdbb3),
      Color(0x44ffe1ba),
    ], vertical: true);
    canvas.drawPath(
      Path()
        ..moveTo(-8, -24)
        ..cubicTo(-5, -44, -31, -47, -11, -69)
        ..quadraticBezierTo(1, -82, -8, -94)
        ..cubicTo(12, -78, -23, -67, -10, -49)
        ..quadraticBezierTo(1, -35, -8, -24),
      mist,
    );
    canvas.drawPath(
      Path()
        ..moveTo(8, -27)
        ..cubicTo(19, -43, -5, -48, 11, -62)
        ..quadraticBezierTo(21, -70, 12, -78)
        ..cubicTo(32, -69, 3, -57, 13, -47)
        ..quadraticBezierTo(20, -34, 8, -27),
      mist,
    );
  }
}
