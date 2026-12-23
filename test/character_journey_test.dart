import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  for (final (size, scale, dark) in const [
    (Size(390, 844), 1.0, false),
    (Size(1280, 900), 1.0, false),
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, true),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Read a response, then meet the writer at $variant', (t) async {
      await mountReview(t, size, scale, dark);
      await press(t, key('identity-preview'));
      await saveReview(t, 'sample-$variant');
      await press(t, key('close-identity-preview'));
      await press(t, key('face-2'));
      await t.enterText(key('birth'), '15041995');
      await press(t, key('enter'));
      final scope = ProviderScope.containerOf(
        t.element(key('daily-question')),
        listen: false,
      );
      final day = scope.read(communityProvider).value!.scenario!;
      expect(find.text(day.scenario.question), findsOneWidget);
      expect(key('scenario-open').hitTestable(), findsOneWidget);
      await saveReview(t, 'first-feed-$variant');
      await press(t, key('scenario-open'));
      await press(t, key('scenario-option-${day.scenario.options.keys.first}'));
      await saveReview(t, 'choice-form-$variant');
      await press(t, key('scenario-preview'));
      await press(t, key('scenario-confirm'));
      final board = scope.read(communityProvider).value!;
      final sample = board.scenario!.others.firstWhere(
        (answer) =>
            board.threads.any((post) => post.authorId == answer.authorId),
      );
      final more = key('scenario-author-${sample.id}');
      await Scrollable.ensureVisible(t.element(more), alignment: .55);
      await t.pumpAndSettle();
      expect(more.hitTestable(), findsOneWidget);
      await saveReview(t, 'perspectives-$variant');
      await press(t, more);
      final name = board.members[sample.authorId]!.name;
      expect(key('encounter-reader'), findsOneWidget);
      expect(find.text(name), findsNothing);
      expect(
        t.widget<Text>(key('encounter-choice')).data,
        contains(day.scenario.options[sample.optionId]!),
      );
      final response = t.widget<Text>(key('encounter-response')).data;
      await saveReview(t, 'encounter-$variant');
      await press(t, key('encounter-next'));
      expect(t.widget<Text>(key('encounter-response')).data, isNot(response));
      expect(find.text(name), findsNothing);
      await saveReview(t, 'encounter-next-$variant');
      await press(t, key('encounter-reveal'));
      expect(key('author-page'), findsOneWidget);
      expect(find.text(name), findsWidgets);
      await saveReview(t, 'from-answer-$variant');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text(name), findsNothing);
      await press(t, key('encounter-previous'));
      expect(t.widget<Text>(key('encounter-response')).data, response);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(more.hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
