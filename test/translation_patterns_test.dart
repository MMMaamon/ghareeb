import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/translation/patterns.dart';

void main() {
  const english = AppLanguage.english;
  const arabic = AppLanguage.arabic;

  test('closed slots work across all language pairs in either direction', () {
    const languages =
        'Arabic English French Turkish Spanish German Russian Chinese Korean';
    const countries =
        'Egypt|Jordan|Saudi Arabia|the UAE|Iraq|Morocco|Lebanon|Palestine|Algeria|Tunisia|Syria|Sudan|Turkey|France|Spain|Germany|Russia|China|South Korea|the United States|Britain|Canada';
    const interests =
        'reading|traveling|cooking|drawing|swimming|writing|running|taking photos|playing football|learning languages';
    const times =
        'today|tomorrow|the day after tomorrow|tonight|tomorrow morning|tomorrow evening|next week';
    final samples = [
      for (final l in languages.split(' ')) ...[
        'I speak $l.',
        'Do you speak $l?',
        "I'm learning $l.",
        'I want to learn $l.',
      ],
      for (final c in countries.split('|')) "I'm from $c.",
      for (final a in interests.split('|')) ...['I love $a.', 'I like $a.'],
      for (final t in times.split('|')) ...[
        'Can we meet $t?',
        'Can we talk $t?',
        'Are you free $t?',
      ],
      for (final n in [5, 10, 15, 20, 30, 45]) ...[
        "I'll reply in $n minutes.",
        'Can we talk in $n minutes?',
      ],
    ];
    for (final input in samples) {
      final outputs = {
        for (final target in AppLanguage.values)
          target: matchPattern(input, english, target)!.text,
      };
      expect(outputs[english], input);
      for (final row in outputs.entries) {
        for (final to in outputs.keys) {
          expect(matchPattern(row.value, null, to), (
            source: row.key,
            text: outputs[to]!,
          ), reason: input);
        }
      }
    }
  });

  test('Arabic, English and French aliases retain meaning', () {
    expect(
      matchPattern('إِنَا من ألمانيا', null, AppLanguage.french)?.text,
      "Je viens d'Allemagne.",
    );
    expect(
      matchPattern('I am learning Arabic', null, AppLanguage.french)?.text,
      "J'apprends l'arabe.",
    );
    expect(
      matchPattern("J’apprends le français.", null, AppLanguage.russian)?.text,
      'Я учу французский.',
    );
    expect(matchPattern('بتتعلم كوري؟', arabic, english), isNull);
    expect(matchPattern('هل تتحدث باللغة الكورية؟', arabic, english), isNull);
    expect(
      matchPattern('هل تتحدث الكورية؟', arabic, english)?.text,
      'Do you speak Korean?',
    );
    expect(
      matchPattern('نتكلم بعد ١٥ دقيقة؟', null, english)?.text,
      'Can we talk in 15 minutes?',
    );
    expect(
      matchPattern('Can we talk tomorrow?', english, arabic)?.text,
      'ممكن نتكلم بكرة؟',
    );
  });

  test('a wrong source, unverified slot or longer text never fits', () {
    expect(matchPattern('I speak English', arabic, english), isNull);
    for (final text in [
      'I speak Turkish and Italian.',
      'I do not speak Turkish.',
      'Can we meet tomorrow in Cairo?',
      'أنا من فرنسا ومصر',
      'أنا من Paris',
      "I'm from x@y.z",
      'I love drawing. Keep going!',
      'Are you free in 7 minutes?',
      'I love #.',
      'I love reading @test',
    ]) {
      expect(matchPattern(text, null, arabic), isNull);
    }
  });
}
