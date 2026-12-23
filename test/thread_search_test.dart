import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/impact/impact.dart';

import 'widget_helpers.dart';

Future<ProviderContainer> _openThread(
  WidgetTester t,
  double width, {
  double scale = 1,
}) async {
  await launch(t, width, scale: scale);
  await press(t, key('discussion-link-t0'));
  return ProviderScope.containerOf(
    t.element(find.byType(ThreadPage)),
    listen: false,
  );
}

void main() {
  setUpAll(loadFonts);
  final open = key('thread-search');
  final sheet = key('thread-search-sheet');
  final query = key('thread-search-query');
  final clear = key('thread-search-clear');
  final close = key('thread-search-close');
  final empty = key('thread-search-empty');
  final first = key('thread-hit-t0-r0');
  final middle = key('thread-hit-t0-r1');
  final last = key('thread-hit-t0-r2');
  final highlight = find.byWidgetPredicate(
    (w) => w is EntryCard && w.highlighted,
  );

  Future<void> search(WidgetTester t, String text) async {
    await t.enterText(query, text);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Arabic spelling, numerals and words match within one reply and its author',
    (t) async {
      await _openThread(t, 1280);
      await press(t, open);
      await search(t, 'نــهر ٧٩٥١ المـبيعات');
      expect(first, findsNothing);
      expect(middle, findsOneWidget);
      expect(last, findsNothing);
      // These words occur in different replies in this same discussion.
      await search(t, 'الشيف العملاء');
      expect(empty, findsOneWidget);
      expect(middle, findsNothing);
      // Neither a root post nor a response to an unrelated post is a result.
      await search(t, 'خمس سنين');
      expect(empty, findsOneWidget);
      await search(t, 'تاني وإحنا بنتكلم');
      expect(empty, findsOneWidget);
      await press(t, clear);
      expect(t.widget<TextField>(query).controller!.text, isEmpty);
      expect(empty, findsNothing);
      expect(first, findsOneWidget);
      expect(middle, findsOneWidget);
      expect(last, findsOneWidget);
      await press(t, close);
      expect(sheet, findsNothing);
      expect(highlight, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Host and personal filters combine with the current text on the live board',
    (t) async {
      final scope = await _openThread(t, 390);
      await press(t, open);
      await press(t, key('thread-filter-host'));
      expect(first, findsNothing);
      expect(middle, findsNothing);
      expect(last, findsOneWidget);
      await press(t, key('thread-filter-mine'));
      expect(empty, findsOneWidget);
      await scope
          .read(communityProvider.notifier)
          .publish('work', 'reply', 'بدأت بفكرة لمشروع صغير.', parent: 't0');
      await t.pumpAndSettle();
      final mine = scope
          .read(communityProvider)
          .requireValue
          .replies['t0']!
          .last;
      final result = key('thread-hit-${mine.id}');
      expect(result, findsOneWidget);
      expect(last, findsNothing);
      await search(t, 'الشيف');
      expect(result, findsNothing);
      expect(empty, findsOneWidget);
      await press(t, key('thread-filter-all'));
      expect(first, findsOneWidget);
      expect(last, findsNothing);
      expect(result, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Results follow the thread order and keep it on return', (
    t,
  ) async {
    await _openThread(t, 1280);
    await press(t, find.byTooltip('ترتيب الردود'));
    await press(t, find.text('الأحدث'));
    await press(t, open);
    expect(t.getTopLeft(last).dy, lessThan(t.getTopLeft(middle).dy));
    expect(t.getTopLeft(middle).dy, lessThan(t.getTopLeft(first).dy));
    await press(t, middle);
    expect(sheet, findsNothing);
    expect(t.widget<EntryCard>(highlight).post.id, 't0-r1');
    await press(t, key('thread-resume'));
    expect(find.text('الأحدث'), findsOneWidget);
    expect(highlight, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'At 200% a hit jumps in place and resumes the exact reading position',
    (t) async {
      await _openThread(t, 320, scale: 2);
      final thread = find.byType(ThreadPage);
      final page = t.state(thread);
      final reader = t
          .widget<ListView>(
            find.descendant(of: thread, matching: find.byType(ListView)).first,
          )
          .controller!;
      reader.jumpTo(220);
      await t.pumpAndSettle();
      final before = reader.offset;
      expect(t.getSize(open).shortestSide, greaterThanOrEqualTo(48));
      await press(t, open);
      expect(Directionality.of(t.element(query)), TextDirection.rtl);
      await search(t, 'الشيف');
      for (final control in [close, clear, first]) {
        expect(t.getSize(control).shortestSide, greaterThanOrEqualTo(48));
      }
      await press(t, first);
      expect(sheet, findsNothing);
      expect(t.state(thread), same(page));
      expect(find.byType(ThreadPage, skipOffstage: false), findsOneWidget);
      expect(t.widget<EntryCard>(highlight).post.id, 't0-r0');
      expect(reader.offset, greaterThan(before));
      await press(t, key('thread-resume'));
      expect(reader.offset, closeTo(before, 1));
      expect(highlight, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Blocking removes search hits and invalidates a tap before the next frame',
    (t) async {
      final scope = await _openThread(t, 1280);
      await press(t, open);
      await search(t, 'العملاء');
      final stale = t.widget<InkWell>(middle).onTap!;
      await scope.read(communityProvider.notifier).block('m5', true);
      stale();
      await t.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(empty, findsOneWidget);
      expect(middle, findsNothing);
      await press(t, clear);
      expect(first, findsOneWidget);
      expect(middle, findsNothing);
      expect(last, findsOneWidget);
      await press(t, close);
      expect(highlight, findsNothing);
      expect(key('thread-resume'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Repeated activation opens one sheet and Back closes only it', (
    t,
  ) async {
    await _openThread(t, 390);
    final activate = t.widget<IconButton>(open).onPressed!;
    activate();
    activate();
    await t.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('thread-search-sheet'), skipOffstage: false),
      findsOneWidget,
    );
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(find.byType(ThreadPage), findsOneWidget);
    expect(highlight, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Ctrl and Command K target only the topmost discussion', (
    t,
  ) async {
    await _openThread(t, 1280);
    final thread = t.state(find.byType(ThreadPage));
    Future<void> shortcut(LogicalKeyboardKey modifier) async {
      await t.sendKeyDownEvent(modifier);
      await t.sendKeyEvent(LogicalKeyboardKey.keyK);
      await t.sendKeyUpEvent(modifier);
      await t.pumpAndSettle();
    }

    for (final modifier in [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.metaLeft,
    ]) {
      await shortcut(modifier);
      expect(sheet, findsOneWidget);
      expect(t.widget<TextField>(query).focusNode!.hasFocus, isTrue);
      await shortcut(modifier);
      expect(
        find.byKey(const ValueKey('thread-search-sheet'), skipOffstage: false),
        findsOneWidget,
      );
      await press(t, close);
      expect(sheet, findsNothing);
      expect(t.state(find.byType(ThreadPage)), same(thread));
    }
    await press(t, find.byType(BackButton));
    expect(key('find-topic-work'), findsNothing);
    expect(key('discussion-link-t0'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Stepping both ways and editing preserves the original reading position',
    (t) async {
      await _openThread(t, 390);
      final reader = t
          .widget<ListView>(
            find
                .descendant(
                  of: find.byType(ThreadPage),
                  matching: find.byType(ListView),
                )
                .first,
          )
          .controller!;
      reader.jumpTo(80);
      await t.pumpAndSettle();
      final origin = reader.offset;
      expect(origin, greaterThan(0));
      await press(t, open);
      await search(t, 'تصميم');
      expect(first, findsOneWidget);
      expect(middle, findsOneWidget);
      expect(last, findsNothing);
      await press(t, first);

      final previous = key('thread-search-previous');
      final next = key('thread-search-next');
      final count = key('thread-search-count');
      void checkResult(int position, String id) {
        final local = MaterialLocalizations.of(t.element(count));
        expect(
          t.widget<Text>(count).data,
          '${local.formatDecimal(position)} من ${local.formatDecimal(2)}',
        );
        expect(t.widget<EntryCard>(highlight).post.id, id);
        expect(t.widget<IconButton>(previous).onPressed == null, position == 1);
        expect(t.widget<IconButton>(next).onPressed == null, position == 2);
      }

      checkResult(1, 't0-r0');
      await press(t, next);
      checkResult(2, 't0-r1');
      await press(t, previous);
      checkResult(1, 't0-r0');
      await press(t, key('thread-search-edit'));
      expect(t.widget<TextField>(query).controller!.text, 'تصميم');
      await press(t, middle);
      checkResult(2, 't0-r1');
      await press(t, key('thread-resume'));
      expect(reader.offset, closeTo(origin, 1));
      expect(count, findsNothing);
      expect(highlight, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'A previous search result cannot commit after the query changes',
    (t) async {
      await _openThread(t, 390);
      await press(t, open);
      await search(t, 'تصميم');
      final stale = t.widget<InkWell>(middle).onTap!;
      await search(t, 'الشيف');
      expect(middle, findsNothing);
      stale();
      await t.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(first, findsOneWidget);
      expect(t.widget<TextField>(query).controller!.text, 'الشيف');
      await press(t, first);
      expect(t.widget<EntryCard>(highlight).post.id, 't0-r0');
      await press(t, key('thread-search-end'));
      expect(open, findsOneWidget);
      expect(key('thread-search-count'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Reaction keeps the result bar, but blocking its author clears it',
    (t) async {
      final scope = await _openThread(t, 390);
      await press(t, open);
      await search(t, 'تصميم');
      await press(t, middle);
      final notifier = scope.read(communityProvider.notifier);
      await notifier.setImpact(
        const ContentRef.reply('t0-r1'),
        ImpactKind.perspective,
      );
      await t.pumpAndSettle();
      expect(key('thread-search-count'), findsOneWidget);
      expect(t.widget<EntryCard>(highlight).post.id, 't0-r1');
      await notifier.block('m5', true);
      await t.pumpAndSettle();
      expect(key('thread-search-count'), findsNothing);
      expect(highlight, findsNothing);
      expect(open, findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Compact search fits above a keyboard with large text', (
    t,
  ) async {
    await _openThread(t, 320, scale: 2);
    await press(t, open);
    addTearDown(t.view.resetViewInsets);
    t.view.viewInsets = const FakeViewPadding(bottom: 545);
    await t.pumpAndSettle();
    await search(t, 'الشيف');
    expect(t.getBottomLeft(query).dy, lessThan(315));
    expect(t.getSize(close).shortestSide, greaterThanOrEqualTo(48));
    expect(t.takeException(), isNull);
    await t.testTextInput.receiveAction(TextInputAction.search);
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(t.widget<EntryCard>(highlight).post.id, 't0-r0');
    expect(t.takeException(), isNull);
  });
}
