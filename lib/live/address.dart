import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

import '../l10n/messages.dart';
import '../styles/brand.dart';
import 'wire.dart';

/// Only the optional LAN launcher redirects this plain root to a guest session.
/// Build a new URI so neither the session flags nor any credentials are shared.
Uri? pairingAddress(Uri address) {
  if (!HttpPairWire.supports(address)) return null;
  return Uri(scheme: 'http', host: address.host, port: 56332, path: '/');
}

class PairAddress extends StatelessWidget {
  const PairAddress({super.key, required this.address});

  final Uri address;

  @override
  Widget build(BuildContext context) {
    final url = pairingAddress(address);
    if (url == null) return const SizedBox.shrink();
    return _AddressCard(key: ValueKey(url), address: url.toString());
  }
}

class _AddressCard extends StatefulWidget {
  const _AddressCard({super.key, required this.address});
  final String address;

  @override
  State<_AddressCard> createState() => _AddressCardState();
}

class _AddressCardState extends State<_AddressCard> {
  bool _expanded = false;
  // Compute the matrix only on demand, then reuse it across countdown ticks.
  late final _matrix = QrImage(
    QrCode.fromData(
      data: widget.address,
      errorCorrectLevel: QrErrorCorrectLevel.Q,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Semantics(
          expanded: _expanded,
          child: OutlinedButton.icon(
            key: const ValueKey('live-address-toggle'),
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(
              _expanded ? Icons.expand_less_rounded : Icons.qr_code_rounded,
            ),
            label: Text(
              _expanded
                  ? context.tr('إخفاء العنوان')
                  : context.tr('افتح على الموبايل'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        if (_expanded)
          Paper(
            padding: const EdgeInsets.all(14),
            child: Column(
              spacing: 10,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr(
                    'على نفس الواي فاي الخاص والموثوق، افتح كاميرا الموبايل وامسح الكود.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.6),
                ),
                Semantics(
                  container: true,
                  image: true,
                  label: context.tr('كود لفتح عنوان الكمبيوتر فقط'),
                  child: _AddressQr(matrix: _matrix),
                ),
                Text(
                  context.tr('أو اكتب العنوان ده في المتصفح'),
                  style: TextStyle(color: c.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.address,
                      key: const ValueKey('live-address-url'),
                      style: TextStyle(
                        color: c.primary,
                        fontFamily: 'Roboto',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Text(
                  context.tr(
                    'ده عنوان الصفحة بس. رمز الجولة هتكتبه لوحده بعد ما تفتحها.',
                  ),
                  style: TextStyle(height: 1.6, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

const _border = 4;

class _AddressQr extends StatelessWidget {
  const _AddressQr({required this.matrix});
  final QrImage matrix;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final count = matrix.moduleCount + 2 * _border;
      final ratio = MediaQuery.devicePixelRatioOf(context);
      final limit = math.min(constraints.maxWidth, 240.0);
      final pixels = (limit * ratio / count).floor();
      if (pixels < 1) return const SizedBox.shrink();
      return Center(
        child: RepaintBoundary(
          key: const ValueKey('live-address-image'),
          child: CustomPaint(
            size: Size.square(pixels * count / ratio),
            painter: _MatrixPainter(matrix),
          ),
        ),
      );
    },
  );
}

class _MatrixPainter extends CustomPainter {
  const _MatrixPainter(this.matrix);
  final QrImage matrix;

  @override
  void paint(Canvas canvas, Size size) {
    final count = matrix.moduleCount;
    final side = size.width / (count + 2 * _border);
    final paint = Paint()..isAntiAlias = false;
    canvas.drawRect(Offset.zero & size, paint..color = Colors.white);
    paint.color = Colors.black;
    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        if (!matrix.isDark(row, col)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            (col + _border) * side,
            (row + _border) * side,
            side,
            side,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MatrixPainter oldDelegate) =>
      matrix != oldDelegate.matrix;
}
