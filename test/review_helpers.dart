import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/translation/online.dart';
import 'package:shared_preferences/shared_preferences.dart';

const captureReview = bool.fromEnvironment('GHAREEB_UI_REVIEW');
const _screen = ValueKey('review-screen');

// Use all the app's declared fonts. Flutter tests otherwise paint placeholder
// glyphs instead of Arabic text and the icons on unlabeled touch targets.
Future<void> loadReviewFonts() async {
  final fonts =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final family in fonts.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    final faces = family['fonts'] as List<dynamic>;
    for (final face in faces.cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(face['asset'] as String));
    }
    await loader.load();
  }
  // Fetched on use in the app. Widget tests need them before layout.
  for (final family in ['Han', 'Hangul']) {
    final loader = FontLoader(family)
      ..addFont(rootBundle.load('assets/fonts/$family.otf'));
    await loader.load();
  }
}

Future<void> mountReview(
  WidgetTester t,
  Size size,
  double scale,
  bool dark, {
  OnlineRequest Function()? online,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  t.platformDispatcher.platformBrightnessTestValue = dark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);

  if (captureReview) {
    // Let the real decoder complete outside the simulated widget clock.
    await t.pumpWidget(const SizedBox.shrink());
    final context = t.element(find.byType(SizedBox));
    await t.runAsync(() async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      for (final asset in manifest.listAssets().where(
        (name) =>
            name.startsWith('branding/characters/') ||
            (name.startsWith('branding/') &&
                RegExp(r'\.(jpg|webp)$').hasMatch(name)),
      )) {
        if (!context.mounted) return;
        await precacheImage(AssetImage(asset), context);
      }
    });
  }

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        if (online != null) onlineFactoryProvider.overrideWithValue(online),
        repositoryProvider.overrideWithValue(DemoRepository(prefs)),
        localStoreProvider.overrideWithValue(prefs),
      ],
      child: const RepaintBoundary(key: _screen, child: GhareebApp()),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> saveReview(WidgetTester t, String file) async {
  if (!captureReview) return;
  final root = t.renderObject<RenderRepaintBoundary>(find.byKey(_screen));
  final saved = await t.runAsync(() async {
    final image = await root.toImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final path = File('build/ui-review/$file.png');
      await path.parent.create(recursive: true);
      await path.writeAsBytes(data!.buffer.asUint8List());
      return true;
    } finally {
      image.dispose();
    }
  });
  expect(saved, isTrue, reason: file);
}
