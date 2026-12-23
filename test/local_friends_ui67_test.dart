import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:ghareeb/translation/phrases.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

Future<void> _mount(
  WidgetTester t,
  LocalWorld w,
  Size size, {
  double scale = 1,
  bool dark = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  t.platformDispatcher.platformBrightnessTestValue = dark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  SharedPreferences.setMockInitialValues({});
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(temporary: true, world: w),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String id) async {
  final f = key(id);
  expect(f, findsOneWidget, reason: id);
  if (f.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(f), alignment: .4);
    await t.pumpAndSettle();
  }
  expect(f.hitTestable(), findsOneWidget, reason: id);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadReviewFonts();
    await PhraseBook.load();
  });
  testWidgets(
    'A real friend request, explicit acceptance, group invitation and replies across two local personas',
    (t) async {
      final w = LocalWorld.seeded();
      final a = w.examples[0], b = w.examples[1];
      await _mount(t, w, const Size(1280, 900));
      Future<void> back() async {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }

      Future<void> switchTo(String id) async {
        await _tap(t, 'local-picker');
        await _tap(t, 'local-person-$id');
        expect(w.viewer, id);
      }

      await _tap(t, 'friends67');
      await _tap(t, 'ties-request-$b');
      await back();
      await switchTo(b);
      await _tap(t, 'friends67');
      await _tap(t, 'ties-accept-$a');
      await _tap(t, 'ties-close-$a');
      expect(t.widget<FilterChip>(key('ties-close-$a')).selected, isTrue);
      await _tap(t, 'ties-tab-1');
      await _tap(t, 'ties-create');
      await t.enterText(key('ties-text'), 'بعد الماتش');
      await t.pumpAndSettle();
      await _tap(t, 'ties-pick-$a');
      await _tap(t, 'ties-submit');
      const words = 'هنسأل عليه سوا بعد الماتش؟';
      await t.enterText(key('ties-message'), words);
      await t.pumpAndSettle();
      await _tap(t, 'ties-send');
      expect(find.text(words), findsOneWidget);
      final room = (w.tiesView67()['rooms'] as List).cast<Json>().single;
      final line = (room['lines'] as List).cast<Json>().single;
      await back();
      await back();
      await switchTo(a);
      await _tap(t, 'groups67');
      expect(find.text(words), findsNothing);
      await _tap(t, 'ties-join-${room['id']}');
      expect(find.text(words), findsOneWidget);
      await _tap(t, 'ties-reply-${line['id']}');
      await t.enterText(key('ties-message'), 'هطمن عليه وأقوله إننا مستنيينه.');
      await t.pumpAndSettle();
      await _tap(t, 'ties-send');
      final joined = (w.tiesView67()['rooms'] as List).cast<Json>().single;
      expect((joined['lines'] as List).cast<Json>().last['reply'], line['id']);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
      expect(t.takeException(), isNull);
    },
  );

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Friend circle and a group conversation at $variant', (
      t,
    ) async {
      final w = LocalWorld.seeded();
      final a = w.examples[0], b = w.examples[1];
      void act(String who, String action, Json fields) {
        w.useExample(who);
        w.mutate({'op': 'ties67', 'viewer': who, 'action': action, ...fields});
      }

      act(a, 'request', {'member': b});
      final peer = (w.tiesView67()['peers'] as List).cast<Json>().firstWhere(
        (r) => r['member'] == b,
      );
      final link = peer['link'];
      act(b, 'accept', {'member': a, 'link': link});
      act(a, 'close', {'member': b, 'link': link, 'enabled': true});
      final room = w.uuid(), line = w.uuid();
      act(a, 'create', {
        'id': room,
        'mode': 'group',
        'text': 'بعد الماتش',
        'audience': [
          {'member': b, 'link': link},
        ],
      });
      act(b, 'join', {'room': room});
      act(b, 'send', {
        'id': line,
        'room': room,
        'body': 'هنسأل عليه سوا بعد الماتش؟',
      });
      act(a, 'send', {
        'id': w.uuid(),
        'room': room,
        'reply': line,
        'body': 'هطمن عليه وأقوله إننا مستنيينه. لو مش فاضي نروح له إحنا.',
      });
      await _mount(t, w, size, scale: scale, dark: dark);
      await _tap(t, 'live-tab-4');
      await t.scrollUntilVisible(
        key('account-friends67'),
        120,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey('live-account')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
      await _tap(t, 'account-friends67');
      expect(key('ties-close-$b'), findsOneWidget);
      await saveReview(t, 'local-friends67-$variant');
      await _tap(t, 'ties-tab-1');
      await _tap(t, 'ties-open-$room');
      expect(key('ties-message'), findsOneWidget);
      await saveReview(t, 'local-group67-$variant');
      await t.enterText(key('ties-message'), 'Bonjour');
      await t.pumpAndSettle();
      await _tap(t, 'ties-send');
      final chat = (w.tiesView67()['rooms'] as List).cast<Json>().single;
      final row = (chat['lines'] as List).cast<Json>().last;
      final toggle = 'reading-toggle-group-${row['id']}';
      await _tap(t, toggle);
      expect(find.text('مرحبًا'), findsOneWidget);
      expect(row['body'], 'Bonjour');
      expect(key('online-submit'), findsNothing);
      await saveReview(t, 'live-translated-group-$variant');
      await _tap(t, toggle);
      expect(find.text('Bonjour'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
      expect(t.takeException(), isNull);
    });
  }
}
