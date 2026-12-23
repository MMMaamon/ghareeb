part of 'post_artwork.dart';

/// Keep the focal image in the left third and reserve the right side for live
/// Arabic text. Only the artwork scales here, never the post text.
class _Cover extends CustomPainter {
  const _Cover(
    this.avatar,
    this.topic, {
    this.stacked = false,
    this.thumbnail = false,
  });
  final int avatar;
  final String topic;
  final bool stacked, thumbnail;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final width = size.width;
    final height = size.height;
    // Saved cards have an icon at the right, while Explore has a full title.
    final small = thumbnail && height <= 100;
    final scene = _Scene(canvas, avatar);
    final scale = stacked
        ? math.min(.55, width / 190)
        : math.min(width / (small ? 235 : 390), height / 118);
    final left = math.max(0.0, width * (small ? .32 : .17) - 66 * scale);
    final top = stacked ? 0.0 : height * .5 - 70 * scale;
    final area = Offset.zero & size;
    canvas.save();
    canvas.clipRect(area);
    canvas.save();
    canvas.translate(left, top);
    canvas.scale(scale);
    scene.bottom = math.max(150, (height - top) / scale + 1);
    final bounds = Rect.fromLTRB(
      -left / scale - 1,
      -top / scale - 1,
      width / scale,
      scene.bottom,
    );
    final (night, middle, horizon, light) = switch (topic) {
      'life' => (0xff112650, 0xff3578ae, 0xfffead76, 0xffffedb2),
      'relations' => (0xff471435, 0xffc84978, 0xffff987f, 0xffffd590),
      'mind' => (0xff0e1e47, 0xff215a9a, 0xff55bbcf, 0xffb7f9e4),
      'money' => (0xff052f3c, 0xff087168, 0xff82cab0, 0xffffd37b),
      _ => (0xff211342, 0xff7844b0, 0xffef7889, 0xffffbf68),
    };
    scene.sky(bounds, night, middle, horizon, light);
    switch (topic) {
      case 'relations':
        scene.balloonValley();
      case 'mind':
        scene.lake();
      case 'money':
        scene.garden();
      case 'life':
        scene.morning();
      default:
        scene.flight();
    }
    canvas.restore();
    // The dark portion extends underneath the longest, enlarged titles, even
    // when the panel becomes taller than it is wide.
    final ink = Color(night);
    // A stacked illustration occupies only the upper corner. Blend its
    // distant edge into the sky before fading into the text area below.
    if (stacked) {
      final side = LinearGradient(colors: [ink.withValues(alpha: 0), ink]);
      canvas.drawRect(
        area,
        Paint()
          ..shader = side.createShader(
            Rect.fromLTWH(left + 110 * scale, 0, 125 * scale, height),
          ),
      );
    }
    final fade = LinearGradient(
      begin: stacked ? Alignment.topCenter : Alignment.centerLeft,
      end: stacked ? Alignment.bottomCenter : Alignment.centerRight,
      colors: [
        ink.withValues(alpha: 0),
        ink.withValues(alpha: .04),
        ink.withValues(alpha: .76),
        ink,
      ],
      stops: stacked
          ? const [0, .50, .79, 1]
          : small
          ? const [0, .46, .81, 1]
          : const [0, .20, .335, .59],
    );
    canvas.drawRect(
      area,
      Paint()
        ..shader = fade.createShader(
          stacked ? Rect.fromLTWH(0, 0, width, 78) : area,
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Cover old) =>
      old.avatar != avatar ||
      old.topic != topic ||
      old.stacked != stacked ||
      old.thumbnail != thumbnail;
}

/// All five scenes share a 140-unit horizon and an undistorted focal point.
/// Geometry outside the illustration extends through the clipped poster.
class _Scene {
  _Scene(this.canvas, int avatar) : random = math.Random(19 + avatar);
  final Canvas canvas;
  final math.Random random;
  final brush = Paint();
  late final double bottom;

  Paint fill(int color) => brush
    ..shader = null
    ..color = Color(color);
  void path(Path p, int color) => canvas.drawPath(p, fill(color));
  void dot(double x, double y, double radius, int color) =>
      canvas.drawCircle(Offset(x, y), radius, fill(color));
  void box(double x, double y, double w, double h, int color) =>
      canvas.drawRect(Rect.fromLTWH(x, y, w, h), fill(color));
  Paint pen(int color, double stroke) => Paint()
    ..color = Color(color)
    ..strokeWidth = stroke
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  void line(
    double x,
    double y,
    double x2,
    double y2,
    int color,
    double stroke,
  ) => canvas.drawLine(Offset(x, y), Offset(x2, y2), pen(color, stroke));
  void stroke(Path p, int color, double width) =>
      canvas.drawPath(p, pen(color, width));
  void band(Rect bounds, double y, double end, List<int> colors) {
    canvas.drawRect(
      bounds,
      brush
        ..color = Colors.white
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [for (final c in colors) Color(c)],
        ).createShader(Rect.fromLTRB(0, y, 1, end)),
    );
  }

  void halo(double x, double y, double r, int color) {
    final bounds = Rect.fromCircle(center: Offset(x, y), radius: r);
    canvas.drawOval(
      bounds,
      brush
        ..color = Colors.white
        ..shader = RadialGradient(
          colors: [Color(color), Color(color).withValues(alpha: 0)],
        ).createShader(bounds),
    );
  }

  void sky(Rect bounds, int night, int middle, int horizon, int light) {
    band(bounds, -21, 106, [night, middle, horizon, light]);
    halo(48, 83, 82, light);
    final stars = Path();
    for (int i = 0; i < 64; i++) {
      stars.addOval(
        Rect.fromCircle(
          center: Offset(
            random.nextDouble() * 275 - 35,
            random.nextDouble() * 73,
          ),
          radius: random.nextDouble() * .76 + .29,
        ),
      );
    }
    path(stars, 0x9cfff9e9);
  }

  void cloud(double x, double y, double s, int color) {
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(s);
    path(
      Path()
        ..moveTo(-42, 0)
        ..cubicTo(-36, -4, -28, -3, -20, -3)
        ..cubicTo(-16, -10, -6, -10, -3, -8)
        ..cubicTo(1, -17, 15, -13, 17, -6)
        ..quadraticBezierTo(24, -9, 27, -3)
        ..lineTo(49, 0)
        ..quadraticBezierTo(16, 2, -42, 0),
      color,
    );
    canvas.restore();
  }

  void gull(double x, double y, double scale) {
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(scale);
    path(
      Path()
        ..moveTo(-10, -4)
        ..quadraticBezierTo(-2, -3, 0, 1)
        ..quadraticBezierTo(2, -5, 9, -5)
        ..quadraticBezierTo(3, -3, 0, 4)
        ..quadraticBezierTo(-3, -1, -10, -4),
      0xff42294f,
    );
    canvas.restore();
  }
}
