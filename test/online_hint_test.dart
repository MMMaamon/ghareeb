import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/translation/online_hint.dart';

void main() {
  test('short social posts in the nine supported languages', () {
    const examples = {
      AppLanguage.arabic: ['جميل!', 'مين جرب الطريق ده قبل كده؟'],
      AppLanguage.russian: ['Привет!', 'Поедем за город?'],
      AppLanguage.korean: ['감사합니다', '저도 동의해요!'],
      AppLanguage.chinese: ['谢谢', '这里的天气很好。'],
      AppLanguage.english: [
        'Thanks!',
        'The violet bicycle waits near the old bridge.',
      ],
      AppLanguage.french: ['Merci !', 'Je pars avec mes amis demain'],
      AppLanguage.german: ['Danke!', 'Der Weg ist heute gesperrt.'],
      AppLanguage.spanish: ['¡Hola!', 'Me gusta el paisaje.'],
      AppLanguage.turkish: ['Selam!', 'Bu sabah bir bisiklet aldım.'],
    };
    expect(examples.keys, unorderedEquals(AppLanguage.values));
    for (final entry in examples.entries) {
      for (final text in entry.value) {
        expect(onlineHint(text), entry.key, reason: text);
      }
    }
  });

  test('distinctive letters and contractions survive case and punctuation', () {
    expect(onlineHint('I’m puzzled'), AppLanguage.english);
    expect(onlineHint('CŒUR'), AppLanguage.french);
    expect(onlineHint('AÑO'), AppLanguage.spanish);
    expect(onlineHint('Straße'), AppLanguage.german);
    expect(onlineHint('KİTAP'), AppLanguage.turkish);
  });

  test('ignores handles and links and tolerates a minority script', () {
    expect(
      onlineHint('@مرحبامرحبا Merci! https://example.org/hello'),
      AppLanguage.french,
    );
    expect(onlineHint('شكرًا @thank_you www.example.org'), AppLanguage.arabic);
    expect(onlineHint('هل جربت Flutter في شغلك قبل كده؟'), AppLanguage.arabic);
    expect(onlineHint('I love this photo of 北京'), AppLanguage.english);
    expect(onlineHint('看到了 서울'), AppLanguage.chinese);
  });

  test('uncertain or conflicting signs require explicit source selection', () {
    for (final text in [
      '',
      '📌 2026 ١٢',
      '× ÷',
      '@merci https://test.com/hola',
      'OK',
      'Café',
      'Xavier',
      'la la la',
      'hello مرحبا',
      'Danke merci',
      'こんなに楽しい',
    ]) {
      expect(onlineHint(text), isNull, reason: text);
    }
  });
}
