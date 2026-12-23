import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/post_artwork.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';

import 'widget_helpers.dart';

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('create')), listen: false);

Future<void> _history(WidgetTester t) async {
  await t.pumpAndSettle();
  await press(t, find.text('شخصيتي'));
  await press(t, key('profile-history'));
  expect(key('profile-history-page'), findsOneWidget);
}

Future<void> _search(WidgetTester t, String text) async {
  await t.enterText(key('profile-history-search'), text);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  for (final width in [320.0, 1280.0]) {
    testWidgets(
      'Profile timeline restores the filter and Arabic query at $width',
      (t) async {
        await launch(t, width, scale: width == 320 ? 1.35 : 1);
        final scope = _scope(t);
        final controller = scope.read(communityProvider.notifier);
        const post = 'أبدأ شغل جديد إزاي؟';
        const reply = 'ابدأ بخطوة صغيرة كل يوم';
        await controller.publish('work', 'ask', post, illustrated: true);
        await controller.publish('work', 'reply', reply, parent: 't0');
        final board = scope.read(communityProvider).requireValue;
        final ownReply = board.replies['t0']!.singleWhere(
          (e) => e.body == reply,
        );
        await _history(t);
        expect(
          Directionality.of(t.element(key('profile-history-page'))),
          TextDirection.rtl,
        );
        await press(t, key('profile-history-posts'));
        expect(find.byType(PostArtwork), findsOneWidget);
        expect(find.text(reply), findsNothing);
        await press(t, key('profile-history-replies'));
        expect(find.text(post), findsNothing);

        // A parent's title is context only, even if a matching reply is visible.
        await _search(t, 'أغيّر مجالي');
        expect(key('profile-history-empty'), findsOneWidget);
        const query = 'يـوم أبْدأ';
        await _search(t, query);
        expect(find.text(reply), findsOneWidget);
        await press(t, find.text(reply));
        final thread = t.widget<ThreadPage>(find.byType(ThreadPage));
        expect(thread.id, 't0');
        expect(thread.focusReplyId, ownReply.id);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        final input = t.widget<TextField>(key('profile-history-search'));
        expect(input.controller!.text, query);
        await press(t, key('profile-history-back'));
        expect(input.controller!.text, isEmpty);
        expect(find.text(reply), findsOneWidget);
        expect(find.text(post), findsNothing);
        await controller.block('m1', true);
        await t.pumpAndSettle();
        expect(find.text(reply), findsNothing);
        expect(key('profile-history-empty'), findsOneWidget);
        await press(t, find.text('عرض الكل'));
        expect(find.byType(PostArtwork), findsOneWidget);
        await press(t, key('profile-history-back'));
        expect(key('profile-list'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('Timeline scroll is retained while opening a contribution', (
    t,
  ) async {
    await launch(t, 390);
    final controller = _scope(t).read(communityProvider.notifier);
    for (var i = 0; i < 7; i++) {
      await controller.publish(
        'work',
        'reply',
        'خطوة جديدة كل يوم $i',
        parent: 't0',
      );
    }
    await _history(t);
    final list = key('profile-history-list');
    await t.drag(list, const Offset(0, -510));
    await t.pumpAndSettle();
    final item = find
        .descendant(
          of: list,
          matching: find.textContaining('خطوة جديدة كل يوم'),
        )
        .hitTestable()
        .first;
    final y = t.getTopLeft(item).dy;
    final label = t.widget<Text>(item).data!;
    await t.tap(item);
    await t.pumpAndSettle();
    expect(find.byType(ThreadPage), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text(label)).dy, closeTo(y, 1));
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Empty timeline and ended sessions hide the private query at 200%',
    (t) async {
      final db = await launch(t, 320, scale: 2);
      final controller = _scope(t).read(communityProvider.notifier);
      await _history(t);
      expect(key('profile-history-empty'), findsOneWidget);
      await _search(t, 'كلمات تخصني');
      expect(key('profile-history-clear'), findsOneWidget);
      await db.eraseDeviceData(await db.deviceData());
      await controller.refresh();
      await t.pumpAndSettle();
      expect(key('profile-history-search'), findsNothing);
      expect(find.text('انتهت الجلسة.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
