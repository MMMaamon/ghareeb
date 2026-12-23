import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press, launch;

ProviderContainer scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('create')), listen: false);

Future<void> back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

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
    testWidgets('A linked exchange and a different voice at $variant', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      await t.enterText(key('birth'), '15041995');
      await press(t, key('enter'));
      final board = scope(t).read(communityProvider).requireValue;
      final response = board.entries['t0-r1']!;
      final followUp = board.entries['t0-r2']!;
      await press(t, key('encounter-open'));
      expect(key('encounter-followup'), findsOneWidget);
      expect(find.text(response.body), findsOneWidget);
      expect(
        find.descendant(
          of: key('encounter-followup'),
          matching: find.text(followUp.body),
        ),
        findsOneWidget,
      );
      expect(find.text(board.members[response.authorId]!.name), findsNothing);
      await saveReview(t, 'exchange-$variant');
      await press(t, key('encounter-thread'));
      expect(
        t.widget<ThreadPage>(find.byType(ThreadPage)).focusReplyId,
        response.id,
      );
      await back(t);
      expect(find.text(response.body), findsOneWidget);
      await press(t, key('encounter-switch'));
      expect(
        find.descendant(
          of: key('encounter-context'),
          matching: find.text(response.body),
        ),
        findsOneWidget,
      );
      expect(t.widget<Text>(key('encounter-response')).data, followUp.body);
      expect(key('encounter-followup'), findsNothing);
      await press(t, key('encounter-reveal'));
      expect(find.text(board.members[followUp.authorId]!.name), findsWidgets);
      await press(t, key('author-encounters'));
      expect(key('encounter-switch'), findsNothing);
      await press(t, key('encounter-reveal'));
      expect(key('author-page'), findsOneWidget);
      await back(t);
      expect(t.widget<Text>(key('encounter-response')).data, followUp.body);
      expect(t.takeException(), isNull);
    });
    testWidgets('Review while writing and see my reply in context at $variant', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      await t.enterText(key('birth'), '15041995');
      await press(t, key('enter'));
      await press(t, key('quick-reply-t0'));
      await press(t, key('reply-context-toggle'));
      const sample =
          'ممكن تجرّب تصمّم إعلان لحاجة بتبيعها في شغلك. إيه رأيك تبدأ بمنتج تعرفه كويس؟';
      await t.enterText(key('post-body'), sample);
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      await Scrollable.ensureVisible(
        t.element(key('reply-context-check')),
        alignment: .45,
      );
      await t.pumpAndSettle();
      await saveReview(t, 'reply-check-$variant');
      await press(t, key('publish'));
      await press(t, find.text('شخصيتي'));
      await press(t, key('profile-encounters'));
      expect(key('encounter-reveal'), findsNothing);
      expect(key('encounter-switch'), findsNothing);
      expect(t.widget<Text>(key('encounter-response')).data, sample);
      await saveReview(t, 'own-exchange-$variant');
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('A blocked person cannot reappear on the open route at 200%', (
    t,
  ) async {
    await launch(t, 320, scale: 2);
    final container = scope(t);
    final response = container
        .read(communityProvider)
        .requireValue
        .entries['t0-r1']!;
    await press(t, key('encounter-open'));
    final reveal = t.widget<TextButton>(key('encounter-reveal')).onPressed!;
    await press(t, key('encounter-block'));
    await press(t, key('encounter-confirm-block'));
    expect(key('encounter-unavailable'), findsOneWidget);
    expect(find.text(response.body), findsNothing);
    await container
        .read(communityProvider.notifier)
        .block(response.authorId, false);
    await t.pumpAndSettle();
    reveal();
    await t.pumpAndSettle();
    expect(key('author-page'), findsNothing);
    expect(key('encounter-unavailable'), findsOneWidget);
    await back(t);
    await press(t, key('encounter-open'));
    expect(find.text(response.body), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
