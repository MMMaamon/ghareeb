import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/activity_state.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/search.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('create')), listen: false);

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  test('Personal search matches complete Arabic terms within one entry', () {
    expect(contributionMatcher('  ')(''), isTrue);
    expect(contributionMatcher('؟؟؟')('سؤال؟؟؟'), isFalse);
    final matches = contributionMatcher(' ٣ ، إفـادة ');
    expect(matches('استفدت إفَادة كبيرة من 3 تجارب'), isTrue);
    expect(matches('استفدت إفادة كبيرة'), isFalse);
    expect(matches('تجربة ٣'), isFalse);
  });

  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets(
      'Unread jumps consume one receipt and keep the origin at $width',
      (t) async {
        await launch(t, width, scale: width == 320 ? 2 : 1);
        final scope = _scope(t);
        final jump = key('inline-unread-t0');
        await press(t, key('replies-toggle-t0'));
        expect(jump, findsNothing);
        await scope.read(savedProvider.notifier).toggle('t0');
        await t.pumpAndSettle();
        expect(scope.read(readRepliesProvider), isEmpty);
        await press(t, jump);
        expect(
          t.widget<ThreadPage>(find.byType(ThreadPage)).focusReplyId,
          't0-r0',
        );
        expect(scope.read(readRepliesProvider), {'t0-r0'});
        await press(t, key('thread-unread'));
        expect(scope.read(readRepliesProvider), {'t0-r0', 't0-r1'});
        await press(t, key('thread-unread'));
        expect(scope.read(readRepliesProvider), {'t0-r0', 't0-r1', 't0-r2'});
        expect(key('thread-unread'), findsNothing);
        await press(t, key('thread-resume'));
        final highlighted = find.byWidgetPredicate(
          (w) => w is EntryCard && w.highlighted,
        );
        expect(t.widget<EntryCard>(highlighted).post.id, 't0-r0');
        await _back(t);
        expect(key('inline-replies-t0'), findsOneWidget);
        expect(jump, findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('A stale unread button never opens or marks the next response', (
    t,
  ) async {
    await launch(t, 390);
    final scope = _scope(t);
    await press(t, key('bookmark-t0'));
    await press(t, key('replies-toggle-t0'));
    final jump = key('inline-unread-t0');
    final stale = t.widget<IconButton>(jump).onPressed!;
    await scope.read(readRepliesProvider.notifier).mark(['t0-r0']);
    await t.pumpAndSettle();
    stale();
    await t.pumpAndSettle();
    expect(find.byType(ThreadPage), findsNothing);
    expect(scope.read(readRepliesProvider), {'t0-r0'});
    await scope.read(savedProvider.notifier).toggle('t0');
    await t.pumpAndSettle();
    expect(jump, findsNothing);
    expect(t.takeException(), isNull);
  });
  testWidgets('Author contribution returns to author then the original query', (
    t,
  ) async {
    await launch(t, 390);
    await press(t, find.byTooltip('بحث'));
    await t.enterText(key('search'), 'ورق');
    await t.pumpAndSettle();
    await press(t, key('find-author-m1'));
    await press(t, key('author-topic-work'));
    await press(t, key('author-posts'));
    await press(t, key('author-entry-t0'));
    expect(find.byType(ThreadPage), findsOneWidget);
    await _back(t);
    expect(key('author-entry-t0'), findsOneWidget);
    expect(key('author-entry-t0-r2'), findsNothing);
    await _back(t);
    expect(t.widget<TextField>(key('search')).controller!.text, 'ورق');
    expect(key('find-author-m1'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('Reading an author from Activity does not mark an inbox row', (
    t,
  ) async {
    await launch(t, 390);
    final scope = _scope(t);
    await press(t, key('bookmark-t0'));
    await press(t, find.text('النشاط'));
    await press(t, key('activity-unread'));
    await press(t, key('activity-author-t0-r2'));
    await press(t, key('author-entry-t0'));
    expect(find.byType(ThreadPage), findsOneWidget);
    await _back(t);
    await _back(t);
    expect(key('activity-t0-r2'), findsOneWidget);
    expect(scope.read(readRepliesProvider), isEmpty);
    await _back(t);
    expect(key('activity-all'), findsOneWidget);
    await _back(t);
    expect(key('bookmark-t0'), findsOneWidget);
  });
}
