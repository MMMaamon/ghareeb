import 'package:flutter/material.dart';

import '../l10n/messages.dart';

class GhareebMark extends StatelessWidget {
  const GhareebMark({super.key, this.width = 40});
  final double width;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(width), painter: const _MarkPainter());
}

/// The launcher artwork from branding/ghareeb.svg, drawn at the target scale.
class _MarkPainter extends CustomPainter {
  const _MarkPainter();
  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 104);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 104, 104),
        const Radius.circular(32),
      ),
      Paint()..color = const Color(0xff33245d),
    );
    canvas.drawPath(
      Path()
        ..moveTo(49, 23)
        ..cubicTo(65, 23, 76, 35, 76, 50)
        ..lineTo(76, 72)
        ..cubicTo(76, 79, 72, 83, 66, 83)
        ..cubicTo(59, 83, 57, 77, 52, 77)
        ..cubicTo(47, 77, 45, 83, 38, 83)
        ..cubicTo(32, 83, 30, 77, 25, 77)
        ..cubicTo(21, 77, 19, 79, 16, 78)
        ..cubicTo(13, 77, 13, 74, 15, 71)
        ..cubicTo(20, 63, 22, 58, 22, 50)
        ..cubicTo(22, 35, 34, 23, 49, 23)
        ..close(),
      Paint()..color = const Color(0xffFFFEFC),
    );
    canvas.drawPath(
      Path()
        ..moveTo(41, 43)
        ..cubicTo(46.5, 43, 46.5, 55, 41, 55)
        ..cubicTo(35.5, 55, 35.5, 43, 41, 43)
        ..close()
        ..moveTo(62, 43)
        ..cubicTo(67.5, 43, 67.5, 55, 62, 55)
        ..cubicTo(56.5, 55, 56.5, 43, 62, 43)
        ..close(),
      Paint()..color = const Color(0xff33245D),
    );
    canvas.drawPath(
      Path()
        ..moveTo(81, 14)
        ..cubicTo(83, 14, 83, 20, 85.5, 22.5)
        ..cubicTo(88, 25, 93, 25, 93, 27)
        ..cubicTo(93, 29, 88, 29, 85.5, 31.5)
        ..cubicTo(83, 34, 83, 40, 81, 40)
        ..cubicTo(79, 40, 79, 34, 76.5, 31.5)
        ..cubicTo(74, 29, 69, 29, 69, 27)
        ..cubicTo(69, 25, 74, 25, 76.5, 22.5)
        ..cubicTo(79, 20, 79, 14, 81, 14)
        ..close(),
      Paint()..color = const Color(0xffFFB384),
    );
    canvas.restore();
  }
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.light = false});
  final bool light;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const GhareebMark(width: 40),
      const SizedBox(width: 10),
      Text(
        context.tr('غريب'),
        style: TextStyle(
          fontSize: 26,
          height: 1.45,
          fontWeight: FontWeight.bold,
          color: light ? Colors.white : Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ],
  );
}

void notice(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
    );
}

class Paper extends StatelessWidget {
  const Paper({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: color != null || c.brightness == Brightness.dark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x04131a45),
                  offset: Offset(0, 2),
                  blurRadius: 9,
                ),
              ],
        border: Border.all(color: c.outlineVariant),
      ),
      padding: padding,
      child: child,
    );
  }
}
