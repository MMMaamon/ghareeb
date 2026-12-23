import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/identity/character_line.dart';
import 'package:ghareeb/identity/display_alias.dart';

import 'review_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  test(
    'All characters are transparent cutouts with unique silhouettes',
    () async {
      final shapes = <Set<int>>[];
      for (final i in neutralAliases.asMap().keys) {
        final path = PersonaAvatar.characterAsset(i);
        final data = await rootBundle.load(path);
        expect(data.lengthInBytes, lessThan(36000));
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          targetWidth: 40,
        );
        try {
          final image = (await codec.getNextFrame()).image;
          try {
            final rgba = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            expect(image.height, 40);
            final mask = <int>{
              for (int j = 0; j < 1600; j++)
                if (rgba.getUint8(j * 4 + 3) > 127) j,
            };
            expect(mask.length, inInclusiveRange(500, 1290), reason: path);
            for (final corner in [0, 39, 1560, 1599]) {
              expect(mask.contains(corner), isFalse, reason: path);
            }
            for (final other in shapes) {
              final overlap =
                  mask.intersection(other).length / mask.union(other).length;
              expect(overlap, lessThan(.91), reason: path);
            }
            shapes.add(mask);
          } finally {
            image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
    },
  );

  testWidgets(
    'All eight guest drawings keep the full entry button on a 390px screen',
    (t) async {
      const screen = Size(390, 844);
      await mountReview(t, screen, 1, false);
      final enter = find.byKey(const ValueKey('enter'));
      for (final (i, alias) in neutralAliases.indexed) {
        final choice = find.byKey(ValueKey('face-$i'));
        expect(choice.hitTestable(), findsOneWidget);
        await t.tap(choice);
        await t.pumpAndSettle();
        expect(
          t.widget<Text>(find.byKey(const ValueKey('selected-alias'))).data,
          alias,
        );
        expect(find.text(CharacterLine.examples[i]), findsOneWidget);
        expect(enter.hitTestable(), findsOneWidget);
        expect(
          t.getBottomRight(enter).dy,
          lessThanOrEqualTo(screen.height),
          reason: alias,
        );
        expect(t.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'A change of drawing updates the large sample immediately with motion disabled',
    (t) async {
      for (final (i, name) in neutralAliases.indexed) {
        await t.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                disableAnimations: true,
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Material(
                  child: Center(
                    child: SizedBox(
                      width: 272,
                      child: CharacterLine(index: i, showAlias: true),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pump();
        final current = find.byKey(ValueKey('character-preview-$i'));
        expect(current, findsOneWidget);
        expect(t.getSize(current).width, greaterThanOrEqualTo(70));
        expect(t.widget<CharacterPose>(current).index, i);
        expect(find.byType(CharacterPose), findsOneWidget);
        expect(find.text(name), findsOneWidget);
        expect(find.text(CharacterLine.examples[i]), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Each portrait stays legible in a reply, an inbox and a profile',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(800, 420);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const SizedBox.shrink());
      final context = t.element(find.byType(SizedBox));
      await t.runAsync(() async {
        for (final i in neutralAliases.asMap().keys) {
          if (context.mounted) {
            await precacheImage(
              AssetImage(PersonaAvatar.characterAsset(i)),
              context,
            );
          }
        }
      });
      const sizes = [22.0, 28.0, 34.0, 48.0, 70.0, 90.0];
      for (final dark in [false, true]) {
        await t.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: const ValueKey('review-screen'),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: ColoredBox(
                  color: dark
                      ? const Color(0xff121220)
                      : const Color(0xfff9f8fc),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final size in sizes)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            for (final i in neutralAliases.asMap().keys)
                              PersonaAvatar(index: i, size: size),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(
          find.byType(Image),
          findsNWidgets(neutralAliases.length * sizes.length),
        );
        expect(t.takeException(), isNull);
        await saveReview(t, 'characters77-${dark ? "dark" : "light"}');
      }
    },
  );
}
