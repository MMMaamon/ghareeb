import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/compose.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/post_intent.dart';
import 'package:ghareeb/ghareeb_app.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);
  final toggle = key('reply-context-toggle');
  final quote = key('reply-context-text');
  final check = key('reply-context-check');
  final field = key('post-body');

  ProviderContainer session(WidgetTester t) =>
      ProviderScope.containerOf(t.element(key('create')), listen: false);

  Future<void> open(WidgetTester t, String root, {String? reply}) async {
    final board = session(t).read(communityProvider).requireValue;
    unawaited(
      compose(
        t.element(key('create')),
        parent: board.entries[root]!,
        replyTo: reply,
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('Opt-in review preserves the draft and its selection at 200%', (
    t,
  ) async {
    await launch(t, 320, scale: 2);
    final scope = session(t);
    final post = scope.read(communityProvider).requireValue.entries['t1']!;
    await open(t, post.id);
    expect(quote, findsNothing);
    expect(t.getSize(toggle).height, greaterThanOrEqualTo(48));
    await press(t, toggle);
    final full = t.widget<Text>(quote);
    expect(full.data, post.body);
    expect(full.maxLines, isNull);
    expect(full.textDirection, TextDirection.rtl);
    expect(check, findsNothing);
    const draft = 'شدّني إنك قلت اللي محتاجه بوضوح.';
    await t.enterText(field, draft);
    await t.pumpAndSettle();
    final edit = t.widget<TextField>(field).controller!;
    edit.selection = const TextSelection.collapsed(offset: 3);
    final before = edit.value;
    expect(
      t.widget<Text>(check).data,
      postIntentsEnabled
          ? 'ردّي بيبيّن إني سمعت من غير ما أقدّم نصيحة؟'
          : 'ردّي على اللي اتقال فعلًا ولا على حاجة افترضتها؟',
    );
    await press(t, toggle);
    expect(check, findsNothing);
    expect(quote, findsNothing);
    expect(edit.value, before);
    await press(t, toggle);
    expect(edit.value, before);
    await press(t, key('publish'));
    expect(
      scope.read(communityProvider).requireValue.replies['t1']!.last.body,
      draft,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Directed review quotes that comment, separately from the root preference',
    (t) async {
      await launch(t, 390);
      final scope = session(t);
      final board = scope.read(communityProvider).requireValue;
      final target = board.entries['t0-r2']!;
      await open(t, 't0', reply: target.id);
      const message = 'هتجرب الفكرة دي إمتى؟';
      await t.enterText(field, message);
      await t.pumpAndSettle();
      expect(check, findsNothing);
      await press(t, toggle);
      expect(t.widget<Text>(quote).data, target.body);
      final dialog = find.byType(Dialog);
      expect(
        find.descendant(
          of: dialog,
          matching: find.text(board.entries['t0']!.body),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: dialog,
          matching: find.text(board.entries[target.replyTo]!.body),
        ),
        findsNothing,
      );
      expect(
        t.widget<Text>(check).data,
        'ردّي على اللي اتقال فعلًا ولا على حاجة افترضتها؟',
      );
      await press(t, key('publish'));
      final sent = scope
          .read(communityProvider)
          .requireValue
          .replies['t0']!
          .last;
      expect(sent.replyTo, target.id);
      expect(sent.body, message);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'A rapid block and unblock revokes the open source and stale submit',
    (t) async {
      await launch(t, 390);
      final scope = session(t);
      final controller = scope.read(communityProvider.notifier);
      await open(t, 't0', reply: 't0-r1');
      await press(t, toggle);
      await t.enterText(field, 'شكرًا لك.');
      await t.pumpAndSettle();
      final submit = t.widget<FilledButton>(key('publish')).onPressed!;
      await controller.block('m5', true);
      await controller.block('m5', false);
      await t.pumpAndSettle();
      submit();
      await t.pumpAndSettle();
      expect(quote, findsNothing);
      expect(toggle, findsNothing);
      expect(check, findsNothing);
      expect(t.widget<FilledButton>(key('publish')).onPressed, isNull);
      expect(
        scope.read(communityProvider).requireValue.replies['t0'],
        hasLength(3),
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Withdrawing an exact reply removes expanded context, never falling back to the post',
    (t) async {
      await launch(t, 390);
      final scope = session(t);
      final controller = scope.read(communityProvider.notifier);
      await controller.publish('work', 'reply', 'تجربة مؤقتة', parent: 't0');
      await t.pumpAndSettle();
      final mine = scope
          .read(communityProvider)
          .requireValue
          .replies['t0']!
          .last;
      await open(t, 't0', reply: mine.id);
      await press(t, toggle);
      expect(t.widget<Text>(quote).data, mine.body);
      await controller.withdraw(mine);
      await t.pumpAndSettle();
      expect(quote, findsNothing);
      expect(toggle, findsNothing);
      expect(find.text('المشاركة لم تعد متاحة.'), findsOneWidget);
      expect(t.widget<FilledButton>(key('publish')).onPressed, isNull);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'An old editor loses all private text after a repository change',
    (t) async {
      final db = await launch(t, 390);
      final scope = ProviderScope.containerOf(
        t.element(find.byType(GhareebApp)),
        listen: false,
      );
      await open(t, 't0');
      await press(t, toggle);
      await t.enterText(field, 'لسه بكتب.');
      await t.pumpAndSettle();
      final stalePublish = t.widget<FilledButton>(key('publish')).onPressed!;
      final before = (await db.load())['posts'];
      scope.updateOverrides([
        repositoryProvider.overrideWithValue(DemoRepository(db.prefs)),
        localStoreProvider.overrideWithValue(db.prefs),
      ]);
      await scope.read(communityProvider.future);
      stalePublish();
      await t.pumpAndSettle();
      expect((await db.load())['posts'], before);
      expect(quote, findsNothing);
      expect(toggle, findsNothing);
      expect(check, findsNothing);
      expect(field, findsNothing);
      expect(find.text('لسه بكتب.'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Writing a new post has no reply reminder', (t) async {
    await launch(t, 390);
    await press(t, key('create'));
    await t.enterText(field, 'فكرة لبكرة');
    await t.pumpAndSettle();
    expect(toggle, findsNothing);
    expect(check, findsNothing);
    expect(t.takeException(), isNull);
  });
}
