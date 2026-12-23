import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'widget_helpers.dart';

Future<ProviderContainer> _open(
  WidgetTester t,
  double width, {
  double scale = 1,
}) async {
  await launch(t, width, scale: scale);
  final context = t.element(key('create'));
  final session = ProviderScope.containerOf(context, listen: false);
  unawaited(
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const ThreadPage('t0'))),
  );
  await t.pumpAndSettle();
  return session;
}

void main() {
  setUpAll(loadFonts);

  testWidgets(
    'A participant has one row and jumps to their newest entry even in reverse order',
    (t) async {
      await _open(t, 320, scale: 2);
      await t.scrollUntilVisible(
        find.byTooltip('ترتيب الردود'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await press(t, find.byTooltip('ترتيب الردود'));
      await press(t, find.text('الأحدث'));
      await press(t, key('thread-people'));
      expect(key('thread-people-sheet'), findsOneWidget);
      expect(key('thread-person-m1'), findsOneWidget);
      await press(t, key('thread-person-m1'));
      expect(key('thread-people-sheet'), findsNothing);
      final focused = find.byWidgetPredicate(
        (w) => w is EntryCard && w.highlighted,
      );
      expect(t.widget<EntryCard>(focused).post.id, 't0-r2');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Open people sheet removes blocked participants and unavailable thread',
    (t) async {
      final session = await _open(t, 390);
      await press(t, key('thread-people'));
      expect(key('thread-person-m0'), findsOneWidget);
      await session.read(communityProvider.notifier).block('m0', true);
      await t.pumpAndSettle();
      expect(key('thread-person-m0'), findsNothing);
      expect(key('thread-person-m1'), findsOneWidget);
      await session.read(communityProvider.notifier).block('m1', true);
      await t.pumpAndSettle();
      expect(key('thread-person-m1'), findsNothing);
      expect(key('thread-person-m5'), findsNothing);
      expect(find.text('النقاش ده مبقاش متاح.'), findsOneWidget);
    },
  );

  testWidgets(
    'Related discussions use the same topic and open a new conversation',
    (t) async {
      await _open(t, 1280);
      expect(key('thread-sidebar'), findsOneWidget);
      expect(key('thread-related-t0'), findsNothing);
      expect(key('thread-related-t1'), findsNothing);
      await press(t, key('thread-side-person-m0'));
      final focused = find.byWidgetPredicate(
        (w) => w is EntryCard && w.highlighted,
      );
      expect(t.widget<EntryCard>(focused).post.id, 't0-r0');
      await press(t, key('thread-related-t5'));
      expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't5');
      await press(t, find.byType(BackButton));
      expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't0');
    },
  );
}
