import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  final toggle = key('replies-toggle-t0');
  final panel = key('inline-replies-t0');
  final respond = key('inline-respond-t0-r1');
  final editor = key('post-body');
  final thread = find.byType(ThreadPage);
  final older = key('inline-older-t0');
  final fold = key('inline-fold-t0');

  ProviderContainer session(WidgetTester t) =>
      ProviderScope.containerOf(t.element(toggle), listen: false);

  testWidgets(
    'Inline reply keeps the discussion draft and links back to the exact source',
    (t) async {
      await launch(t, 390);
      final scope = session(t);
      const draft = (body: 'فكرة للنقاش كله', topic: 'work', kind: 'reply');
      await scope.read(draftsProvider.notifier).save('t0', draft);
      await t.pumpAndSettle();
      await press(t, toggle);
      expect(t.getSize(respond).shortestSide, greaterThanOrEqualTo(48));
      await press(t, respond);
      expect(thread, findsNothing);
      expect(find.text('ردّ على تعليق'), findsOneWidget);
      expect(t.widget<TextField>(editor).controller!.text, isEmpty);
      expect(key('save-draft'), findsNothing);

      const body = 'هجرّب اقتراحك في أول فرصة، شكراً ليك.';
      await t.enterText(editor, body);
      await press(t, key('publish'));
      expect(scope.read(draftsProvider)['t0'], draft);
      expect(find.byType(SnackBar), findsNothing);
      expect(
        find.descendant(
          of: panel,
          matching: find.text('اتضاف ردّك للنقاش على جهازك.'),
        ),
        findsOneWidget,
      );
      final replies = scope.read(communityProvider).requireValue.replies['t0']!;
      final mine = replies.singleWhere((entry) => entry.body == body);
      expect(mine.replyTo, 't0-r1');
      expect(thread, findsNothing);
      expect(panel, findsOneWidget);
      expect(key('inline-reply-${mine.id}'), findsOneWidget);
      final source = key('inline-source-${mine.id}');
      await press(t, source);
      final page = t.widget<ThreadPage>(thread);
      expect(page.id, 't0');
      expect(page.focusReplyId, 't0-r1');
      await press(t, find.byType(BackButton));
      expect(thread, findsNothing);
      expect(panel, findsOneWidget);
      expect(source, findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Rapid presses open one editor and a blocked target cannot be reopened',
    (t) async {
      await launch(t, 1280);
      final scope = session(t);
      await press(t, toggle);
      final quote = key('inline-source-t0-r2');
      expect(quote, findsOneWidget);
      final open = t.widget<IconButton>(respond).onPressed!;
      open();
      open();
      await t.pumpAndSettle();
      expect(editor, findsOneWidget);
      await scope.read(communityProvider.notifier).block('m5', true);
      await t.pumpAndSettle();
      expect(find.text('المشاركة لم تعد متاحة.'), findsOneWidget);
      expect(t.widget<FilledButton>(key('publish')).onPressed, isNull);
      await press(t, find.byTooltip('إغلاق'));
      expect(editor, findsNothing);
      expect(respond, findsNothing);
      expect(quote, findsNothing);
      expect(key('inline-reply-t0-r2'), findsOneWidget);
      open();
      await t.pumpAndSettle();
      expect(editor, findsNothing);
      expect(thread, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Older replies expand three at a time, keep their order and reset on fold',
    (t) async {
      await launch(t, 390);
      final scope = session(t);
      final notifier = scope.read(communityProvider.notifier);
      for (var i = 0; i < 4; i++) {
        await notifier.publish(
          'work',
          'reply',
          'تجربة شخصية رقم $i',
          parent: 't0',
        );
      }
      await t.pumpAndSettle();
      final entries = scope.read(communityProvider).requireValue.replies['t0']!;
      final rows = entries.reversed
          .map((e) => key('inline-reply-${e.id}'))
          .toList();

      void expectRows(int count) {
        expect(thread, findsNothing);
        for (final (index, row) in rows.indexed) {
          expect(row, index < count ? findsOneWidget : findsNothing);
          if (index > 0 && index < count) {
            expect(
              t.getTopLeft(row).dy,
              greaterThan(t.getTopLeft(rows[index - 1]).dy),
            );
          }
        }
      }

      await press(t, toggle);
      expectRows(3);
      await press(t, older);
      expectRows(6);
      await press(t, older);
      expectRows(7);
      expect(older, findsNothing);
      await press(t, fold);
      expect(panel, findsNothing);
      await press(t, toggle);
      expectRows(3);
      expect(older, findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'An older reply can be answered at 200% on a narrow dark screen',
    (t) async {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await launch(t, 320, scale: 2);
      final scope = session(t);
      await scope
          .read(communityProvider.notifier)
          .publish('work', 'reply', 'هشارك معاكم بتجربتي.', parent: 't0');
      await t.pumpAndSettle();
      await press(t, toggle);
      final answer = key('inline-respond-t0-r0');
      expect(answer, findsNothing);
      await press(t, older);
      expect(Directionality.of(t.element(answer)), TextDirection.rtl);
      await press(t, answer);
      await t.enterText(editor, 'أحب أعرف تفاصيل أكتر عن التجربة.');
      await press(t, key('publish'));
      final latest = scope
          .read(communityProvider)
          .requireValue
          .replies['t0']!
          .last;
      expect(latest.replyTo, 't0-r0');
      expect(key('inline-source-${latest.id}').hitTestable(), findsOneWidget);
      expect(thread, findsNothing);
      expect(panel, findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('An author visit returns to the same expanded comment', (
    t,
  ) async {
    await launch(t, 390);
    await press(t, toggle);
    final byline = key('inline-author-t0-r1');
    final comment = key('inline-reply-t0-r1');
    await t.ensureVisible(byline);
    await t.pumpAndSettle();
    final before = t.getTopLeft(comment);
    final open = t.widget<InkWell>(byline).onTap!;
    open();
    open();
    await t.pumpAndSettle();
    expect(key('author-portrait'), findsOneWidget);
    expect(key('author-entry-t0-r1'), findsOneWidget);
    await press(t, key('author-close'));
    await t.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(t.getTopLeft(comment), before);
    await session(t).read(communityProvider.notifier).block('m5', true);
    await t.pumpAndSettle();
    open();
    await t.pumpAndSettle();
    expect(key('author-portrait'), findsNothing);
    expect(byline, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Compact feed exposes the author, quote, body and answer separately',
    (t) async {
      await launch(t, 320, scale: 1.35);
      t.view.physicalSize = const Size(320, 640);
      await t.pumpAndSettle();
      await press(t, toggle);
      for (final part in ['author', 'source', 'reply', 'respond']) {
        final control = key('inline-$part-t0-r2');
        expect(
          t.getSize(control).shortestSide,
          greaterThanOrEqualTo(48),
          reason: part,
        );
        expect(control.hitTestable(), findsOneWidget, reason: part);
      }
      expect(find.byTooltip('ردّ على ورق 2937'), findsOneWidget);
      expect(t.getSize(key('feed-to-top')), const Size.square(48));
      expect(t.takeException(), isNull);
    },
  );
}
