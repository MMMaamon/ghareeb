part of 'post_artwork.dart';

extension _Landscapes on _Scene {
  void _ridge(double y, double slope, double arch, int color) {
    path(
      Path()
        ..moveTo(-180, bottom)
        ..lineTo(-180, y + slope)
        ..lineTo(-28, y + slope)
        ..cubicTo(54, y + slope - arch, 79, y - slope + arch, 162, y - slope)
        ..lineTo(300, y)
        ..lineTo(300, bottom)
        ..close(),
      color,
    );
  }

  void balloonValley() {
    cloud(91, 71, .61, 0x88ffe7aa);
    cloud(1, 53, .85, 0xa5ffc6bf);
    cloud(132, 31, .6, 0x80ffc6bc);
    cloud(19, 65, .37, 0x82ffe2be);
    dot(21, 96, 25, 0x48fff2a8);
    dot(21, 96, 19, 0xfffff3c6);
    _ridge(95, 11, 19, 0xffcf5d79);
    _ridge(106, -19, -15, 0xff9b3a62);
    _ridge(116, 17, 7, 0xff702151);
    _ridge(133, -20, 12, 0xff4b133e);
    _balloon(108, 72, .35);
    _balloon(19, 33, .23);
    _balloon(59, 48, 1);
  }

  void _balloon(double x, double y, double scale) {
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(scale);
    const cord = 0xff933255;
    line(-10, 20, -4, 39, cord, 1.1);
    line(10, 20, 4, 39, cord, 1.1);
    path(
      Path()
        ..moveTo(-6, 38)
        ..lineTo(6, 38)
        ..lineTo(4, 46)
        ..lineTo(-4, 46)
        ..close(),
      0xff873055,
    );
    box(-6.5, 38, 13, 2, 0xffffd078);
    // The two lobes form a heart instead of using an icon or a glyph.
    path(
      Path()
        ..moveTo(0, -18)
        ..cubicTo(-17, -45, -57, -12, -3, 29)
        ..lineTo(3, 29)
        ..cubicTo(57, -12, 17, -45, 0, -18),
      0xffd52854,
    );
    path(
      Path()
        ..moveTo(0, -18)
        ..cubicTo(-17, -45, -57, -12, -3, 29)
        ..lineTo(0, 29)
        ..quadraticBezierTo(-6, -4, 0, -18),
      0xffffe0ad,
    );
    path(
      Path()
        ..moveTo(0, -18)
        ..cubicTo(-16, -36, -27, -1, 0, 29)
        ..cubicTo(21, -5, 17, -33, 0, -18),
      0xffff835e,
    );
    path(
      Path()
        ..moveTo(0, -18)
        ..cubicTo(15, -38, 29, -3, 0, 29)
        ..quadraticBezierTo(7, -7, 0, -18),
      0xfff74852,
    );
    stroke(
      Path()
        ..moveTo(-23, -11)
        ..quadraticBezierTo(-21, -19, -14, -18),
      0xfffff3d4,
      2.5,
    );
    canvas.restore();
  }

  void _pine(double x, double base, double height, int color) {
    canvas.save();
    canvas.translate(x, base);
    canvas.scale(height / 40);
    box(-1, -34, 2, 35, color);
    for (final (y, r) in [
      (-40.0, 5.0),
      (-33.0, 7.5),
      (-25.0, 9.0),
      (-18.0, 10.0),
    ]) {
      path(
        Path()
          ..moveTo(0, y)
          ..lineTo(r, y + 13)
          ..quadraticBezierTo(0, y + 11, -r, y + 13)
          ..close(),
        color,
      );
    }
    canvas.restore();
  }

  void lake() {
    halo(63, 44, 45, 0xb6aafdfa);
    // A crescent above a glacial lake.
    path(
      Path()
        ..moveTo(76, 21)
        ..cubicTo(44, 13, 31, 55, 61, 67)
        ..quadraticBezierTo(83, 73, 92, 50)
        ..cubicTo(66, 61, 52, 30, 76, 21),
      0xfffff4be,
    );
    dot(83, 33, 1.7, 0xffffe7a3);
    dot(93, 27, .9, 0xffffffff);
    line(126, 10, 96, 36, 0x90dbfafd, 1.2);
    dot(96, 36, 1.7, 0xffdcfcff);
    cloud(34, 63, .67, 0x45e4ffff);
    cloud(95, 73, .45, 0x6db8e5ff);
    path(
      Path()
        ..moveTo(-120, 97)
        ..lineTo(-120, 73)
        ..lineTo(10, 56)
        ..lineTo(63, 94)
        ..lineTo(124, 53)
        ..lineTo(164, 81)
        ..lineTo(183, 98)
        ..close(),
      0xff457faf,
    );
    path(
      Path()
        ..moveTo(90, 76)
        ..lineTo(124, 53)
        ..lineTo(146, 68)
        ..lineTo(129, 61)
        ..lineTo(128, 69)
        ..lineTo(120, 63)
        ..lineTo(109, 71)
        ..lineTo(111, 66),
      0xffa7dbef,
    );
    _ridge(97, -22, -12, 0xff265490);
    _ridge(102, 24, 13, 0xff143d70);
    band(Rect.fromLTRB(-190, 99, 300, bottom), 99, 147, [
      0xff6ac9e2,
      0xff286699,
      0xff173861,
    ]);
    for (int i = 0; i < 19; i++) {
      final y = 100 + i * 1.8;
      final x = 63 + (random.nextDouble() - .5) * i * 2;
      final width = 3 + random.nextDouble() * (8 + i);
      line(
        x - width / 2,
        y,
        x + width / 2,
        y,
        i < 6 ? 0xffd5f4ef : 0x85c5f0ef,
        1.25,
      );
    }
    for (final (x, height) in [
      (-10.0, 90.0),
      (7.0, 86.0),
      (23.0, 61.0),
      (36.0, 39.0),
      (105.0, 30.0),
      (113.0, 49.0),
      (129.0, 69.0),
      (153.0, 88.0),
    ]) {
      _pine(x, 134, height, 0xff0b2b51);
    }
    _ridge(134, -24, 5, 0xff0b2348);
    _ridge(138, 22, 4, 0xff0b2348);
  }

  void garden() {
    halo(62, 59, 41, 0x91edffba);
    cloud(101, 38, .59, 0x4baff5c3);
    cloud(28, 24, .4, 0x4795e9d4);
    _ridge(91, 16, 8, 0xff4aa585);
    _ridge(105, -29, 4, 0xff217269);
    _ridge(112, 18, 6, 0xff0c574e);
    _ridge(126, -12, -4, 0xff07413d);
    for (final (x, y) in [
      (24.0, 46.0),
      (93.0, 69.0),
      (109.0, 57.0),
      (16.0, 64.0),
    ]) {
      dot(x, y, 2.3, 0x85dfffac);
      halo(x, y, 8, 0xa9e1ff72);
    }
    // A two-tone sprout, its stem growing out of the top of a stack of coins.
    stroke(
      Path()
        ..moveTo(62, 85)
        ..quadraticBezierTo(52, 63, 74, 42),
      0xff1c6753,
      4,
    );
    stroke(
      Path()
        ..moveTo(60, 68)
        ..lineTo(39, 48),
      0xff1c6753,
      3,
    );
    path(
      Path()
        ..moveTo(59, 63)
        ..quadraticBezierTo(56, 37, 23, 39)
        ..quadraticBezierTo(31, 67, 59, 63),
      0xffa4e664,
    );
    path(
      Path()
        ..moveTo(59, 63)
        ..lineTo(36, 46)
        ..quadraticBezierTo(56, 51, 59, 63),
      0xff59b453,
    );
    path(
      Path()
        ..moveTo(63, 52)
        ..quadraticBezierTo(57, 22, 103, 21)
        ..quadraticBezierTo(99, 54, 63, 52),
      0xffe3fa79,
    );
    path(
      Path()
        ..moveTo(63, 52)
        ..lineTo(91, 30)
        ..quadraticBezierTo(78, 51, 63, 52),
      0xff93d44b,
    );
    void coin(double x, double y) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, y), width: 48, height: 8),
          const Radius.circular(3),
        ),
        fill(0xffca6b31),
      );
      box(x - 21, y - 4, 33, 7, 0xffffad38);
      line(x - 21, y - 3, x + 21, y - 3, 0xffffe07c, 2);
      line(x - 16, y - 1, x - 16, y + 2, 0xffffe7a4, 2);
    }

    for (int i = 0; i < 5; i++) {
      coin(60 + (i % 2) * 2, 110 - i * 8);
    }
    coin(91, 115);
    coin(94, 107);
    _ridge(142, -18, 11, 0xff053537);
  }

  void morning() {
    dot(74, 62, 35, 0x32ffdcc3);
    dot(74, 62, 28, 0x58ffddaf);
    dot(74, 62, 22, 0xfffff0c7);
    cloud(95, 66, .66, 0x94ffb9a2);
    cloud(124, 71, .65, 0xa6ffcca5);
    cloud(36, 27, .45, 0x7794dceb);
    _ridge(87, -10, 7, 0xff806390);
    _ridge(97, 20, 12, 0xff505186);
    _ridge(108, -25, -21, 0xff263e73);
    gull(92, 25, .8);
    gull(107, 17, .48);
    gull(117, 31, .55);
    // Window sill, soft ivory mug and a wisp of steam.
    box(-200, 112, 500, bottom - 112, 0xff192d5b);
    box(-200, 112, 500, 7, 0xfff69874);
    box(-200, 119, 500, 3, 0xffab5870);
    canvas.drawOval(const Rect.fromLTWH(25, 110, 79, 8), fill(0xff854e70));
    stroke(
      Path()
        ..moveTo(72, 84)
        ..cubicTo(101, 75, 96, 103, 74, 102),
      0xffed9870,
      6,
    );
    path(
      Path()
        ..moveTo(25, 77)
        ..lineTo(78, 77)
        ..quadraticBezierTo(78, 106, 66, 113)
        ..lineTo(37, 113)
        ..quadraticBezierTo(25, 106, 25, 77),
      0xffffe0aa,
    );
    path(
      Path()
        ..moveTo(25, 77)
        ..lineTo(40, 77)
        ..quadraticBezierTo(39, 101, 51, 113)
        ..lineTo(37, 113)
        ..quadraticBezierTo(25, 106, 25, 77),
      0xfff18e6d,
    );
    canvas.drawOval(const Rect.fromLTWH(25, 72, 53, 10), fill(0xfffff2ce));
    canvas.drawOval(const Rect.fromLTWH(29, 75, 45, 6), fill(0xff7e4047));
    stroke(
      Path()
        ..moveTo(46, 68)
        ..cubicTo(29, 54, 57, 51, 39, 35),
      0xcaffffee,
      2.7,
    );
    stroke(
      Path()
        ..moveTo(54, 68)
        ..cubicTo(47, 62, 60, 56, 53, 50),
      0x9cffffe9,
      1.8,
    );
  }
}
