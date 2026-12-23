import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/scenarios/scenario.dart';
import 'package:ghareeb/scenarios/visibility.dart';

void main() {
  test('Fourteen stable prompts with two different examples per day', () {
    expect(scenarios, hasLength(14));
    expect(scenarios.map((s) => s.id).toSet(), hasLength(14));
    final members = <String>{};
    for (final (index, scenario) in scenarios.indexed) {
      final day = dayIdFor(DateTime(2026, 12, 17 + index));
      expect(scenarioForDay(day), same(scenario));
      expect(scenario.options, hasLength(4));
      expect(scenario.options.values.toSet(), hasLength(4));
      expect(scenario.options['other'], 'تصرّف تاني');
      expect(scenario.question, endsWith('؟'));
      final examples = sampleAnswers(day);
      expect(examples, hasLength(2));
      expect(examples.map((a) => a.id).toSet(), hasLength(2));
      expect(examples.map((a) => a.optionId).toSet(), hasLength(2));
      for (final answer in examples) {
        expect(answer.dayId, day);
        expect(answer.authorId, matches(r'^m[0-7]$'));
        members.add(answer.authorId);
        expect(scenario.options, contains(answer.optionId));
        expect(answer.optionId, isNot('other'));
        expect(answer.note, isNotEmpty);
        expect(answer.note.runes.length, lessThanOrEqualTo(280));
        expect(answer.note, isNot(matches(r'[@٠-٩0-9]|https?:')));
        expect(ScenarioAnswer.fromJson(answer.toJson()).id, answer.id);
      }
    }
    expect(members, hasLength(8));
  });

  test('Calendar rotation preserves the original week before cutover', () {
    for (final date in [
      DateTime(2024, 2, 29),
      DateTime(2026, 12, 31),
      DateTime(2027, 4, 29),
    ]) {
      final day = dayIdFor(date);
      final next = dayIdFor(
        DateTime(date.year, date.month, date.day + (date.year < 2026 ? 7 : 14)),
      );
      expect(scenarioForDay(day), same(scenarioForDay(next)));
      expect(sampleAnswers(day).first.id, isNot(sampleAnswers(next).first.id));
    }
    expect(scenarioForDay('2026-12-16').id, 'weekend');
    expect(scenarioForDay('2026-12-17').id, 'outing');
    expect(scenarioForDay('2026-12-23').id, 'weekend');
    expect(scenarioForDay('2026-12-24').id, 'listening');
    expect(scenarioForDay('2026-12-30').id, 'garden');
    expect(scenarioForDay('2026-12-31').id, 'outing');
    expect(scenarioForDay('2027-01-07').id, 'listening');
    expect(() => scenarioForDay('2026-02-30'), throwsFormatException);
  });

  test('A stale, fabricated or absent decision cannot unlock a day', () {
    const today = '2026-12-17';
    for (final decision in [
      null,
      sampleAnswers(today).first,
      const ScenarioAnswer(
        dayId: '2026-12-10',
        authorId: 'me',
        optionId: 'ask',
      ),
      const ScenarioAnswer(dayId: today, authorId: 'me', optionId: 'bogus'),
    ]) {
      final view = visibleScenario(today, decision, {});
      expect(view.mine, isNull);
      expect(view.others, isEmpty);
      expect(view.toJson(), isNot(contains('others')));
      expect(
        jsonEncode(view.toJson()),
        isNot(contains(sampleAnswers(today).first.note)),
      );
      final forged = {
        ...view.toJson(),
        'others': [sampleAnswers(today).first.toJson()],
      };
      expect(ScenarioDay.fromJson(forged).others, isEmpty);
    }
  });
}
