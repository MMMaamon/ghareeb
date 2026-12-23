import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/discovery/matcher.dart';
import 'package:ghareeb/discovery/training_repository.dart';
import 'package:ghareeb/identity/display_alias.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/scenarios/scenario.dart';
import 'package:ghareeb/scenarios/visibility.dart';

void main() {
  final days = List.generate(
    14,
    (offset) => dayIdFor(DateTime(2026, 12, 17 + offset)),
  );

  test(
    'all sample members participate in enough prompts in both positions',
    () {
      final participation = <String, Set<String>>{};
      final first = <String>{}, second = <String>{};
      for (final day in days) {
        final replies = sampleAnswers(day);
        expect(replies, hasLength(2));
        first.add(replies.first.authorId);
        second.add(replies.last.authorId);
        for (final answer in replies) {
          participation
              .putIfAbsent(answer.authorId, () => {})
              .add(answer.scenarioId!);
          expect(answer.translationSource, isNotNull);
        }
      }
      expect(participation, hasLength(8));
      expect(first, containsAll(participation.keys));
      expect(second, containsAll(participation.keys));
      for (final prompts in participation.values) {
        expect(prompts.length, inInclusiveRange(3, 4));
      }
    },
  );

  test(
    'one history can suggest multiple peers without revealing opted-out members',
    () {
      final answers = [
        for (final day in days)
          ScenarioAnswer(
            dayId: day,
            scenarioId: scenarioForDay(day).id,
            authorId: 'me',
            optionId: sampleAnswers(day).first.optionId,
          ),
      ];
      Set<String> suggestions(Set<String> blocked) => demoSuggestions(
        now: DateTime(2026, 12, 30),
        discoverable: true,
        mine: answers,
        blocked: blocked,
      ).map((item) => item.memberId).toSet();
      final found = suggestions({});
      expect(found.length, greaterThan(1));
      expect(found.intersection({'m6', 'm7'}), isEmpty);
      expect(suggestions({found.first}), found.difference({found.first}));
    },
  );

  test('practice names use neutral aliases with distinct training tags', () {
    final names = trainingPeople.values.map((p) => p.name).toSet();
    expect(names, hasLength(trainingPeople.length));
    for (final person in trainingPeople.values) {
      expect(person.name, startsWith(displayAlias(person.avatar)));
      expect(person.name, matches(RegExp(r' [0-9]{3}$')));
    }
  });
}
