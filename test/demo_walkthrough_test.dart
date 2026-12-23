import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/discovery/suggestion_card.dart';
import 'package:ghareeb/discovery/training_repository.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  test(
    'all 27 comparable paths lead to evidence from fixed eligible profiles',
    () {
      for (final first in ['a', 'b', 'c']) {
        for (final second in ['a', 'b', 'c']) {
          for (final third in ['a', 'b', 'c']) {
            final trial = TrainingRepository();
            trial.choose(0, 'unknown');
            expect(trial.step, 0);
            trial.choose(0, first);
            trial.choose(0, first);
            expect(trial.step, 1);
            trial.choose(1, second);
            expect(trial.suggestions, isEmpty);
            trial.choose(2, third);
            expect(trial.suggestions, isNotEmpty);
            for (final result in trial.suggestions) {
              expect(result.memberId, isNot(anyOf('blocked', 'private')));
              final choices = trainingPeople[result.memberId]!.choices;
              final picked = '$first$second$third';
              final same = [
                for (var i = 0; i < picked.length; i++)
                  if (picked[i] == choices[i]) trainingScenarios[i].title,
              ];
              expect(same.length, greaterThanOrEqualTo(2));
              expect(same, containsAll([result.title, result.alsoAgreed]));
            }
          }
        }
      }
    },
  );

  testWidgets('closing halfway or finishing leaves all device data intact', (
    tester,
  ) async {
    final db = await launch(tester, 320, scale: 1.35);
    final before = await db.load();
    Map<String, Object?> snapshot() => {
      for (final key in db.prefs.getKeys()) key: db.prefs.get(key),
    };
    final original = snapshot();
    await press(tester, key('start-walkthrough'));
    expect(find.text('محاكاة «شبهك»'), findsOneWidget);
    await press(tester, key('training-0-b'));
    await press(tester, key('exit-walkthrough'));
    expect(snapshot(), equals(original));
    await press(tester, key('start-walkthrough'));
    await press(tester, key('training-0-a'));
    await press(tester, key('training-1-b'));
    await press(tester, key('training-2-c'));
    expect(find.byType(SuggestionCard), findsOneWidget);
    expect(find.text('شخصية وهمية'), findsOneWidget);
    await press(tester, key('finish-walkthrough'));
    await db.prefs.reload();
    expect(snapshot(), equals(original));
    expect(await db.load(), equals(before));
    expect(key('scenario-open'), findsOneWidget);
  });

  testWidgets(
    'other never qualifies, explains the threshold and can be retried',
    (tester) async {
      await launch(tester, 1280);
      await press(tester, key('start-walkthrough'));
      await press(tester, key('training-0-a'));
      await press(tester, key('training-1-a'));
      await press(tester, key('training-2-other'));
      expect(find.byType(SuggestionCard), findsNothing);
      expect(find.textContaining('مش بيدخل في المقارنة'), findsOneWidget);
      await press(tester, key('restart-walkthrough'));
      expect(key('training-0-a'), findsOneWidget);
      await press(tester, key('exit-walkthrough'));
      expect(key('scenario-open'), findsOneWidget);
    },
  );
}
