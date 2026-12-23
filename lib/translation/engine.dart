import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import 'phrases.dart';
import 'platform.dart';

final translatorFactoryProvider = Provider<DeviceTranslator Function()>(
  (ref) => createDeviceTranslator,
);

/// Feed cards can use only language packs already on this device.
final readingTranslatorFactoryProvider = Provider<DeviceTranslator Function()>(
  (ref) =>
      () => createDeviceTranslator(mode: DeviceTranslationMode.reading),
);

enum TranslationStatus { ready, machine, same, unknown, unavailable, failed }

class Translation {
  const Translation(this.status, {this.source, this.text});
  final TranslationStatus status;
  final AppLanguage? source;
  final String? text;
}

final _arabic = RegExp(r'[ء-ي]');
final _russian = RegExp(r'[А-Яа-яЁё]');
final _hangul = RegExp(r'[가-힣ㄱ-ㅎㅏ-ㅣ]');
final _han = RegExp(r'[\u3400-\u9fff]');
final _latin = RegExp(r'[a-zA-ZÀ-ž]');

/// Only use a script hint when the corresponding language is unambiguous
/// among the supported choices. Allow explicit correction for mixed posts.
AppLanguage? scriptHint(String text) {
  final scripts = [
    if (_arabic.hasMatch(text)) AppLanguage.arabic,
    if (_russian.hasMatch(text)) AppLanguage.russian,
    if (_hangul.hasMatch(text)) AppLanguage.korean,
    if (_han.hasMatch(text)) AppLanguage.chinese,
  ];
  if (scripts.length != 1) return null;
  return scripts.single;
}

/// No remote translator, persistence or global cache of author content.
/// One instance owns one request and is retired on close or replacement.
class TranslationEngine {
  TranslationEngine(this._device);
  final DeviceTranslator _device;
  bool _closed = false;

  void close() {
    if (_closed) return;
    _closed = true;
    _device.dispose();
  }

  void _checkActive() {
    if (_closed) throw DeviceTranslationIssue.cancelled;
  }

  Future<Translation> run({
    required String text,
    required AppLanguage target,
    AppLanguage? source,
    bool example = false,
  }) async {
    var from = example ? AppLanguage.arabic : source;
    try {
      _checkActive();
      if (example) {
        // The Arabic catalogue uses the original source strings as keys.
        if (target == AppLanguage.arabic) {
          return Translation(TranslationStatus.ready, source: from, text: text);
        }
        final table = await const MessageDelegate().load(target.locale);
        _checkActive();
        final translated = table.translations[text];
        if (translated != null && translated.trim().isNotEmpty) {
          return Translation(
            TranslationStatus.ready,
            source: from,
            text: translated,
          );
        }
      }
      final book = await PhraseBook.load();
      _checkActive();
      final phrase = book.match(text, from, target);
      if (phrase != null) {
        return phrase.source == target
            ? Translation(TranslationStatus.same, source: target)
            : Translation(
                TranslationStatus.ready,
                source: phrase.source,
                text: phrase.text,
              );
      }
      from ??= scriptHint(text);
      if (from == null && _device.supported) {
        from = AppLanguage.parse(await _device.detect(text));
        _checkActive();
      }
      // Latin text can represent several languages. Keep automatic detection
      // unset if there isn't enough evidence to select a supported language.
      if (from == null && _latin.hasMatch(text)) {
        from = _latinHint(text);
      }
      if (from == target) {
        return Translation(TranslationStatus.same, source: from);
      }
      if (!_device.supported) {
        return Translation(TranslationStatus.unavailable, source: from);
      }
      if (from == null) return const Translation(TranslationStatus.unknown);
      final output = await _device.translate(
        text: text,
        source: from.code,
        target: target.code,
      );
      _checkActive();
      if (output.trim().isEmpty) {
        return Translation(TranslationStatus.failed, source: from);
      }
      return Translation(TranslationStatus.machine, source: from, text: output);
    } on DeviceTranslationIssue catch (issue) {
      _checkActive();
      if (issue == DeviceTranslationIssue.cancelled) rethrow;
      return Translation(
        issue == DeviceTranslationIssue.unsupported
            ? TranslationStatus.unavailable
            : TranslationStatus.failed,
        source: from,
      );
    } catch (_) {
      _checkActive();
      return Translation(TranslationStatus.failed, source: from);
    }
  }

  static const _markers = {
    AppLanguage.english: {
      'i',
      'you',
      'the',
      'this',
      'have',
      'for',
      'is',
      'are',
      'and',
      'what',
      'with',
      'my',
      'your',
      'hello',
      'how',
      'today',
      'love',
      'can',
    },
    AppLanguage.french: {
      'bonjour',
      'vous',
      'je',
      'les',
      'est',
      'une',
      'avec',
      'pour',
      'dans',
      'que',
      'bien',
      'suis',
      'mon',
      'des',
      'aujourd’hui',
    },
    AppLanguage.spanish: {
      'hola',
      'los',
      'las',
      'una',
      'para',
      'por',
      'soy',
      'qué',
      'cómo',
      'estás',
      'me',
      'con',
      'quiero',
      'hoy',
    },
    AppLanguage.german: {
      'hallo',
      'ich',
      'und',
      'der',
      'das',
      'die',
      'für',
      'den',
      'nicht',
      'mit',
      'ist',
      'du',
      'mein',
      'heute',
      'bin',
    },
    AppLanguage.turkish: {
      'merhaba',
      'ben',
      'bir',
      've',
      'çok',
      'bu',
      'nasıl',
      'için',
      'bugün',
      'iyi',
      'ile',
      'değil',
      'sen',
    },
  };

  static AppLanguage? _latinHint(String text) {
    final words = text.toLowerCase().split(RegExp(r'[^a-zÀ-ž]+')).toSet();
    final candidates = _markers.entries.where(
      (e) => e.value.intersection(words).length >= 2,
    );
    return candidates.length == 1 ? candidates.single.key : null;
  }
}
