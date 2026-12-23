import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('create')), listen: false);

Future<void> _open(WidgetTester t, [String id = 't0']) async {
  final post = _scope(t).read(communityProvider).requireValue.entries[id]!;
  unawaited(ThreadPage.openEntry(t.element(key('create')), post));
  await t.pumpAndSettle();
}

ScrollController _scroll(WidgetTester t) => t
    .widget<ListView>(
      find
          .descendant(
            of: find.byType(ThreadPage),
            matching: find.byType(ListView),
          )
          .first,
    )
    .controller!;

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
  expect(find.byType(ThreadPage), findsNothing);
}

Future<double> _read(WidgetTester t) async {
  await _open(t);
  await press(t, key('thread-latest'));
  final offset = _scroll(t).offset;
  expect(offset, greaterThan(64));
  await _back(t);
  return offset;
}

void main() {
  setUpAll(loadFonts);

  testWidgets('Reopening is opt-in and returns to the prior offset', (t) async {
    await launch(t, 390);
    final offset = await _read(t);
    await _open(t);
    expect(_scroll(t).offset, 0);
    await press(t, key('thread-continue'));
    expect(_scroll(t).offset, closeTo(offset, 1));
    expect(key('thread-continue'), findsNothing);
    await press(t, find.byTooltip('أول النقاش'));
    await press(t, key('thread-resume'));
    expect(_scroll(t).offset, closeTo(offset, 1));
  });

  testWidgets('Explicit deep links skip and preserve the checkpoint', (
    t,
  ) async {
    await launch(t, 390);
    await _read(t);
    await _open(t, 't0-r0');
    expect(key('thread-continue'), findsNothing);
    final highlight = find.byWidgetPredicate(
      (w) => w is EntryCard && w.highlighted,
    );
    expect(t.widget<EntryCard>(highlight).post.id, 't0-r0');
    await _back(t);
    await _open(t);
    expect(key('thread-continue'), findsOneWidget);
    expect(highlight, findsNothing);
  });

  testWidgets('A cleared checkpoint stays cleared at large text', (t) async {
    await launch(t, 320, scale: 2);
    await _read(t);
    await _open(t);
    await press(t, key('thread-forget'));
    expect(key('thread-continue'), findsNothing);
    await _back(t);
    await _open(t);
    expect(key('thread-continue'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Block then unblock while away cancels the checkpoint', (
    t,
  ) async {
    await launch(t, 390);
    await _read(t);
    final controller = _scope(t).read(communityProvider.notifier);
    await controller.block('m1', true);
    await controller.block('m1', false);
    await t.pumpAndSettle();
    await _open(t);
    expect(key('thread-continue'), findsNothing);
  });

  testWidgets('Resuming restores reverse order without duplicates', (t) async {
    await launch(t, 390);
    await _open(t);
    await press(t, find.byTooltip('ترتيب الردود'));
    await press(t, find.text('الأحدث'));
    _scroll(t).jumpTo(_scroll(t).position.maxScrollExtent);
    await t.pumpAndSettle();
    await _back(t);
    await _open(t);
    await press(t, key('thread-continue'));
    await press(t, find.byTooltip('أول النقاش'));
    expect(find.text('الأحدث'), findsOneWidget);
    expect(find.byType(ThreadPage, skipOffstage: false), findsOneWidget);
  });
}
