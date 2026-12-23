part of 'post_artwork.dart';

extension _City on _Scene {
  void flight() {
    // Sunset behind the rooftops and a layer of high, wind-swept clouds.
    halo(31, 84, 53, 0xeaffbb65);
    dot(31, 87, 23, 0x42fffbb1);
    dot(31, 87, 17, 0xffffefaf);
    cloud(10, 35, .7, 0x77f89bbe);
    cloud(17, 39, .39, 0x77ffc6d2);
    cloud(6, 48, .55, 0x9affc6d2);
    cloud(119, 65, .74, 0xffffb896);
    cloud(144, 56, .45, 0xabb995dd);
    cloud(17, 88, .6, 0x9fffbd86);
    cloud(100, 75, .72, 0xcaffcd91);
    _skyline(91, 9, 0xffba5d79, 0xfff4a27f);
    _skyline(105, 15, 0xff783865, 0xfffc9c79);
    _skyline(121, 23, 0xff402350, 0xffffb76e);

    // Slender radio mast with a beacon and aerials silhouetted at dusk.
    box(95, 83, 8, 30, 0xff59305e);
    box(96.5, 80, 5, 8, 0xff59305e);
    line(99, 81, 99, 70, 0xff59305e, 1);
    dot(99, 70, 1.1, 0xfffff7d1);
    for (final y in [85.0, 89.0, 93.0, 101.0]) {
      box(96, y, 1, 2, 0xffef9978);
      box(98, y, 2, 2, 0xffef9978);
    }
    // Dark parapet, railing and a pot of leaves frame the bright city.
    const wall = 0xff21143d;
    box(-150, 136, 230, bottom - 136, wall);
    box(-150, 134, 230, 2, 0xff41234a);
    line(-65, 115, 78, 124, wall, 2.6);
    line(-65, 113.5, 78, 122.5, 0xffec8f73, .85);
    for (double x = -60; x < 80; x += 11) {
      box(x, 119 + x * .061, 1.9, 17, wall);
    }
    box(75, 121, 5, 20, wall);
    box(73, 120, 9, 3, wall);
    path(
      Path()
        ..moveTo(-3, 118)
        ..lineTo(19, 118)
        ..lineTo(16, 135)
        ..lineTo(1, 135)
        ..close(),
      wall,
    );
    for (final (angle, length) in [
      (-.62, 29.0),
      (-.24, 39.0),
      (.22, 28.0),
      (.87, 23.0),
      (1.28, 22.0),
    ]) {
      canvas.save();
      canvas.translate(8, 120);
      canvas.rotate(angle);
      path(
        Path()
          ..moveTo(0, 1)
          ..quadraticBezierTo(-10, -length * .55, 0, -length)
          ..quadraticBezierTo(7, -length * .58, 0, 1),
        wall,
      );
      canvas.restore();
    }
    box(-5, 117, 26, 2.5, 0xff733656);
    _plane();
  }

  void _skyline(double y, double unit, int color, int glow) {
    final row = Path(), lights = Path(), shade = Path();
    for (double x = -65; x < 280;) {
      final width = unit * (.68 + random.nextDouble() * .8);
      final top = y - unit * random.nextDouble();
      row.addRect(Rect.fromLTRB(x, top, x + width + .5, bottom));
      shade.addRect(Rect.fromLTWH(x, top, width * .32, bottom - top));
      if (random.nextBool()) {
        row.addRect(
          Rect.fromLTWH(
            x + width * .2,
            top - unit * .19,
            width * .41,
            unit * .22,
          ),
        );
      }
      if (unit > 10) {
        for (double xx = x + 3; xx < x + width - 2; xx += 5) {
          for (double yy = top + 3; yy < math.min(149, bottom) - 2; yy += 6) {
            if (random.nextDouble() < .40) {
              lights.addRect(Rect.fromLTWH(xx, yy, 1.7, 2.5));
            }
          }
        }
      }
      x += width;
    }
    path(row, color);
    path(shade, 0x28141040);
    path(lights, glow);
  }

  void _plane() {
    // A single dashed arc rolls below the folded paper and exits the frame.
    final trail = Path()
      ..moveTo(54, 59)
      ..cubicTo(14, 90, 4, 48, 23, 55)
      ..cubicTo(44, 66, 9, 85, -14, 64);
    final measure = trail.computeMetrics().first;
    final dashes = Path();
    for (double start = 1; start < measure.length; start += 5.6) {
      dashes.addPath(measure.extractPath(start, start + 2.4), Offset.zero);
    }
    stroke(dashes, 0xeafff9e5, 1.3);
    halo(72, 45, 45, 0x99ffbc6b);
    // Fold edges catch the sun. The orange underside is kept dark enough to
    // separate the plane from the sunlit horizon.
    const tip = Offset(114, 17);
    void triangle(Offset a, Offset b, Offset c, int color) =>
        path(Path()..addPolygon([a, b, c], true), color);
    triangle(const Offset(33, 42), tip, const Offset(59, 53), 0xffffe7ae);
    triangle(const Offset(33, 42), tip, const Offset(45, 44), 0xfffffff0);
    triangle(const Offset(59, 53), tip, const Offset(59, 73), 0xffee6c48);
    triangle(
      const Offset(59, 73),
      const Offset(75, 60),
      const Offset(66, 54),
      0xff942e51,
    );
    triangle(const Offset(66, 54), tip, const Offset(86, 69), 0xffff973e);
    triangle(const Offset(66, 54), tip, const Offset(72, 58), 0xffffbc5f);
    line(66, 54, 113, 17.5, 0xffffda8c, 1.1);
    line(86, 68, 113, 17.5, 0xffffd87e, .8);
    line(44, 55, 31, 58, 0x8fffeac0, 1);
    line(50, 34, 37, 38, 0xaffff2d6, .8);
  }
}
