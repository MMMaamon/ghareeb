import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

Finder get _focusedReply =>
    find.byWidgetPredicate((w) => w is EntryCard && w.highlighted);

Future<void> _backToFeed(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
  expect(find.byType(ThreadPage), findsNothing);
  expect(key('discussion-link-t0'), findsOneWidget);
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(loadFonts);

  testWidgets('Two activations before the first frame open one discussion', (
    t,
  ) async {
    await launch(t, 390);
    final open = t.widget<TextButton>(key('discussion-link-t0')).onPressed!;
    open();
    open();
    await t.pumpAndSettle();
    expect(find.byType(ThreadPage, skipOffstage: false), findsOneWidget);
    await _backToFeed(t);
  });

  testWidgets('Revisiting a related discussion restores its route and order', (
    t,
  ) async {
    await launch(t, 1280);
    await press(t, key('discussion-link-t0'));
    final first = t.state(find.byType(ThreadPage));
    await press(t, find.byTooltip('ترتيب الردود'));
    await press(t, find.text('الأحدث'));
    await press(t, key('thread-related-t5'));
    expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't5');
    await press(t, key('thread-related-t0'));
    expect(t.state(find.byType(ThreadPage)), same(first));
    expect(find.byType(ThreadPage, skipOffstage: false), findsOneWidget);
    expect(find.text('الأحدث'), findsOneWidget);
    await _backToFeed(t);
  });

  testWidgets('Closing an author twice cannot close the underlying thread', (
    t,
  ) async {
    await launch(t, 390);
    await press(t, key('discussion-link-t0'));
    await press(t, key('author-name-t0'));
    final close = t.widget<IconButton>(key('author-close')).onPressed!;
    close();
    close();
    await t.pumpAndSettle();
    expect(key('author-page'), findsNothing);
    expect(find.byType(ThreadPage), findsOneWidget);
    await _backToFeed(t);
  });

  testWidgets(
    'A hidden reply loses its highlight even after an immediate unblock',
    (t) async {
      await launch(t, 1280);
      await press(t, key('discussion-link-t0'));
      final scope = ProviderScope.containerOf(
        t.element(key('thread-people')),
        listen: false,
      );
      await press(t, key('thread-side-person-m0'));
      expect(t.widget<EntryCard>(_focusedReply).post.id, 't0-r0');
      final controller = scope.read(communityProvider.notifier);
      await controller.block('m0', true);
      await controller.block('m0', false);
      await t.pumpAndSettle();
      expect(key('t0-r0'), findsOneWidget);
      expect(_focusedReply, findsNothing);
      await press(t, key('thread-side-person-m0'));
      expect(t.widget<EntryCard>(_focusedReply).post.id, 't0-r0');
      await press(t, find.byTooltip('أول النقاش'));
      expect(_focusedReply, findsNothing);
    },
  );

  testWidgets('A stale reply link cannot open the parent after blocking', (
    t,
  ) async {
    await launch(t, 390);
    final source = t.element(key('create'));
    final scope = ProviderScope.containerOf(source, listen: false);
    final reply = scope.read(communityProvider).requireValue.entries['t0-r0']!;
    await scope.read(communityProvider.notifier).block('m0', true);
    await t.pumpAndSettle();
    unawaited(ThreadPage.openEntry(t.element(key('create')), reply));
    await t.pumpAndSettle();
    expect(find.byType(ThreadPage), findsNothing);
    expect(t.takeException(), isNull);
  });
}
