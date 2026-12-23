import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  testWidgets(
    'Returning from a reply keeps author filters and reading position',
    (t) async {
      await launch(t, 320, scale: 1.35);
      await press(t, key('author-name-t0'));
      await press(t, key('author-topic-work'));
      await press(t, key('author-replies'));
      t.view.physicalSize = const Size(320, 540);
      await t.pumpAndSettle();
      final reply = key('author-entry-t0-r2');
      await t.ensureVisible(reply);
      await t.pumpAndSettle();
      final before = t.getTopLeft(reply).dy;
      expect(t.getTopLeft(key('author-cover')).dy, lessThan(0));
      await t.tap(reply);
      await t.pumpAndSettle();
      expect(
        t.widget<ThreadPage>(find.byType(ThreadPage)).focusReplyId,
        't0-r2',
      );
      await _back(t);
      expect(key('author-page'), findsOneWidget);
      expect(key('author-entry-t0'), findsNothing);
      expect(key('author-entry-t3-r0'), findsNothing);
      expect(t.getTopLeft(reply).dy, closeTo(before, 1));
      await _back(t);
      expect(key('author-page'), findsNothing);
      expect(key('create'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Returning by the same byline reuses the filtered profile', (
    t,
  ) async {
    await launch(t, 1280);
    await press(t, key('author-name-t0'));
    await press(t, key('author-posts'));
    final profile = t.element(key('author-page'));
    await press(t, key('author-entry-t0'));
    await press(t, key('author-name-t0'));
    expect(t.element(key('author-page')), same(profile));
    expect(key('author-entry-t0-r2'), findsNothing);
    expect(find.byType(ThreadPage, skipOffstage: false), findsNothing);
    await _back(t);
    expect(key('discussion-link-t0'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Different authors can link back to a discussion without a loop',
    (t) async {
      await launch(t, 1280);
      await press(t, key('discussion-link-t0'));
      final original = t.state(find.byType(ThreadPage));
      await press(t, key('author-name-t0'));
      await press(t, key('author-entry-t3-r0'));
      expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't3');
      await press(t, key('author-name-t3'));
      await press(t, key('author-entry-t0-r1'));
      expect(t.state(find.byType(ThreadPage)), same(original));
      expect(find.byType(ThreadPage, skipOffstage: false), findsOneWidget);
      expect(
        t
            .widgetList<EntryCard>(find.byType(EntryCard))
            .singleWhere((row) => row.highlighted)
            .post
            .id,
        't0-r1',
      );
      await _back(t);
      expect(key('author-page'), findsNothing);
      expect(key('discussion-link-t0'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('A covered author page stays revoked after a block and unblock', (
    t,
  ) async {
    await launch(t, 390);
    final scope = ProviderScope.containerOf(
      t.element(key('create')),
      listen: false,
    );
    await press(t, key('author-name-t0'));
    await press(t, key('author-entry-t0'));
    final controller = scope.read(communityProvider.notifier);
    await controller.block('m1', true);
    await controller.block('m1', false);
    await t.pumpAndSettle();
    await _back(t);
    expect(key('author-unavailable'), findsOneWidget);
    expect(key('author-portrait'), findsNothing);
    expect(key('author-entry-t0'), findsNothing);
    await _back(t);
    await press(t, key('author-name-t0'));
    expect(key('author-unavailable'), findsNothing);
    expect(key('author-entry-t0'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Counts reflect the selected topic and the empty tab can recover',
    (t) async {
      await launch(t, 320, scale: 2);
      await press(t, key('author-name-t0'));
      void expectCount(String kind, int amount) {
        final label = key('author-count-$kind');
        final localizations = MaterialLocalizations.of(t.element(label));
        expect(t.widget<Text>(label).data, localizations.formatDecimal(amount));
      }

      await press(t, key('author-topic-work'));
      expectCount('posts', 1);
      expectCount('replies', 1);
      expectCount('all', 2);
      await press(t, key('author-topic-money'));
      await press(t, key('author-posts'));
      expectCount('posts', 0);
      await press(t, key('author-reset-kind'));
      expect(key('author-entry-t3-r0'), findsOneWidget);
      expect(key('author-entry-t0'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
