import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/l10n/catalog.dart';
import 'package:ghareeb/l10n/detection.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/language_controller.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final origin = Uri.parse('https://example.test/#/private');
  const device = [Locale('it'), Locale('fr', 'CA')];

  test(
    'the edge wins over the device and receives a path with no query',
    () async {
      for (final language in AppLanguage.values) {
        final selected = await detectLanguage(
          origin: origin.replace(query: 'trial=1'),
          device: device,
          get: (uri) async {
            expect(uri.toString(), 'https://example.test/api/display-language');
            return http.Response(language.code, 200);
          },
        );
        expect(selected, language);
      }
      expect(AppLanguage.chinese.locale.scriptCode, 'Hans');
      expect(AppLanguage.korean.locale.countryCode, 'KR');
    },
  );
  test(
    'device fallback on unknown country, invalid body, network error or timeout',
    () async {
      for (final get in <Future<http.Response> Function(Uri)>[
        (_) async => http.Response('', 204),
        (_) async => http.Response('ru', 503),
        (_) async => http.Response('<html></html>', 200),
        (_) async => http.Response('de-DE', 200),
        (_) async => throw http.ClientException('offline'),
        (_) => Completer<http.Response>().future,
      ]) {
        expect(
          await detectLanguage(
            origin: origin,
            device: device,
            get: get,
            timeout: const Duration(milliseconds: 10),
          ),
          AppLanguage.french,
        );
      }
    },
  );
  test('offline copies never contact a location service', () async {
    for (final url in ['http://localhost:8000/', 'file:///tmp/Ghareeb.html']) {
      final result = await detectLanguage(
        origin: Uri.parse(url),
        device: device,
        get: (_) => fail('unexpected network request'),
      );
      expect(result, AppLanguage.french);
    }
    expect(AppLanguage.fromDevice(const [Locale('it')]), AppLanguage.arabic);
    expect(AppLanguage.fromDevice(const []), AppLanguage.arabic);
  });
  test('manual selection survives a restart and automatic clears it', () async {
    SharedPreferences.setMockInitialValues({LanguageController.key: 'unknown'});
    final store = await SharedPreferences.getInstance();
    ProviderContainer open() {
      final scope = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(store)],
      );
      addTearDown(scope.dispose);
      return scope;
    }

    final first = open();
    expect(first.read(languageProvider), isNull);
    await first.read(languageProvider.notifier).select(AppLanguage.korean);
    final next = open();
    expect(next.read(effectiveLanguageProvider), AppLanguage.korean);
    await next.read(languageProvider.notifier).select(null);
    expect(store.containsKey(LanguageController.key), isFalse);
    expect(open().read(effectiveLanguageProvider), automaticLanguage);
  });
  test('formatting substitutes once and never rewrites inserted text', () {
    const strings = Messages('en', {'{0} ثم {1}': '{1}, {0}'});
    expect(strings.format('{0} ثم {1}', ['{1}', 'قهوة']), 'قهوة, {1}');
    expect(strings.format('صوت'), 'صوت');
  });
}
