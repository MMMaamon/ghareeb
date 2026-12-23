import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/identity/expression.dart';
import 'package:ghareeb/impact/impact.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Assets are twelve individual cutouts, distinct even at 36 pixels',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final files = manifest.listAssets().where(
        (s) => s.startsWith('branding/gestures/'),
      );
      expect(Expression.values, hasLength(12));
      expect(
        files,
        unorderedEquals(Expression.values.map((face) => face.asset)),
      );
      expect(ImpactKind.values.map((k) => k.expression).toSet(), hasLength(5));
      final portraits = <List<int>>[];
      for (final face in Expression.values) {
        final data = await rootBundle.load(face.asset);
        expect(data.lengthInBytes, lessThan(26000));
        final codec = await ui.instantiateImageCodec(
          Uint8List.sublistView(data),
          targetWidth: 36,
        );
        final image = (await codec.getNextFrame()).image;
        try {
          expect(image.height, 36);
          final colors = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final pixels = [
            for (var i = 0; i < 36 * 36; i++) colors.getUint32(i * 4),
          ];
          final solid = pixels.where((x) => (x & 255) > 128).length;
          expect(solid, inInclusiveRange(410, 1000), reason: face.name);
          for (final corner in [0, 35, 1260, 1295]) {
            expect(pixels[corner] & 255, lessThan(12), reason: face.name);
          }
          for (final prior in portraits) {
            int different = 0;
            for (var i = 0; i < pixels.length; i++) {
              if (((prior[i] >> 24) - (pixels[i] >> 24)).abs() > 50) {
                different++;
              }
            }
            expect(different, greaterThan(100), reason: face.name);
          }
          portraits.add(pixels);
        } finally {
          image.dispose();
          codec.dispose();
        }
      }
    },
  );
  testWidgets(
    'The five gestures are different, stop after a single beat and respect reduced motion',
    (t) async {
      Widget view(Expression face, {bool active = false, bool quiet = false}) =>
          MediaQuery(
            data: MediaQueryData(disableAnimations: quiet),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Center(
                child: ExpressionFace(face, active: active, size: 44),
              ),
            ),
          );
      List<double> matrix() => t
          .widgetList<Transform>(
            find.descendant(
              of: find.byType(ExpressionFace),
              matching: find.byType(Transform),
            ),
          )
          .expand((w) => w.transform.storage)
          .toList();
      final frames = <String>{};
      for (final kind in ImpactKind.values) {
        final face = kind.expression;
        await t.pumpWidget(view(face));
        expect(matrix(), isEmpty);
        await t.pumpWidget(view(face, active: true));
        await t.pump(const Duration(milliseconds: 135));
        expect(matrix(), isNotEmpty);
        frames.add(matrix().toString());
        await t.pump(const Duration(seconds: 1));
        expect(matrix(), isEmpty);
        await t.pumpWidget(view(face, active: true));
        await t.pump(const Duration(milliseconds: 100));
        expect(matrix(), isEmpty);
        await t.pumpWidget(view(face, quiet: true));
        await t.pumpWidget(view(face, active: true, quiet: true));
        await t.pump(const Duration(milliseconds: 135));
        expect(matrix(), isEmpty);
      }
      expect(frames, hasLength(5));
      await t.pumpWidget(const SizedBox.shrink());
      expect(t.takeException(), isNull);
    },
  );
}
