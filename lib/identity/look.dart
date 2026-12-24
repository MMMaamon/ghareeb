import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A member's designed ghost. The four choices share one number with the
/// figure, which stays the remainder of eight, so every older place that reads
/// an avatar keeps finding the same figure. The server checks the same ranges.
///
/// Each part is drawn here. None of them hints at a name, face, country, faith
/// or team, and there is no way to add one from outside.
///
/// Above all, no part says whether a member is a man or a woman. That rules out
/// flowers, bows, lashes, jewellery, make-up, scarves, beards, ties and sports
/// caps, and a pink sky beside a pale blue one. Keep new parts to the same test.
@immutable
class Look {
  const Look({
    required this.figure,
    this.sky = 0,
    this.scene = 0,
    this.item = 0,
  });

  factory Look.of(int code) {
    if (code < 0 || code >= count) return Look(figure: code % figures);
    final rest = code ~/ figures;
    return Look(
      figure: code % figures,
      sky: rest % skies,
      scene: rest ~/ skies % scenes,
      item: rest ~/ (skies * scenes),
    );
  }

  static const figures = 8, skies = 13, scenes = 6, items = 8;
  static const count = figures * skies * scenes * items;

  final int figure;

  /// Zero keeps the sky that belongs to the figure.
  final int sky;

  /// Zero is an empty sky, and an empty hand for [item].
  final int scene, item;

  int get code => figure + figures * (sky + skies * (scene + scenes * item));

  /// Worn on top of the head, so the figure steps down to make room.
  bool get tall => item >= 3;

  /// The sky on screen, whether chosen or the figure's own.
  int get shownSky => sky == 0 ? figure : sky - 1;

  Look copyWith({int? figure, int? sky, int? scene, int? item}) => Look(
    figure: figure ?? this.figure,
    sky: sky ?? this.sky,
    scene: scene ?? this.scene,
    item: item ?? this.item,
  );

  @override
  bool operator ==(Object other) => other is Look && other.code == code;
  @override
  int get hashCode => code;

  // All figures stay white against evening skies. Keep the stored slot
  // order even when the on-screen grid is displayed right to left.
  static const colors = <(Color, Color)>[
    (Color(0xff8062c4), Color(0xff35215d)),
    (Color(0xff608ad2), Color(0xff253961)),
    (Color(0xff9c74b4), Color(0xff44285c)),
    (Color(0xffd4816c), Color(0xff74394e)),
    (Color(0xff53a5a4), Color(0xff154458)),
    (Color(0xff799b84), Color(0xff254745)),
    (Color(0xffa95f5f), Color(0xff51242b)),
    (Color(0xff7f81bb), Color(0xff292c53)),
    (Color(0xffc99457), Color(0xff6a3a35)),
    (Color(0xff4a5da3), Color(0xff131936)),
    (Color(0xff93a05b), Color(0xff38472f)),
    (Color(0xff8593a5), Color(0xff333d4c)),
  ];

  static const skyNames = [
    'بنفسجي',
    'أزرق',
    'برقوقي',
    'مرجاني',
    'فيروزي',
    'أخضر هادي',
    'نبيتي',
    'نيلي',
    'عسلي',
    'أزرق ليلي',
    'زيتوني',
    'رمادي',
  ];
  static const sceneNames = [
    'سما فاضية',
    'نجوم',
    'قمر',
    'سحاب',
    'مطر',
    'شبابيك منوّرة',
  ];
  static const itemNames = [
    'من غير حاجة',
    'نضارة',
    'سماعات',
    'طاقية صوف',
    'نبتة',
    'لمبة فكرة',
    'مركب ورق',
    'خوذة فضا',
  ];
}

/// Drawn on the round background, behind the figure.
class ScenePainter extends CustomPainter {
  const ScenePainter(this.scene);
  final int scene;

  static const _gold = Color(0xffffe1a6);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    switch (scene) {
      case 1:
        _stars(canvas);
      case 2:
        _moon(canvas);
      case 3:
        _clouds(canvas);
      case 4:
        _rain(canvas);
      case 5:
        _windows(canvas);
    }
    canvas.restore();
  }

  void _stars(Canvas canvas) {
    void star(double x, double y, double r, double alpha) {
      final path = Path();
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4 - math.pi / 2;
        final d = i.isEven ? r : r * .3;
        final p = Offset(x + d * math.cos(a), y + d * math.sin(a));
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path..close(),
        Paint()..color = _gold.withValues(alpha: alpha),
      );
    }

    star(17, 34, 6.5, 1);
    star(83, 27, 7.5, 1);
    star(88, 58, 4.5, .85);
    star(12, 62, 4, .8);
    star(31, 13, 4, .85);
    star(66, 10, 3.6, .8);
  }

  void _moon(Canvas canvas) {
    // Always full. A crescent would say more than the sky should.
    const center = Offset(76, 26);
    canvas.drawCircle(
      center,
      25,
      Paint()
        ..shader = RadialGradient(
          colors: [_gold.withValues(alpha: .5), _gold.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: 25)),
    );
    canvas.drawCircle(
      center,
      15,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.35, -.4),
          colors: [Color(0xfffff6dd), Color(0xfff1cf8f)],
        ).createShader(Rect.fromCircle(center: center, radius: 15)),
    );
    final mark = Paint()..color = const Color(0xffdcb676);
    canvas.drawCircle(const Offset(80.5, 22), 2.8, mark);
    canvas.drawCircle(const Offset(73, 32), 2, mark);
    canvas.drawCircle(const Offset(82, 31), 1.5, mark);
  }

  void _clouds(Canvas canvas) {
    void cloud(double x, double y, double k, double alpha) {
      final path = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, 32 * k, 10 * k),
            Radius.circular(5 * k),
          ),
        )
        ..addOval(Rect.fromLTWH(x + 5 * k, y - 7 * k, 14 * k, 14 * k))
        ..addOval(Rect.fromLTWH(x + 14 * k, y - 4.5 * k, 12 * k, 12 * k));
      canvas.drawPath(
        path,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }

    cloud(3, 28, 1, .5);
    cloud(66, 20, 1.05, .56);
    cloud(-6, 66, 1.05, .36);
    cloud(74, 60, 1, .4);
  }

  void _rain(Canvas canvas) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: .62)
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round;
    for (final (x, y, l) in const [
      (12.0, 30.0, 11.0),
      (25.0, 10.0, 10.0),
      (43.0, 3.0, 7.0),
      (62.0, 5.0, 8.0),
      (77.0, 16.0, 12.0),
      (90.0, 36.0, 12.0),
      (6.0, 56.0, 10.0),
      (19.0, 74.0, 10.0),
      (83.0, 62.0, 11.0),
      (94.0, 60.0, 8.0),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x - l * .28, y + l), line);
    }
  }

  void _windows(Canvas canvas) {
    final wall = Paint()..color = Colors.black.withValues(alpha: .34);
    final glow = Paint()..color = _gold;
    void house(double x, double y, double w) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, 100 - y), wall);
    house(0, 44, 17);
    house(17, 58, 16);
    house(68, 54, 15);
    house(83, 36, 17);
    for (final (x, y) in const [
      (4.0, 51.0),
      (10.0, 61.0),
      (4.0, 71.0),
      (22.0, 66.0),
      (73.0, 62.0),
      (88.0, 44.0),
      (94.0, 54.0),
      (88.0, 64.0),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 4, 5.4),
          const Radius.circular(.8),
        ),
        glow,
      );
    }
  }

  @override
  bool shouldRepaint(ScenePainter old) => old.scene != scene;
}

/// Where each figure's head and eyes sit, on a drawing 300 units wide.
typedef _Head = ({
  Offset center,
  double halfWidth,
  double height,
  double tilt,
  Offset left,
  Offset right,
});

/// Drawn on the figure itself and shaded like it: soft light from above left.
class ItemPainter extends CustomPainter {
  const ItemPainter(this.item, this.figure);
  final int item, figure;

  static const List<_Head> _heads = [
    (
      center: Offset(158, 95),
      halfWidth: 97,
      height: 89,
      tilt: -.07,
      left: Offset(148, 73),
      right: Offset(215, 64),
    ),
    (
      center: Offset(190, 90),
      halfWidth: 70,
      height: 68,
      tilt: -.12,
      left: Offset(181, 80),
      right: Offset(232, 69),
    ),
    (
      center: Offset(149, 108),
      halfWidth: 88,
      height: 83,
      tilt: 0,
      left: Offset(124, 98),
      right: Offset(183, 97),
    ),
    (
      center: Offset(150, 85),
      halfWidth: 68,
      height: 68,
      tilt: -.38,
      left: Offset(131, 88),
      right: Offset(181, 67),
    ),
    (
      center: Offset(166, 78),
      halfWidth: 70,
      height: 73,
      tilt: .24,
      left: Offset(162, 52),
      right: Offset(205, 70),
    ),
    (
      center: Offset(152, 108),
      halfWidth: 66,
      height: 71,
      tilt: 0,
      left: Offset(122, 98),
      right: Offset(185, 98),
    ),
    (
      center: Offset(128, 98),
      halfWidth: 77,
      height: 80,
      tilt: -.1,
      left: Offset(111, 82),
      right: Offset(166, 74),
    ),
    (
      center: Offset(152, 118),
      halfWidth: 78,
      height: 70,
      tilt: -.03,
      left: Offset(137, 98),
      right: Offset(192, 92),
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (item <= 0 || item >= Look.items) return;
    final head = _heads[figure % _heads.length];
    canvas.save();
    canvas.scale(size.width / 300, size.height / 300);
    if (item == 1) {
      _glasses(canvas, head);
    } else {
      // One unit is half the head. The crown sits at the origin.
      canvas.translate(head.center.dx, head.center.dy);
      canvas.rotate(head.tilt);
      final k = head.halfWidth;
      switch (item) {
        case 2:
          canvas.scale(k, k);
          _headphones(canvas, head.height / k);
        case 3:
          canvas.scale(k, k);
          _beanie(canvas, head.height / k);
        case 7:
          canvas.scale(k, k);
          _helmet(canvas, head.height / k);
        default:
          canvas.translate(0, -head.height);
          canvas.scale(k, k);
          if (item == 4) _sprout(canvas);
          if (item == 5) _bulb(canvas);
          if (item == 6) _boat(canvas);
      }
    }
    canvas.restore();
  }

  static Paint _shade(Rect box, Color light, Color dark) => Paint()
    ..shader = LinearGradient(
      begin: const Alignment(-.5, -1),
      end: const Alignment(.5, 1),
      colors: [light, dark],
    ).createShader(box);

  static void _contact(Canvas canvas, Rect box, [double alpha = .26]) =>
      canvas.drawOval(
        box,
        Paint()
          ..color = const Color(0xff4c3f73).withValues(alpha: alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, box.height * .3),
      );

  void _glasses(Canvas canvas, _Head head) {
    final span = head.right - head.left;
    canvas.save();
    canvas.translate(
      (head.left.dx + head.right.dx) / 2,
      (head.left.dy + head.right.dy) / 2,
    );
    canvas.rotate(math.atan2(span.dy, span.dx));
    final gap = span.distance / 2;
    final ring = Rect.fromCenter(
      center: Offset.zero,
      width: gap * 1.86,
      height: math.max(gap * 2.1, 57),
    );
    final edge = Paint()
      ..color = const Color(0xffd9803f)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 8.5;
    final soft = Paint()
      ..color = const Color(0xff4c3f73).withValues(alpha: .3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    for (final x in [-gap, gap]) {
      final lens = ring.shift(Offset(x, 0));
      canvas.drawOval(lens.shift(const Offset(1.5, 4)), soft);
      canvas.drawOval(
        lens,
        Paint()..color = const Color(0xffffffff).withValues(alpha: .16),
      );
      canvas.drawOval(
        lens,
        edge
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xffffb463), Color(0xffb95a2c)],
          ).createShader(lens),
      );
      canvas.drawArc(
        lens.deflate(9),
        math.pi * 1.1,
        math.pi * .3,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: .85)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4,
      );
    }
    canvas.restore();
  }

  void _headphones(Canvas canvas, double top) {
    final arc = Rect.fromLTRB(-1.0, -top - .06, 1.0, top * .95);
    final band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt
      ..strokeWidth = .15;
    canvas.drawArc(
      arc.shift(const Offset(.02, .07)),
      math.pi * 1.02,
      math.pi * .96,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .15
        ..color = const Color(0xff4c3f73).withValues(alpha: .3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .05),
    );
    canvas.drawArc(
      arc,
      math.pi * 1.02,
      math.pi * .96,
      false,
      band
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff4fc0b5), Color(0xff1d7f80)],
        ).createShader(arc),
    );
    for (final side in [-1.0, 1.0]) {
      final cup = Rect.fromCenter(
        center: Offset(side * .98, .06),
        width: .38,
        height: .68,
      );
      _contact(canvas, cup.shift(const Offset(.03, .06)));
      canvas.drawRRect(
        RRect.fromRectAndRadius(cup, const Radius.circular(.19)),
        _shade(cup, const Color(0xff59cdc1), const Color(0xff17686c)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          cup.deflate(.075).shift(const Offset(-.02, -.03)),
          const Radius.circular(.12),
        ),
        Paint()..color = Colors.white.withValues(alpha: .2),
      );
    }
  }

  void _beanie(Canvas canvas, double top) {
    final y1 = -top + .17, y0 = y1 - .66;
    final dome = Rect.fromLTRB(-.9, y0, .9, y1 + (y1 - y0));
    _contact(canvas, Rect.fromLTRB(-.84, y1 - .04, .86, y1 + .22));
    canvas.drawPath(
      Path()
        ..moveTo(-.88, y1)
        ..cubicTo(-.9, y0 + .12, -.5, y0, 0, y0)
        ..cubicTo(.5, y0, .9, y0 + .12, .88, y1)
        ..close(),
      _shade(dome, const Color(0xfff6c65b), const Color(0xffb1701f)),
    );
    final rib = Paint()
      ..color = const Color(0xff7a4a10).withValues(alpha: .28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .035;
    for (final x in [-.52, -.2, .2, .52]) {
      canvas.drawPath(
        Path()
          ..moveTo(x * .3, y0 + .03)
          ..quadraticBezierTo(x * 1.1, (y0 + y1) / 2, x * 1.22, y1),
        rib,
      );
    }
    final cuff = Rect.fromLTRB(-.96, y1 - .15, .96, y1 + .13);
    canvas.drawRRect(
      RRect.fromRectAndRadius(cuff, const Radius.circular(.13)),
      _shade(cuff, const Color(0xfffff4dc), const Color(0xffd9b98a)),
    );
    final ball = Rect.fromCircle(center: Offset(.02, y0 - .06), radius: .19);
    canvas.drawOval(
      ball,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.5),
          colors: [Color(0xfffff8ea), Color(0xffd9b98a)],
        ).createShader(ball),
    );
  }

  /// A clear dome over the whole head, with the face in plain sight.
  void _helmet(Canvas canvas, double top) {
    final ball = Rect.fromLTRB(-1.17, -top - .24, 1.17, 1.04);
    canvas.drawOval(
      ball,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.45),
          radius: .62,
          colors: [Color(0x10ffffff), Color(0x24cfe6ff), Color(0x6e9fc8f5)],
          stops: [0, .72, 1],
        ).createShader(ball),
    );
    canvas.drawOval(
      ball,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .05
        ..color = const Color(0xffe4f1ff).withValues(alpha: .85),
    );
    final shine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .1
      ..color = Colors.white.withValues(alpha: .9);
    canvas.drawArc(ball.deflate(.17), 3.55, .55, false, shine);
    canvas.drawArc(ball.deflate(.17), 4.3, .08, false, shine);
    final ring = Rect.fromLTRB(-.8, .8, .8, 1.14);
    _contact(canvas, ring.shift(const Offset(0, .08)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(ring, const Radius.circular(.17)),
      _shade(ring, const Color(0xffdfe5ee), const Color(0xff7f8a9f)),
    );
    canvas.drawCircle(
      Offset(.52, ring.center.dy),
      .075,
      Paint()..color = const Color(0xffffb347),
    );
  }

  void _sprout(Canvas canvas) {
    _contact(canvas, const Rect.fromLTRB(-.16, -.03, .2, .11));
    canvas.drawPath(
      Path()
        ..moveTo(0, .05)
        ..quadraticBezierTo(-.05, -.16, .02, -.34),
      Paint()
        ..color = const Color(0xff3e8a4e)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = .1,
    );
    void leaf(double side, double size) {
      canvas.save();
      canvas.translate(.02, -.32);
      canvas.scale(side * size, size);
      final path = Path()
        ..moveTo(0, 0)
        ..cubicTo(.1, -.42, .52, -.5, .74, -.36)
        ..cubicTo(.68, -.06, .32, .1, 0, 0)
        ..close();
      final box = path.getBounds();
      canvas.drawPath(
        path,
        _shade(box, const Color(0xffa6e08a), const Color(0xff3b9459)),
      );
      canvas.drawPath(
        Path()
          ..moveTo(.05, -.03)
          ..quadraticBezierTo(.3, -.2, .58, -.31),
        Paint()
          ..color = const Color(0xff2f7a49).withValues(alpha: .55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .035,
      );
      canvas.restore();
    }

    leaf(-1, .82);
    leaf(1, 1);
  }

  /// An idea, lit above the head.
  void _bulb(Canvas canvas) {
    canvas.scale(.82, .82);
    canvas.translate(0, -.42);
    const center = Offset(0, -.02);
    canvas.drawCircle(
      center,
      .62,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xffffe9a3).withValues(alpha: .75),
            const Color(0xffffe9a3).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: .62)),
    );
    final glass = Path()
      ..moveTo(-.13, .25)
      ..cubicTo(-.13, .14, -.32, .08, -.32, -.12)
      ..cubicTo(-.32, -.32, -.17, -.44, 0, -.44)
      ..cubicTo(.17, -.44, .32, -.32, .32, -.12)
      ..cubicTo(.32, .08, .13, .14, .13, .25)
      ..close();
    canvas.drawPath(
      glass,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.35),
          colors: [Color(0xfffffbe4), Color(0xffffcf4d)],
        ).createShader(glass.getBounds()),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-.1, .08)
        ..lineTo(-.05, -.08)
        ..lineTo(0, .02)
        ..lineTo(.05, -.08)
        ..lineTo(.1, .08),
      Paint()
        ..color = const Color(0xffc07a16)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = .04,
    );
    const base = Rect.fromLTRB(-.14, .25, .14, .42);
    canvas.drawRRect(
      RRect.fromRectAndRadius(base, const Radius.circular(.06)),
      _shade(base, const Color(0xffc9d0dc), const Color(0xff737d90)),
    );
    canvas.drawLine(
      const Offset(-.13, .33),
      const Offset(.13, .33),
      Paint()
        ..color = const Color(0xff555e70)
        ..strokeWidth = .025,
    );
  }

  void _boat(Canvas canvas) {
    canvas.translate(0, .06);
    canvas.scale(1.12, 1.12);
    _contact(canvas, const Rect.fromLTRB(-.66, -.02, .7, .2));
    const box = Rect.fromLTRB(-.8, -.66, .8, .14);
    canvas.drawPath(
      Path()
        ..moveTo(0, -.68)
        ..lineTo(.42, -.12)
        ..lineTo(-.42, -.12)
        ..close(),
      _shade(box, const Color(0xfff1f8ff), const Color(0xff9cc4e6)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, -.68)
        ..lineTo(.42, -.12)
        ..lineTo(0, -.12)
        ..close(),
      Paint()..color = const Color(0xff3c6f9f).withValues(alpha: .26),
    );
    final hull = Path()
      ..moveTo(-.92, -.24)
      ..quadraticBezierTo(0, -.1, .92, -.24)
      ..lineTo(.56, .13)
      ..quadraticBezierTo(0, .02, -.56, .13)
      ..close();
    canvas.drawPath(
      hull,
      _shade(
        hull.getBounds(),
        const Color(0xffd8ecff),
        const Color(0xff5f97c9),
      ),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, -.17)
        ..quadraticBezierTo(.5, -.17, .92, -.24)
        ..lineTo(.56, .13)
        ..quadraticBezierTo(.3, .06, 0, .075)
        ..close(),
      Paint()..color = const Color(0xff2f5f90).withValues(alpha: .22),
    );
  }

  @override
  bool shouldRepaint(ItemPainter old) =>
      old.item != item || old.figure != figure;
}
