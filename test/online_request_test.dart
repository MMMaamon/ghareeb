import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/translation/online.dart';
import 'package:http/http.dart' as http;

const _input = 'A violet bike is waiting near the bridge.';
const _output = 'تنتظر دراجة بنفسجية قرب الجسر.';

http.Response _json(Object? body) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), 200);

http.Response _success(String translatedText) => _json({
  'responseStatus': 200,
  'quotaFinished': false,
  'responseData': {'translatedText': translatedText},
});

/// Record the final URI at the transport boundary without making HTTP calls.
class _Transport {
  final urls = <Uri>[];
  int disposals = 0;
  int active = 0;
  int peak = 0;
  Future<http.Response> Function(String) respond = (_) async =>
      _success(_output);

  List<String> get parts =>
      urls.map((url) => url.queryParameters['q']!).toList();

  OnlineRequest open() => OnlineRequest(
    get: (Uri uri) async {
      urls.add(uri);
      active++;
      if (active > peak) peak = active;
      try {
        return await respond(uri.queryParameters['q']!);
      } finally {
        active--;
      }
    },
    dispose: () => disposals++,
  );

  Future<OnlineResult> run({
    String text = _input,
    AppLanguage source = AppLanguage.english,
    AppLanguage target = AppLanguage.arabic,
  }) => open().run(text: text, source: source, target: target);
}

void main() {
  late _Transport transport;
  setUp(() => transport = _Transport());

  test(
    'Only encoded text and the explicit pair go to the fixed GET URL',
    () async {
      const text = 'A moon + stars &de=bogus#? %23 / كتاب 🌙';
      final result = await transport.run(text: text);
      expect(result.text, _output);
      expect(result.limited, isFalse);
      expect(
        transport.urls.single,
        Uri.https('api.mymemory.translated.net', '/get', {
          'q': text,
          'langpair': 'en|ar',
        }),
      );
      expect(transport.disposals, 1);
    },
  );

  test(
    'All 72 distinct pairs use explicit codes including simplified Chinese',
    () async {
      String code(AppLanguage lang) =>
          lang == AppLanguage.chinese ? 'zh-CN' : lang.code;
      for (final source in AppLanguage.values) {
        for (final target in AppLanguage.values) {
          if (source == target) continue;
          final result = await transport.run(source: source, target: target);
          expect(result.text, _output);
          expect(
            transport.urls.last.queryParameters['langpair'],
            '${code(source)}|${code(target)}',
          );
        }
      }
      expect(transport.urls, hasLength(72));
      expect(transport.disposals, 72);
    },
  );

  test(
    'Empty, same-language and overlong content stays on the device',
    () async {
      expect((await transport.run(text: ' \r\n\t ')).text, isNull);
      expect((await transport.run(target: AppLanguage.english)).text, isNull);
      expect((await transport.run(text: 'a🌙' * 600 + 'x')).text, isNull);
      expect(transport.urls, isEmpty);
      expect(transport.disposals, 3);
    },
  );

  test(
    'Paragraphs run in order and duplicate lines are reused only within one request',
    () async {
      const text = '  Line 1 \r\n\r\nLine 2\t\n  Line 1\nLine 3  ';
      transport.respond = (part) async {
        await Future<void>.delayed(Duration.zero);
        return _success(part.replaceAll('Line', 'سطر'));
      };
      for (var i = 0; i < 2; i++) {
        final result = await transport.run(text: text);
        expect(result.text, text.replaceAll('Line', 'سطر'));
      }
      expect(transport.parts, [
        'Line 1',
        'Line 2',
        'Line 3',
        'Line 1',
        'Line 2',
        'Line 3',
      ]);
      expect(transport.peak, 1);
      expect(transport.disposals, 2);
    },
  );

  test(
    'Multiline posts preserve every blank line and paragraph separator',
    () async {
      final text = List.generate(37, (n) => 'Line $n 🌙').join('\r\n\r\n');
      transport.respond = (part) async =>
          _success(part.replaceAll('Line', 'سطر'));
      expect(
        (await transport.run(text: text)).text,
        text.replaceAll('Line', 'سطر'),
      );
      expect(transport.parts, List.generate(37, (n) => 'Line $n 🌙'));
    },
  );

  test(
    'Long paragraphs split at word boundaries before 500 UTF-8 bytes',
    () async {
      final words = List.generate(105, (i) => 'دراجة$i');
      final text = words.join('  ');
      transport.respond = (part) async =>
          _success(part.replaceAll('دراجة', 'bike'));
      final result = await transport.run(
        text: text,
        source: AppLanguage.arabic,
        target: AppLanguage.english,
      );
      expect(result.text, text.replaceAll('دراجة', 'bike'));
      expect(transport.parts.length, greaterThan(1));
      expect(transport.parts.expand((part) => part.split('  ')), words);
      for (final part in transport.parts) {
        expect(utf8.encode(part).length, lessThanOrEqualTo(500));
      }
    },
  );

  test(
    'An unspaced 1200-rune post keeps full CJK and supplementary characters',
    () async {
      final text = '🌙月' * 600;
      transport.respond = (part) async =>
          _success(part.replaceAll('月', 'Moon'));
      final result = await transport.run(
        text: text,
        source: AppLanguage.chinese,
        target: AppLanguage.english,
      );
      expect(result.text, text.replaceAll('月', 'Moon'));
      for (final part in transport.parts) {
        expect(utf8.encode(part).length, lessThanOrEqualTo(500));
        expect(part, isNot(contains('\uFFFD')));
      }
    },
  );

  test(
    'HTTP and API throttling stop the post without retries or partial output',
    () async {
      for (final response in [
        http.Response('', 429),
        _json({'responseStatus': 429}),
        _json({
          'responseStatus': 200,
          'quotaFinished': true,
          'responseData': {'translatedText': 'quota warning'},
        }),
      ]) {
        transport.urls.clear();
        transport.respond = (_) async => transport.urls.length == 2
            ? response
            : _success('first translation');
        final result = await transport.run(text: 'first\nsecond\nthird');
        expect(result.limited, isTrue);
        expect(result.text, isNull);
        expect(transport.parts, ['first', 'second']);
      }
    },
  );

  test(
    'HTML, invalid encoding, errors and unchanged text never surface as translations',
    () async {
      final failures = [
        http.Response('Provider error', 503),
        http.Response('Redirect', 302),
        http.Response('<html>upstream error</html>', 200),
        http.Response.bytes([0xff], 200),
        _json(null),
        _json([]),
        _json({'responseStatus': 200}),
        _json({'responseStatus': 200, 'responseData': 'invalid'}),
        _json({
          'responseStatus': 200,
          'responseData': {'translatedText': 123},
        }),
        _json({
          'responseStatus': 403,
          'responseData': {'translatedText': 'private details'},
        }),
        _success('  '),
        _success(_input),
      ];
      for (final response in failures) {
        transport.respond = (_) async => response;
        final result = await transport.run();
        expect(result.text, isNull);
        expect(result.limited, isFalse);
      }
      expect(transport.urls, hasLength(failures.length));
      expect(transport.disposals, failures.length);
    },
  );

  test('Timeout and connection failure leave the source untouched', () async {
    for (final failure in [
      TimeoutException('timeout'),
      http.ClientException('offline'),
    ]) {
      transport.respond = (_) async => throw failure;
      expect((await transport.run(text: 'first\nsecond')).text, isNull);
    }
    expect(transport.parts, ['first', 'first']);
    expect(transport.disposals, 2);
  });

  test(
    'Cancel ignores late replies, blocks subsequent parts and disposes once',
    () async {
      final response = Completer<http.Response>();
      final started = Completer<void>();
      transport.respond = (_) {
        started.complete();
        return response.future;
      };
      final request = transport.open();
      final pending = request.run(
        text: 'first\nsecond',
        source: AppLanguage.english,
        target: AppLanguage.arabic,
      );
      await started.future;
      request.close();
      response.complete(_success(_output));
      expect((await pending).text, isNull);
      request.close();
      expect(transport.parts, ['first']);
      expect(transport.disposals, 1);
    },
  );
}
