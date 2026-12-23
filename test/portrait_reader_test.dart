import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/identity/avatar.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press, launch;

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('create')), listen: false);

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
    testWidgets(
      'Read one voice across threads and inspect the response to feedback at $variant',
      (t) async {
        await mountReview(t, size, scale, dark);
        await t.enterText(key('birth'), '15041995');
        await press(t, key('enter'));
        final board = _scope(t).read(communityProvider).requireValue;
        await press(t, key('encounter-open'));
        expect(
          t.getSize(key('portrait-open')).height,
          greaterThanOrEqualTo(48),
        );
        await press(t, key('portrait-open'));
        expect(key('portrait-page'), findsOneWidget);
        expect(find.byType(PersonaAvatar), findsNothing);
        final alias = board.members['m5']!.name;
        expect(find.text(alias), findsNothing);
        expect(key('portrait-t0'), findsOneWidget);
        if (size.width > 1000) {
          expect(key('portrait-t4'), findsOneWidget);
          expect(key('portrait-t7'), findsOneWidget);
        }
        await saveReview(t, 'portrait-$variant');
        await press(t, key('portrait-filter'));
        expect(key('portrait-t0'), findsNothing);
        expect(key('portrait-t4'), findsNothing);
        expect(key('portrait-t7'), findsOneWidget);
        final order = ['t7', 't7-r1', 't7-r3', 't7-r4'];
        double y = -1;
        for (final id in order) {
          final line = key('portrait-line-$id');
          expect(t.widget<Text>(line).data, board.entries[id]!.body);
          final current = t.getTopLeft(line).dy;
          expect(current, greaterThan(y));
          y = current;
        }
        expect(key('portrait-line-t7-r5'), findsNothing);
        await saveReview(t, 'portrait-after-$variant');
        await press(t, key('portrait-read-t7'));
        expect(key('portrait-page'), findsNothing);
        expect(
          t.widget<Text>(key('encounter-response')).data,
          board.entries['t7-r1']!.body,
        );
        expect(find.text(alias), findsNothing);
        await press(t, key('portrait-open'));
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(
          t.widget<Text>(key('encounter-response')).data,
          board.entries['t7-r1']!.body,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Blocking a voice revokes the portrait and its previous buttons even after unblock at 200%',
    (t) async {
      await launch(t, 320, scale: 2);
      final controller = _scope(t).read(communityProvider.notifier);
      await press(t, key('encounter-open'));
      await press(t, key('portrait-open'));
      await press(t, key('portrait-filter'));
      final old = t.widget<TextButton>(key('portrait-read-t7')).onPressed!;
      await controller.block('m5', true);
      await t.pumpAndSettle();
      expect(key('portrait-unavailable'), findsOneWidget);
      expect(key('portrait-line-t7-r4'), findsNothing);
      await controller.block('m5', false);
      await t.pumpAndSettle();
      old();
      await t.pumpAndSettle();
      expect(key('portrait-unavailable'), findsOneWidget);
      await press(t, key('portrait-back'));
      expect(key('encounter-unavailable'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Self preview needs two distinct threads and only shows published words',
    (t) async {
      await launch(t, 390);
      final controller = _scope(t).read(communityProvider.notifier);
      final board = _scope(t).read(communityProvider).requireValue;
      final first = board.entries['t0']!;
      final second = board.entries['t7']!;
      await controller.publish(
        first.topic,
        'reply',
        'إيه اللي عطّلك في البداية؟',
        parent: first.id,
      );
      await controller.publish(
        first.topic,
        'reply',
        'تحب نجرّب سوا؟',
        parent: first.id,
      );
      await t.pumpAndSettle();
      await press(t, find.text('شخصيتي'));
      await press(t, key('profile-encounters'));
      expect(key('portrait-open'), findsNothing);
      await controller.publish(
        second.topic,
        'reply',
        'فرحت لك بجد.',
        parent: second.id,
      );
      await t.pumpAndSettle();
      await press(t, key('portrait-open'));
      expect(find.text('مواقفي مع الناس'), findsOneWidget);
      expect(find.text('فرحت لك بجد.'), findsOneWidget);
      expect(key('portrait-filter'), findsNothing);
      expect(key('encounter-reveal'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
