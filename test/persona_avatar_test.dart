import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/identity/character_line.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ghareeb/identity/display_alias.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  test('Each saved index has its own decodable local character', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final files = manifest.listAssets().where(
      (path) => path.startsWith('branding/characters/'),
    );
    expect(files, hasLength(neutralAliases.length));
    final portraits = <String>{};
    for (final (id, _) in neutralAliases.indexed) {
      final name = PersonaAvatar.characterAsset(id);
      expect(files, contains(name));
      final bytes = await rootBundle.load(name);
      final encoded = bytes.buffer.asUint8List(
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
      expect(portraits.add(base64Encode(encoded)), isTrue, reason: name);
      final codec = await ui.instantiateImageCodec(encoded);
      try {
        final frame = await codec.getNextFrame();
        try {
          expect(frame.image.width, greaterThanOrEqualTo(220));
          expect(frame.image.height, greaterThanOrEqualTo(220));
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    }
  });

  testWidgets('Every character selection shows the matching alias in RTL', (
    t,
  ) async {
    await mountReview(t, const Size(390, 844), 1, false);
    final choices = find.byType(PersonaAvatar);
    expect(choices, findsNWidgets(8));
    for (final (id, alias) in neutralAliases.indexed) {
      final tile = key('face-$id');
      final image = find.descendant(of: tile, matching: find.byType(Image));
      expect(
        t.widget<Image>(image).image,
        AssetImage('branding/characters/face-$id.webp'),
      );
      expect(t.widget<Image>(image).excludeFromSemantics, isTrue);
      await press(t, tile);
      expect(t.widget<Text>(key('selected-alias')).data, alias);
      expect(t.getSemantics(tile).label, alias);
      expect(
        t.widget<Text>(key('character-line')).data,
        CharacterLine.examples[id],
      );
      expect(
        t.getSemantics(key('character-sample')).label,
        contains(CharacterLine.examples[id]),
      );
      expect(
        find.descendant(of: tile, matching: find.byIcon(Icons.check_rounded)),
        findsOneWidget,
      );
      expect(choices, findsNWidgets(8));
    }
    expect(t.takeException(), isNull);
  });

  test(
    'All example lines have translations and preserve the saved ordering',
    () async {
      expect(CharacterLine.examples, hasLength(neutralAliases.length));
      expect(CharacterLine.examples.toSet(), hasLength(8));
      expect(CharacterLine.examples[4], 'أسمعك بس ولا نفكّر سوا؟');
      expect(CharacterLine.examples[6], 'حقك عليّا، قاطعتك. أنا بسمعك.');
      for (final code in ['de', 'en', 'es', 'fr', 'ko', 'ru', 'tr', 'zh']) {
        final translations =
            jsonDecode(await rootBundle.loadString('assets/l10n/$code.json'))
                as Map;
        final examples = CharacterLine.examples.map((key) => translations[key]);
        expect(examples, everyElement(isNotEmpty), reason: code);
        expect(examples.toSet(), hasLength(CharacterLine.examples.length));
      }
    },
  );

  testWidgets(
    'Only the chosen portrait survives joining, never the dialogue sample',
    (t) async {
      await mountReview(t, const Size(320, 640), 1.35, true);
      final prefs = await SharedPreferences.getInstance();
      final before = prefs.getKeys();
      for (final index in [1, 3, 7, 4, 6]) {
        await press(t, key('face-$index'));
        expect(
          t.widget<Text>(key('character-line')).data,
          CharacterLine.examples[index],
        );
        expect(t.takeException(), isNull);
      }
      expect(prefs.getKeys(), before);
      await t.enterText(key('birth'), '15041995');
      await press(t, key('enter'));
      expect(key('daily-question'), findsOneWidget);
      expect(find.byType(CharacterLine), findsNothing);
      final stored = prefs.getKeys().map(prefs.get).join();
      for (final example in CharacterLine.examples) {
        expect(stored, isNot(contains(example)));
        expect(find.text(example), findsNothing);
      }
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Character fits compact replies and profile portraits without mirroring',
    (t) async {
      for (final size in [22.0, 25.0, 34.0, 48.0, 70.0]) {
        await t.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Center(child: PersonaAvatar(index: 4, size: size)),
            ),
          ),
        );
        await t.pumpAndSettle();
        final image = t.widget<Image>(find.byType(Image));
        expect(
          image.image,
          const AssetImage('branding/characters/face-4.webp'),
        );
        expect(image.matchTextDirection, isFalse);
        expect(image.fit, BoxFit.contain);
        expect(t.getSize(find.byType(PersonaAvatar)), Size.square(size));
      }
    },
  );
}
