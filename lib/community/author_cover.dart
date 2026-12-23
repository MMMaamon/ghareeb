part of 'author.dart';

class _Header extends StatelessWidget {
  const _Header(this.author);
  final Member author;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final big = MediaQuery.textScalerOf(context).scale(16) > 23;
        final size = box.maxWidth < 355 ? 48.0 : 56.0;
        final height = (box.maxWidth * .17).clamp(58.0, 85.0).toDouble();
        final picture = DecoratedBox(
          key: const ValueKey('author-portrait'),
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: PersonaAvatar(index: author.avatar, size: size),
          ),
        );
        final identity = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                author.name,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  height: 1.45,
                  fontSize: 18,
                  color: c.onSurface,
                ),
              ),
            ),
            Text(
              context.tr('شخصية تجريبية'),
              style: TextStyle(
                color: c.onSurfaceVariant,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        );
        return Stack(
          children: [
            SizedBox(
              key: const ValueKey('author-cover'),
              height: height,
              width: double.infinity,
              child: ClipRect(
                child: CustomPaint(painter: _Panorama(author.avatar)),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, height - size * .45, 16, 8),
              child: big
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [picture, identity],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        picture,
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(top: size * .45 + 8),
                            child: identity,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// A landscape drawn solely from the public portrait index.
class _Panorama extends CustomPainter {
  const _Panorama(this.avatar);
  final int avatar;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final (sky, middle, light, ink) = const [
      (0xff332373, 0xffa882d7, 0xffffba95, 0xff271948),
      (0xff563585, 0xffef7595, 0xffffcd7d, 0xff382053),
      (0xff195897, 0xff39badd, 0xfff8f9b5, 0xff123761),
      (0xff195a65, 0xff4cc8a1, 0xffffdf88, 0xff0b393e),
    ][avatar % 4];
    final bounds = Offset.zero & size;
    final brush = Paint();
    canvas.drawRect(
      bounds,
      brush
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(sky), Color(middle), Color(light), Color(middle)],
          stops: const [0, .4, .67, 1],
        ).createShader(bounds),
    );
    brush.shader = null;
    final sun = Offset(w * .29, h * .51);
    for (final (r, color) in const [
      (.38, 0x17fff4bd),
      (.27, 0x2effe9ae),
      (.165, 0xffffefbf),
    ]) {
      canvas.drawCircle(sun, h * r, brush..color = Color(color));
    }
    for (var i = 0; i < 28; i++) {
      canvas.drawCircle(
        Offset(
          w * ((i * 37 + avatar) % 97) / 97,
          h * ((i * i * 19 + 5) % 53) / 142,
        ),
        i % 5 == 0 ? 1.15 : .65,
        brush..color = const Color(0xbaffffe5),
      );
    }
    for (final (i, depth) in [0.34, 0.61, 0.91].indexed) {
      final base = h * (.74 + i * .11);
      final ridge = Path()
        ..moveTo(0, base)
        ..lineTo(0, h * (.40 + i * .21))
        ..quadraticBezierTo(.12 * w, base - h * .19, .31 * w, base - h * .055)
        ..cubicTo(
          .45 * w,
          base - h * .23,
          .53 * w,
          base - h * .11,
          .65 * w,
          base - h * .28,
        )
        ..quadraticBezierTo(
          .80 * w,
          h * (.20 + i * .21),
          w,
          h * (.42 + i * .10),
        )
        ..lineTo(w, base)
        ..close();
      canvas.drawPath(
        ridge,
        brush..color = Color.lerp(Color(middle), Color(ink), depth)!,
      );
    }
    // The river reflects the sunset between the banks.
    canvas.drawPath(
      Path()
        ..moveTo(.24 * w, .74 * h)
        ..cubicTo(.58 * w, .73 * h, .56 * w, .84 * h, .38 * w, .88 * h)
        ..quadraticBezierTo(.27 * w, .91 * h, .59 * w, h)
        ..lineTo(.25 * w, h)
        ..cubicTo(.08 * w, .83 * h, .72 * w, .83 * h, .24 * w, .74 * h)
        ..close(),
      brush..color = Color(light),
    );
    for (final (x, y, k) in const [
      (.5, .35, 1.0),
      (.57, .26, .68),
      (.62, .38, .51),
    ]) {
      canvas.save();
      canvas.translate(x * w, y * h);
      canvas.scale(k);
      canvas.drawPath(
        Path()
          ..moveTo(-12, -4)
          ..quadraticBezierTo(-5, -4, 0, 0)
          ..quadraticBezierTo(3, -6, 11, -6)
          ..quadraticBezierTo(4, -4, 0, 4)
          ..quadraticBezierTo(-4, -2, -12, -4),
        brush..color = Color(ink),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Panorama oldDelegate) => avatar != oldDelegate.avatar;
}
