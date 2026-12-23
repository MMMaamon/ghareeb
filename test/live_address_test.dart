import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/address.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:qr/qr.dart';

import 'widget_helpers.dart';

const _root = 'http://192.168.123.123:56332/';
const _entry = '$_root?pair=1&guest=1';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  test('QR payload is just the private launcher origin plus root path', () {
    for (final host in [
      '10.0.1.2',
      '172.16.1.5',
      '172.31.99.12',
      '192.168.1.20',
    ]) {
      final origin = 'http://$host:56332/';
      for (final flags in ['guest=1&pair=1', 'pair=1&guest=1&lite=1']) {
        final url = pairingAddress(Uri.parse('$origin?$flags'));
        expect(url.toString(), origin);
        expect(url!.hasQuery, isFalse);
        expect(url.hasFragment, isFalse);
        expect(url.userInfo, isEmpty);
      }
    }
  });

  test(
    'never offer addresses containing extra data or unsupported locations',
    () {
      for (final value in [
        _root,
        '$_root?guest=1',
        '${_root}play?pair=1&guest=1',
        '$_entry#123456',
        '$_entry&pin=123456',
        '$_entry&token=example',
        '$_entry&guest=1',
        'http://viewer@192.168.1.8:56332/?pair=1&guest=1',
        'https://192.168.1.8:56332/?pair=1&guest=1',
        'http://127.0.0.1:56331/?pair=1&guest=1',
        'http://127.0.0.1:56332/?pair=1&guest=1',
        'http://172.32.1.2:56332/?pair=1&guest=1',
        'http://192.168.12.24:56331/?pair=1&guest=1',
        'http://example.org:56332/?pair=1&guest=1',
        'file:///Ghareeb-Guest.html?pair=1&guest=1',
      ]) {
        expect(pairingAddress(Uri.parse(value)), isNull, reason: value);
      }
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'LAN address renders the canonical QR with a white border in RTL at 320px dark=$dark',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 640);
        t.platformDispatcher.textScaleFactorTestValue = 1.4;
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        Future<void> show(String source) async {
          await t.pumpWidget(
            MaterialApp(
              locale: const Locale('ar'),
              supportedLocales: const [Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: ghareebTheme(dark),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: PairAddress(address: Uri.parse(source)),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
        }

        final toggle = key('live-address-toggle');
        final image = key('live-address-image');
        final url = key('live-address-url');
        await show(_entry);
        expect(find.text('افتح على الموبايل'), findsOneWidget);
        expect(image, findsNothing);
        expect(url, findsNothing);
        await press(t, toggle);
        expect(t.takeException(), isNull);
        expect(t.widget<Text>(url).data, _root);
        expect(Directionality.of(t.element(url)), TextDirection.ltr);
        expect(
          find.bySemanticsLabel('كود لفتح عنوان الكمبيوتر فقط'),
          findsOneWidget,
        );
        expect(t.getSize(image).width, greaterThanOrEqualTo(180));
        await _checkMatrix(t, image);
        await press(t, toggle);
        expect(image, findsNothing);
        expect(url, findsNothing);
        await press(t, toggle);
        await show('http://10.0.0.5:56332/?pair=1&guest=1');
        expect(toggle, findsOneWidget);
        expect(image, findsNothing);
        await show('$_entry&pin=123456');
        expect(toggle, findsNothing);
        expect(image, findsNothing);
      },
    );
  }
}

// Check every painted module against the expected address, including the
// four-module white margin. A mirrored or transposed matrix would fail.
Future<void> _checkMatrix(WidgetTester t, Finder finder) async {
  final matrix = QrImage(
    QrCode.fromData(data: _root, errorCorrectLevel: QrErrorCorrectLevel.Q),
  );
  final boundary = t.renderObject<RenderRepaintBoundary>(finder);
  final count = matrix.moduleCount + 8;
  final step = t.getSize(finder).width ~/ count;
  final bytes = await t.runAsync(() async {
    final image = await boundary.toImage();
    try {
      return await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    } finally {
      image.dispose();
    }
  });
  expect(bytes, isNotNull);
  for (var y = 0; y < count; y++) {
    for (var x = 0; x < count; x++) {
      final core = x >= 4 && y >= 4 && x < count - 4 && y < count - 4;
      final dark = core && matrix.isDark(y - 4, x - 4);
      final offset =
          ((y * step + step ~/ 2) * count * step + x * step + step ~/ 2) * 4;
      expect(
        bytes!.getUint32(offset),
        dark ? 0x000000ff : 0xffffffff,
        reason: 'row $y column $x',
      );
    }
  }
}
