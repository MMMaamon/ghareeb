import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/translation/phrases.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const en = AppLanguage.english;
  const ar = AppLanguage.arabic;
  const zh = AppLanguage.chinese;
  late PhraseBook book;
  setUpAll(() async {
    book = await PhraseBook.load();
  });

  test('translates a whole conversation in order, retaining line breaks', () {
    const input = 'Hello! How are you?\r\n\r\nThank you very much.';
    expect(book.match(input, null, ar), (
      source: en,
      text: 'مرحبًا! كيف حالك؟\r\n\r\nشكرًا جزيلًا.',
    ));
    expect(book.match('Hello\nHow are you?', null, zh)?.text, '你好\n你好吗？');
    expect(book.match('Hello, how are you?', null, zh)?.text, '你好，最近过得怎么样？');
    expect(book.match('你好！你好吗？', null, ar), (
      source: zh,
      text: 'مرحبًا! كيف حالك؟',
    ));
  });

  test('keeps mentions and joined emoji intact, including repeated marks', () {
    const input = '@سارة 👩🏽‍💻 Hello!! 🌻\nHow are you @Fox_25? 🇪🇬';
    expect(book.match(input, null, ar), (
      source: en,
      text: '@سارة 👩🏽‍💻 مرحبًا!! 🌻\nكيف حالك @Fox_25؟ 🇪🇬',
    ));
  });

  test('a failed or ambiguous segment rejects the entire message', () {
    for (final text in [
      'Hello. How are you today, mystery person?',
      'Hello! مرحبًا',
      'Hello\nBonjour',
      'hello@friend',
      'Hello.hi',
      'Hello! #392',
      'Hello 42',
      'Hello! https://hello.world/',
      '👋🏿 @samir',
      'Hello! ' * 65,
      ' ' * 4097,
    ]) {
      expect(book.match(text, null, ar), isNull, reason: text);
    }
    expect(book.match('Hello! How are you?', ar, zh), isNull);
  });

  test('a template may match one sentence but cannot override its source', () {
    final combined = PhraseBook.fromRows(
      [
        {for (final lang in AppLanguage.values) lang.code: lang.name},
      ],
      pattern: (text, source, target) => switch (text) {
        'one' => (source: en, text: 'واحد'),
        'deux' => (source: AppLanguage.french, text: 'اثنان'),
        _ => null,
      },
    );
    expect(combined.match('english. one!', null, ar)?.text, 'arabic. واحد!');
    expect(combined.match('english. deux!', null, ar), isNull);
  });
}
