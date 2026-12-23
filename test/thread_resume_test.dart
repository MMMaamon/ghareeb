import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

Finder get _highlight =>
    find.byWidgetPredicate((w) => w is EntryCard && w.highlighted);

ScrollController _reader(WidgetTester t) => t
    .widget<ListView>(
      find
          .descendant(
            of: find.byType(ThreadPage),
            matching: find.byType(ListView),
          )
          .first,
    )
    .controller!;

Future<ProviderContainer> _open(
  WidgetTester t,
  double width, {
  double scale = 1,
}) async {
  await launch(t, width, scale: scale);
  final scope = ProviderScope.containerOf(
    t.element(key('create')),
    listen: false,
  );
  final post = scope.read(communityProvider).requireValue.entries['t0']!;
  unawaited(ThreadPage.openEntry(t.element(key('create')), post));
  await t.pumpAndSettle();
  return scope;
}

void main() {
  setUpAll(loadFonts);

  testWidgets(
    'Going to the beginning after scrolling keeps a one-step return',
    (t) async {
      await _open(t, 390);
      final reader = _reader(t);
      reader.jumpTo(reader.position.maxScrollExtent);
      await t.pumpAndSettle();
      final before = reader.offset;
      expect(before, greaterThan(0));
      await press(t, find.byTooltip('أول النقاش'));
      expect(reader.offset, 0);
      await press(t, key('thread-resume'));
      expect(reader.offset, closeTo(before, 1));
      expect(key('thread-resume'), findsNothing);
    },
  );

  testWidgets(
    'Latest reply respects reverse order and resume keeps the chosen sort',
    (t) async {
      await _open(t, 1280);
      await press(t, find.byTooltip('ترتيب الردود'));
      await press(t, find.text('الأحدث'));
      await press(t, key('thread-latest'));
      expect(t.widget<EntryCard>(_highlight).post.id, 't0-r2');
      await press(t, key('thread-resume'));
      expect(_highlight, findsNothing);
      expect(find.text('الأحدث'), findsOneWidget);
      expect(key('thread-latest'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'The participant sheet preserves an exact reading position at 200%',
    (t) async {
      await _open(t, 320, scale: 2);
      final reader = _reader(t);
      reader.jumpTo(220);
      await t.pumpAndSettle();
      final before = reader.offset;
      await press(t, key('thread-people'));
      await press(t, key('thread-person-m1'));
      expect(t.widget<EntryCard>(_highlight).post.id, 't0-r2');
      expect(reader.offset, greaterThan(before));
      await press(t, key('thread-resume'));
      expect(reader.offset, closeTo(before, 1));
      expect(_highlight, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Jump to a quoted reply and resume on the original contribution',
    (t) async {
      final scope = await _open(t, 390);
      const response = 'حبيت أقول لك شكرًا، بدأت أول تجربة ليا النهارده.';
      await scope
          .read(communityProvider.notifier)
          .publish('work', 'reply', response, parent: 't0', replyTo: 't0-r0');
      await t.pumpAndSettle();
      await press(t, key('thread-latest'));
      final id = t.widget<EntryCard>(_highlight).post.id;
      final source = key('source-$id');
      await t.ensureVisible(source);
      await t.pumpAndSettle();
      final before = _reader(t).offset;
      await t.tap(source);
      await t.pumpAndSettle();
      expect(t.widget<EntryCard>(_highlight).post.id, 't0-r0');
      await press(t, key('thread-resume'));
      expect(_reader(t).offset, closeTo(before, 1));
      expect(t.widget<EntryCard>(_highlight).post.id, id);
      expect(find.text(response).hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'Hidden source clears the temporary position even after immediate unblock',
    (t) async {
      final scope = await _open(t, 1280);
      await press(t, key('thread-side-person-m0'));
      await press(t, key('thread-side-person-m1'));
      expect(key('thread-resume'), findsOneWidget);
      final controller = scope.read(communityProvider.notifier);
      await controller.block('m0', true);
      await controller.block('m0', false);
      await t.pumpAndSettle();
      expect(key('thread-resume'), findsNothing);
      expect(key('thread-latest'), findsOneWidget);
      await press(t, key('thread-latest'));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(ThreadPage), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
