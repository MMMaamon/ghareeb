import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import '../mobile/render_mode.dart';

/// A locally drawn illustration remains visible until the first decoded
/// frame, or when a browser can't decode the decorative asset.
class EveningArt extends StatelessWidget {
  const EveningArt(
    this.asset, {
    super.key,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.plane = false,
  });
  final String asset;
  final BoxFit fit;
  final Alignment alignment;
  final bool plane;

  Widget _placeholder() {
    const drawing = CustomPaint(painter: EveningSky(landscape: true));
    if (!plane) return drawing;
    return Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: .37,
        heightFactor: 1,
        child: const DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0x00210751), Color(0xff210751)],
              stops: [.48, 1],
            ),
          ),
          child: drawing,
        ),
      ),
    );
  }

  // The two bundled photos can be invisible as CanvasKit textures when
  // WebGL is unavailable. Decode them as native image elements on web.
  // A data URL also works in our offline file with connect-src 'none'.
  static final _photos = <String, Future<String>>{};

  static Future<String> _localPhoto(String asset) async {
    final data = await rootBundle.load(asset);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  }

  @override
  Widget build(BuildContext context) {
    if (liteMode) return _placeholder();
    Widget frameBuilder(
      BuildContext context,
      Widget child,
      int? frame,
      bool synchronous,
    ) => frame == null ? _placeholder() : child;

    if (kIsWeb) {
      return FutureBuilder<String>(
        future: _photos.putIfAbsent(asset, () => _localPhoto(asset)),
        builder: (_, snapshot) {
          final uri = snapshot.data;
          if (uri == null) return _placeholder();
          return IgnorePointer(
            child: Image.network(
              uri,
              webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
              fit: fit,
              alignment: alignment,
              excludeFromSemantics: true,
              frameBuilder: frameBuilder,
              errorBuilder: (_, error, stack) => _placeholder(),
            ),
          );
        },
      );
    }
    return Image.asset(
      asset,
      fit: fit,
      alignment: alignment,
      excludeFromSemantics: true,
      frameBuilder: frameBuilder,
      errorBuilder: (_, error, stack) => _placeholder(),
    );
  }
}

/// The paper plane echoes the welcome scene. The moon and plane stay at
/// either side of the portrait even on a wide profile.
class EveningSky extends CustomPainter {
  const EveningSky({this.landscape = false});
  final bool landscape;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width, h = size.height;
    final fill = Paint();
    canvas.save();
    canvas.clipRRect(
      (landscape
              ? BorderRadius.zero
              : const BorderRadius.vertical(top: Radius.circular(21)))
          .toRRect(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xff25105a), Color(0xff55409f), Color(0xffab6fbb)],
        ).createShader(rect),
    );
    for (final star in const [
      (0.08, .24),
      (.26, .47),
      (.34, .2),
      (.41, .36),
      (.55, .18),
      (.64, .56),
      (.7, .28),
      (.88, .63),
      (.94, .21),
    ]) {
      canvas.drawCircle(
        Offset(w * star.$1, h * star.$2),
        1,
        fill..color = const Color(0xb2fff3d9),
      );
    }
    final moon = Offset(
      landscape ? .11 * w : .17 * w,
      landscape ? .3 * h : .39 * h,
    );
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: moon, radius: 10)),
        Path()..addOval(
          Rect.fromCircle(center: moon + const Offset(4, -4), radius: 10),
        ),
      ),
      fill..color = const Color(0xffffd3a7),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .83)
        ..cubicTo(.19 * w, h * .45, .31 * w, h, .52 * w, h * .77)
        ..cubicTo(.71 * w, h * .56, .88 * w, h, w, h * .63)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      fill..color = const Color(0xff513684),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .78)
        ..cubicTo(.23 * w, h * 1.12, .38 * w, h * .58, .58 * w, h * .85)
        ..quadraticBezierTo(.8 * w, h, w, h * .76)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      fill..color = const Color(0xff302063),
    );
    canvas.translate(
      landscape ? .46 * w : .81 * w,
      landscape ? .56 * h : .38 * h,
    );
    if (landscape) canvas.scale((w / 165).clamp(1.0, 3.6));
    canvas.drawPath(
      Path()
        ..moveTo(-10, 5)
        ..cubicTo(-23, 16, -32, -4, -49, 10),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x99ffdcbe),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-16, -2)
        ..lineTo(15, -11)
        ..lineTo(3, 12)
        ..lineTo(-4, 4)
        ..close(),
      fill..color = const Color(0xffffcfa4),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-6, 3)
        ..lineTo(15, -11)
        ..lineTo(-2, 5)
        ..lineTo(-6, 11)
        ..close(),
      fill..color = const Color(0xffff8d79),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(EveningSky oldDelegate) =>
      oldDelegate.landscape != landscape;
}
