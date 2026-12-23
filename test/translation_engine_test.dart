import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/translation/engine.dart';
import 'package:ghareeb/translation/phrases.dart';
import 'package:ghareeb/translation/platform.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class _Device implements DeviceTranslator {
  _Device({this.supported = true, this.onDetect, this.onTranslate});

  @override
  final bool supported;
  final FutureOr<String?> Function()? onDetect;
  final FutureOr<String> Function()? onTranslate;
  final detections = <String>[];
  final translations = <(String, String, String)>[];
  int disposals = 0;

  @override
  Future<String?> detect(String text) async {
    detections.add(text);
    return onDetect?.call();
  }

  @override
  Future<String> translate({
    required String text,
    required String source,
    required String target,
  }) async {
    translations.add((text, source, target));
    return onTranslate?.call() ?? 'ترجمة تجريبية';
  }

  @override
  void dispose() => disposals++;
}

TranslationEngine _engine(_Device device) {
  final engine = TranslationEngine(device);
  addTearDown(engine.close);
  return engine;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('automatic reading requires an explicitly available language pack', () {
    for (final availability in [
      null,
      'unavailable',
      'downloadable',
      'downloading',
      'unknown',
      'available',
    ]) {
      expect(
        DeviceTranslationMode.reading.permitsCreation(availability),
        availability == 'available',
      );
      expect(
        DeviceTranslationMode.manual.permitsCreation(availability),
        availability != 'unavailable',
      );
    }
    expect(
      DeviceTranslationMode.reading.timeout,
      lessThan(const Duration(seconds: 5)),
    );
  });

  test(
    'reading examples in Arabic restores the exact original offline',
    () async {
      const input = '«المطر وأنا والغسيل». فيلم أكشن قصير جدًا.';
      final device = _Device();
      final engine = _engine(device);
      final original = await engine.run(
        text: input,
        target: AppLanguage.arabic,
        example: true,
      );
      expect(original.status, TranslationStatus.ready);
      expect(original.text, input);
      expect(original.source, AppLanguage.arabic);
      final authored = await engine.run(
        text: input,
        target: AppLanguage.arabic,
      );
      expect(authored.status, TranslationStatus.same);
      expect(authored.text, isNull);
      expect(device.detections, isEmpty);
      expect(device.translations, isEmpty);
    },
  );

  test(
    'the original reaches detection and translation unchanged, without logs or storage',
    () async {
      SharedPreferences.setMockInitialValues({'existing': 'untouched'});
      final prefs = await SharedPreferences.getInstance();
      const input = '  Bonjour  {0}\nCafé e\u0301 👩🏽‍💻 <tag>?! \n';
      final device = _Device(onDetect: () => 'fr');
      final engine = _engine(device);
      var prints = 0;
      final result = await runZoned(
        () => engine.run(text: input, target: AppLanguage.arabic),
        zoneSpecification: ZoneSpecification(print: (_, _, _, _) => prints++),
      );
      expect(result.status, TranslationStatus.machine);
      expect(result.source, AppLanguage.french);
      expect(result.text, 'ترجمة تجريبية');
      expect(device.detections, [input]);
      expect(device.translations, [(input, 'fr', 'ar')]);
      expect(prints, 0);
      await prefs.reload();
      expect(prefs.getKeys(), {'existing'});
      expect(prefs.getString('existing'), 'untouched');
    },
  );

  test(
    'explicit source and target override script and device detection',
    () async {
      const input = '안녕، نص مختلط 392!';
      final device = _Device(onDetect: () => 'ru');
      final result = await _engine(device).run(
        text: input,
        source: AppLanguage.korean,
        target: AppLanguage.chinese,
      );
      expect(result.status, TranslationStatus.machine);
      expect(result.source, AppLanguage.korean);
      expect(device.detections, isEmpty);
      expect(device.translations, [(input, 'ko', 'zh')]);
    },
  );

  test(
    'an unknown source differs from one already in the target language',
    () async {
      for (final detected in [null, 'und', 'it', 'de']) {
        final device = _Device(onDetect: () => detected);
        final result = await _engine(
          device,
        ).run(text: 'QXZ 489', target: AppLanguage.german);
        final same = detected == 'de';
        expect(
          result.status,
          same ? TranslationStatus.same : TranslationStatus.unknown,
        );
        expect(result.source, same ? AppLanguage.german : null);
        expect(result.text, isNull);
        expect(device.translations, isEmpty);
      }
    },
  );

  test('script hints require one distinct supported script', () {
    expect(scriptHint('صورة'), AppLanguage.arabic);
    expect(scriptHint('Ёжик'), AppLanguage.russian);
    expect(scriptHint('星期三'), AppLanguage.chinese);
    expect(scriptHint('수요일'), AppLanguage.korean);
    expect(scriptHint('صورة 星期三'), isNull);
    expect(scriptHint('QXZ 489'), isNull);
  });

  test(
    'Latin hints require distinct markers for exactly one language',
    () async {
      for (final (text, language) in <(String, AppLanguage?)>[
        ('You have 392 tickets', AppLanguage.english),
        ('Je suis astronome 392', AppLanguage.french),
        ('Hola, soy Luna 392', AppLanguage.spanish),
        ('Ich bin Astronaut 392', AppLanguage.german),
        ('Merhaba, ben Deniz 392', AppLanguage.turkish),
        ('Hallo hallo 392', null),
        ('Hallo ich, hola soy 392', null),
      ]) {
        final device = _Device();
        final result = await _engine(
          device,
        ).run(text: text, target: AppLanguage.arabic);
        expect(result.source, language);
        expect(
          result.status,
          language == null
              ? TranslationStatus.unknown
              : TranslationStatus.machine,
        );
        expect(
          device.translations,
          language == null ? isEmpty : [(text, language.code, 'ar')],
        );
      }
    },
  );

  test(
    'catalogue lookup is reserved for curated examples with an exact key',
    () async {
      const input = '«المطر وأنا والغسيل». فيلم أكشن قصير جدًا.';
      final device = _Device(supported: false);
      final curated = await _engine(
        device,
      ).run(text: input, target: AppLanguage.english, example: true);
      expect(curated.status, TranslationStatus.ready);
      expect(curated.source, AppLanguage.arabic);
      expect(
        curated.text,
        '“The Rain, the Laundry and Me.” A very short action film.',
      );
      for (final (text, example) in [(input, false), ('$input +', true)]) {
        final other = await _engine(
          device,
        ).run(text: text, target: AppLanguage.english, example: example);
        expect(other.status, TranslationStatus.unavailable);
        expect(other.text, isNull);
      }
      expect(device.detections, isEmpty);
      expect(device.translations, isEmpty);
    },
  );

  test(
    'bundled phrases work offline and never match fragments of a post',
    () async {
      final device = _Device(supported: false);
      final result = await _engine(
        device,
      ).run(text: '  مَرْحَـبًا   بالعالم؟! ', target: AppLanguage.english);
      expect(result.status, TranslationStatus.ready);
      expect(result.text, 'Hello world!');
      final same = await _engine(
        device,
      ).run(text: 'HELLO   WORLD...', target: AppLanguage.english);
      expect(same.status, TranslationStatus.same);
      expect(same.text, isNull);
      final longer = await _engine(
        device,
      ).run(text: 'Hello world! #392', target: AppLanguage.french);
      expect(longer.status, TranslationStatus.unavailable);
      expect(longer.text, isNull);
      expect(device.translations, isEmpty);
    },
  );

  test(
    'ambiguous phrases are skipped unless the source resolves the conflict',
    () {
      final book = PhraseBook.fromRows([
        for (final (en, de, ar) in [
          ('Gift', 'Geschenk', 'هدية'),
          ('Poison', 'Gift', 'سم'),
        ])
          {
            for (final lang in AppLanguage.values) lang.code: '$en-$lang',
            'en': en,
            'de': de,
            'ar': ar,
          },
      ]);
      PhraseMatch? match(AppLanguage? source) =>
          book.match(' GIFT! ', source, AppLanguage.arabic);
      expect(match(null), isNull);
      expect(match(AppLanguage.french), isNull);
      expect(match(AppLanguage.english), (
        source: AppLanguage.english,
        text: 'هدية',
      ));
      expect(match(AppLanguage.german), (
        source: AppLanguage.german,
        text: 'سم',
      ));
    },
  );

  test(
    'unsupported pairs, browser failures and blank responses never expose errors as text',
    () async {
      for (final (error, status) in [
        (DeviceTranslationIssue.unsupported, TranslationStatus.unavailable),
        (DeviceTranslationIssue.failed, TranslationStatus.failed),
        (StateError('private browser detail'), TranslationStatus.failed),
        (null, TranslationStatus.failed),
      ]) {
        final device = _Device(
          onTranslate: () {
            if (error != null) throw error;
            return ' \n';
          },
        );
        final result = await _engine(
          device,
        ).run(text: 'تجربة عابرة 392', target: AppLanguage.russian);
        expect(result.status, status);
        expect(result.source, AppLanguage.arabic);
        expect(result.text, isNull);
      }
    },
  );

  for (final stage in ['detection', 'translation']) {
    test('closing during $stage rejects late successes and failures', () async {
      for (final error in [
        null,
        DeviceTranslationIssue.unsupported,
        StateError('late'),
      ]) {
        final started = Completer<void>();
        final pending = Completer<String>();
        Future<String> wait() {
          started.complete();
          return pending.future;
        }

        final device = _Device(
          onDetect: stage == 'detection' ? wait : () => 'fr',
          onTranslate: wait,
        );
        final engine = _engine(device);
        final result = engine.run(text: 'QXZ 489', target: AppLanguage.english);
        final cancelled = expectLater(
          result,
          throwsA(DeviceTranslationIssue.cancelled),
        );
        await started.future;
        engine.close();
        engine.close();
        if (error == null) {
          pending.complete('fr');
        } else {
          pending.completeError(error);
        }
        await cancelled;
        expect(device.disposals, 1);
        expect(device.translations.length, stage == 'detection' ? 0 : 1);
      }
    });
  }
}
