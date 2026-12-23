import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/following.dart';
import 'package:ghareeb/community/navigation.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/styles/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets('Choose communities, cancel, then clear at $width', (t) async {
      await launch(t, width, scale: width == 320 ? 1.35 : 1);
      final scope = ProviderScope.containerOf(
        t.element(key('create')),
        listen: false,
      );
      await press(t, find.text('مجتمعاتي'));
      await press(t, key('follow-work'));
      await press(t, key('follow-mind'));
      await press(t, key('save-topics'));
      expect(scope.read(followedProvider), {'work', 'mind'});
      expect(scope.read(navigationProvider).following, isTrue);
      expect(
        t.widget<EntryCard>(find.byType(EntryCard).first).post.topic,
        'work',
      );
      await press(t, find.byTooltip('إدارة المجتمعات'));
      await press(t, key('follow-work'));
      await press(t, find.byTooltip('إغلاق'));
      expect(scope.read(followedProvider), {'work', 'mind'});
      await press(t, find.byTooltip('إدارة المجتمعات'));
      await press(t, key('follow-mind'));
      await press(t, key('follow-work'));
      await press(t, key('save-topics'));
      expect(scope.read(followedProvider), isEmpty);
      expect(scope.read(navigationProvider).following, isFalse);
      expect(find.text('ساحة النقاش'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  test(
    'Reload restores only known topics and bookmarks for this installation',
    () async {
      SharedPreferences.setMockInitialValues({
        'ghareeb.topics.me': <String>['expired', 'life'],
      });
      final preferences = await SharedPreferences.getInstance();
      final repo = DemoRepository(preferences);
      await repo.mutate('gh_join', {
        'p_avatar': 1,
        'p_alias': aliases[1],
        'p_birth': '1995-09-09',
      });
      Future<ProviderContainer> open(String prefix) async {
        final scope = ProviderContainer(
          overrides: [
            repositoryProvider.overrideWithValue(repo),
            localStoreProvider.overrideWithValue(preferences),
            memberStoragePrefixProvider.overrideWithValue(prefix),
          ],
        );
        addTearDown(scope.dispose);
        await scope.read(communityProvider.future);
        return scope;
      }

      final first = await open('ghareeb');
      expect(first.read(followedProvider), {'life'});
      await first.read(followedProvider.notifier).save({
        'relations',
        'invalid',
      });
      await first.read(appearanceProvider.notifier).change(ThemeMode.dark);
      final saved = first.read(savedProvider.notifier);
      await Future.wait([
        saved.toggle('t0'),
        saved.toggle('t0'),
        saved.toggle('t2'),
      ]);
      await preferences.reload();
      final other = await open('unrelated');
      expect(other.read(followedProvider), isEmpty);
      expect(other.read(savedProvider), isEmpty);
      expect(other.read(appearanceProvider), ThemeMode.system);
      final again = await open('ghareeb');
      expect(again.read(followedProvider), {'relations'});
      expect(again.read(savedProvider), {'t2'});
      expect(again.read(appearanceProvider), ThemeMode.dark);
    },
  );

  testWidgets('Appearance changes without losing navigation or user data', (
    t,
  ) async {
    await launch(t, 320, scale: 1.35);
    await press(t, find.text('شخصيتي'));
    await press(t, find.byTooltip('مظهر التطبيق'));
    await press(
      t,
      find.widgetWithText(CheckedPopupMenuItem<ThemeMode>, 'داكن'),
    );
    expect(
      Theme.of(t.element(find.text('المظهر'))).brightness,
      Brightness.dark,
    );
    await press(t, find.byTooltip('مظهر التطبيق'));
    await press(
      t,
      find.widgetWithText(CheckedPopupMenuItem<ThemeMode>, 'فاتح'),
    );
    expect(
      Theme.of(t.element(find.text('المظهر'))).brightness,
      Brightness.light,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Profile never previews drafts and cannot reopen a blocked discussion',
    (t) async {
      await launch(t, 390);
      final scope = ProviderScope.containerOf(
        t.element(key('create')),
        listen: false,
      );
      final drafts = scope.read(draftsProvider.notifier);
      await drafts.save('t0', (topic: 'work', kind: 'reply', body: 'نص خاص'));
      await drafts.save(null, (
        topic: 'mind',
        kind: 'story',
        body: 'مسودة خاصة',
      ));
      await scope.read(communityProvider.notifier).block('m1', true);
      await t.pumpAndSettle();
      await press(t, find.text('شخصيتي'));
      await press(t, key('my-drafts'));
      expect(find.text('نص خاص'), findsNothing);
      expect(find.text('مسودة خاصة'), findsNothing);
      expect(find.textContaining('إزاي أغيّر مجالي'), findsNothing);
      await press(t, find.text('النقاش مش متاح حاليًا'));
      expect(key('post-body'), findsNothing);
      await press(t, find.text('كمّل مشاركتك'));
      expect(
        t.widget<TextField>(key('post-body')).controller!.text,
        'مسودة خاصة',
      );
      await press(t, find.byTooltip('إغلاق'));
      await press(t, find.byTooltip('حذف المسودة').first);
      await press(t, key('confirm-delete-draft'));
      expect(scope.read(draftsProvider).keys, [null]);
    },
  );
}
