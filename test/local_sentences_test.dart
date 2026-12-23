import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/passage.dart';

void main() {
  test(
    'Select verbatim Arabic and mixed-script sentences with punctuation',
    () {
      expect(
        splitPassages('  قلت له «أستنى؟» قال آه!\r\n\nفضلت لحد 3.15. رجع…  '),
        ['قلت له «أستنى؟»', 'قال آه!', 'فضلت لحد 3.15.', 'رجع…'],
      );
      expect(splitPassages('إيه؟أنا هنا. 你好吗？很高兴。'), [
        'إيه؟',
        'أنا هنا.',
        '你好吗？',
        '很高兴。',
      ]);
      expect(splitPassages('فين؟! من هنا؛ مش بعيد.'), [
        'فين؟!',
        'من هنا؛',
        'مش بعيد.',
      ]);
      expect(splitPassages('  \r\n '), isEmpty);
    },
  );
  test('Long sentences break at spaces, repeated words retain position', () {
    final piece = 'قال لي استنى.';
    final source = '$piece $piece ${'صاحبي👋🏽 ' * 40}قفلت الكتاب.';
    final parts = splitPassages(source);
    expect(parts.take(2), [piece, piece]);
    expect(parts.length, greaterThan(3));
    expect(parts.join(' '), source);
    for (final item in parts) {
      expect(source, contains(item));
    }
  });
}
