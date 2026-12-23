import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/following.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/styles/appearance.dart';

import 'widget_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  for (final width in [320.0, 1280.0]) {
    testWidgets('member activity links to visible discussions at $width', (
      t,
    ) async {
      await launch(t, width, scale: width == 320 ? 1.35 : 1);
      final scope = ProviderScope.containerOf(
        t.element(key('create')),
        listen: false,
      );
      final controller = scope.read(communityProvider.notifier);
      await controller.publish('work', 'ask', 'أبدأ شغل جديد إزاي؟');
      await controller.publish(
        'work',
        'reply',
        'ابدأ بخطوة صغيرة كل يوم',
        parent: 't0',
      );
      await scope.read(followedProvider.notifier).save({'life', 'mind'});
      if (width == 320) {
        await scope.read(appearanceProvider.notifier).change(ThemeMode.dark);
      }
      await t.pumpAndSettle();
      await press(t, find.text('شخصيتي'));
      void checkCount(String tab, int n) {
        final control = key('profile-$tab');
        final number = MaterialLocalizations.of(
          t.element(control),
        ).formatDecimal(n);
        expect(
          find.descendant(of: control, matching: find.text(number)),
          findsOneWidget,
        );
        expect(t.getSize(control).shortestSide, greaterThanOrEqualTo(48));
      }

      final member = scope.read(communityProvider).requireValue.me!;
      expect(key('profile-portrait'), findsOneWidget);
      final tag = t.widget<Text>(key('profile-public-tag'));
      expect(tag.data, '#${member.name.split(' ').last}');
      expect(
        find.descendant(
          of: key('profile-list'),
          matching: find.text(member.name),
        ),
        findsOneWidget,
      );
      final board = scope.read(communityProvider).requireValue;
      final ownPost = board.threads.firstWhere((e) => e.authorId == member.id);
      expect(key('reading-toggle-${ownPost.id}'), findsOneWidget);
      checkCount('posts', 1);
      checkCount('replies', 1);
      checkCount('communities', 2);
      expect(find.text('أبدأ شغل جديد إزاي؟'), findsOneWidget);
      expect(find.text('ابدأ بخطوة صغيرة كل يوم'), findsNothing);
      await press(t, key('profile-replies'));
      expect(find.text('أبدأ شغل جديد إزاي؟'), findsNothing);
      final thread = scope.read(communityProvider).requireValue;
      final ownReply = thread.replies['t0']!.firstWhere(
        (e) => e.authorId == member.id,
      );
      expect(key('reading-toggle-${ownReply.id}'), findsOneWidget);
      final authorName = thread.members[thread.entries['t0']!.authorId]!.name;
      expect(find.text('ردّ على $authorName'), findsOneWidget);
      await press(t, find.text('ابدأ بخطوة صغيرة كل يوم'));
      final page = t.widget<ThreadPage>(find.byType(ThreadPage));
      expect(page.id, 't0');
      expect(page.focusReplyId, isNotNull);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await controller.block('m1', true);
      await t.pumpAndSettle();
      checkCount('replies', 0);
      expect(find.text('ردّ على $authorName'), findsNothing);
      expect(find.text('ابدأ بخطوة صغيرة كل يوم'), findsNothing);
      await press(t, key('profile-posts'));
      expect(find.text('أبدأ شغل جديد إزاي؟'), findsOneWidget);
      await press(t, key('profile-privacy'));
      expect(key('discovery-toggle').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('manage followed topics from profile', (t) async {
    await launch(t, 390);
    await press(t, find.text('شخصيتي'));
    await press(t, key('profile-communities'));
    await press(t, key('follow-work'));
    await press(t, key('save-topics'));
    expect(
      t.widget<EntryCard>(find.byType(EntryCard).first).post.topic,
      'work',
    );
    expect(key('profile-list'), findsNothing);
  });
}
