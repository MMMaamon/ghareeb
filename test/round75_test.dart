import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/local/world.dart';

void main() {
  test('Editorial rotation covers a hundred different dilemmas in UTC', () {
    final start = DateTime.utc(2026, 12, 21);
    final keys = <String>{};
    final prompts = <String>{};
    expect(officialRounds75.length, 100);
    expect(placeRounds69.length, 104);
    expect(starterRounds69.keys, ['friend', 'work', 'trust', 'street']);
    for (var i = 0; i < 100; i++) {
      final day = start.add(Duration(days: i));
      final key = dailyRound75(day);
      expect(keys.add(key), isTrue);
      expect(key, dailyRound75(day.add(const Duration(hours: 23))));
      expect(key, dailyRound75(day.add(const Duration(days: 100))));
      expect(
        starterRounds69.containsKey(dailyRound75(day, arabic: false)),
        isTrue,
      );
      final row = officialRounds75[key]!;
      expect(prompts.add(row.prompt), isTrue);
      expect(row.choices.toSet(), hasLength(4));
      expect(row.choices.last, 'تصرف تاني');
      expect(row.prompt.runes.length, inInclusiveRange(12, 360));
      expect(placeDetails71[key]!.runes.length, inInclusiveRange(12, 240));
      expect(editorialOrder75(key).first, key);
      expect(editorialOrder75(key).toSet().length, 100);
    }
  });

  test('New editorial rounds remain empty until a participant answers', () {
    final (a, b) = LocalWorld.pair69();
    const key = 'official100';
    final answer = {
      'op': 'place69',
      'task': 'answer',
      'scenario': key,
      'vote': 3,
      'action': 'هقابله عشان نتكلم في الموضوع.',
      'why': 'عشان مفيش حاجة تضيع من كلامنا.',
    };
    a.mutate({...answer, 'viewer': a.viewer});
    expect(
      (a.placeView69()['rounds'] as Map<String, dynamic>)[key],
      hasLength(1),
    );
    expect((b.placeView69()['rounds'] as Map<String, dynamic>)[key], isNull);
    b.mutate({...answer, 'viewer': b.viewer});
    expect(
      (b.placeView69()['rounds'] as Map<String, dynamic>)[key],
      hasLength(2),
    );
    expect(
      (b.placeView69()['details71'] as Map<String, dynamic>)[key],
      placeDetails71[key],
    );
  });
}
