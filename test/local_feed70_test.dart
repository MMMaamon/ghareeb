import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

Future<void> _open(WidgetTester t, String name) async {
  final button = key(name);
  expect(button, findsOneWidget, reason: name);
  if (button.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(button), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(button.hitTestable(), findsOneWidget, reason: name);
  await t.tap(button);
  await t.pumpAndSettle();
}

Future<(LocalWorld, LocalWorld)> _mount(
  WidgetTester t, {
  Size size = const Size(390, 844),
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
  if (captureReview) {
    await t.pumpWidget(const SizedBox.shrink());
    final context = t.element(find.byType(SizedBox));
    await t.runAsync(() async {
      for (var i = 0; i < 8; i++) {
        if (!context.mounted) return;
        await precacheImage(
          AssetImage(PersonaAvatar.characterAsset(i)),
          context,
        );
      }
    });
  }
  SharedPreferences.setMockInitialValues(nameless91);
  final (w, peer) = LocalWorld.pair69();
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(nameless: true, temporary: true, world: w),
    ),
  );
  await t.pumpAndSettle();

  return (w, peer);
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('live-home')), listen: false);

const _prompt =
    'صاحبي طلب رأيي في مشروعه قدام المجموعة، وأنا شايف فيه مشكلة. أقول له دلوقتي ولا أستنى؟';

String _ask(LocalWorld person, String text) {
  final id = person.uuid();
  person.socialAction({
    'op': 'place69',
    'task': 'create',
    'id': id,
    'prompt': text,
    'choices': ['أكلمه بعد الاجتماع', 'أقوله قدام المجموعة'],
  });
  return id;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';

    testWidgets(
      'The home carousel respects the reader and opens the latest reply $variant',
      (t) async {
        final (w, peer) = await _mount(t, size: size, scale: scale, dark: dark);
        final scope = _scope(t);
        final control = scope.read(liveProvider.notifier);
        final board = scope.read(liveProvider).board!;
        final first = board.threads.first;
        final answer = board.replies[first.id]!.single;
        expect(first.authorId, peer.viewer);
        expect(find.text(placeRounds69['friend']!.prompt), findsOneWidget);
        final count = key('place-home70-count');
        expect(count, findsOneWidget);
        if (size.width >= 600) {
          await _open(t, 'place-home70-prev');
          expect(find.text(placeRounds69['street']!.prompt), findsOneWidget);
          await _open(t, 'place-home70-next');
          await _open(t, 'place-home70-next');
        } else {
          // A phone turns the page with a swipe and keeps two buttons fewer.
          expect(key('place-home70-next'), findsNothing);
          await t.drag(key('place-home69'), const Offset(100, 0));
          await t.pumpAndSettle();
        }
        expect(find.text(placeRounds69['work']!.prompt), findsOneWidget);
        final id = _ask(peer, _prompt);
        await control.refresh();
        await t.pumpAndSettle();
        expect(find.text(_prompt), findsOneWidget);
        expect(find.text('أكلمه بعد الاجتماع'), findsNothing);
        expect(
          find.textContaining(w.members[peer.viewer]!['name'] as String),
          findsNothing,
        );
        // One action on the card. Asking a question starts inside.
        final label = t.element(find.text('ردّك إيه؟'));
        expect(
          DefaultTextStyle.of(label).style.fontFamilyFallback,
          contains('Arabic'),
        );
        await saveReview(t, 'local-feature70-$variant');
        await _open(t, 'place-home69');
        await _open(t, 'place-create70');
        expect(key('place-ask70'), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.text(_prompt), findsOneWidget);
        await _open(t, 'place-home69');
        expect(key('place-writer69-$id'), findsOneWidget);
        expect(key('place-poll69'), findsNothing);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        peer.socialAction({'op': 'place69', 'task': 'delete', 'scenario': id});
        await control.refresh();
        await t.pumpAndSettle();
        expect(find.text(_prompt), findsNothing);
        expect(find.text(placeRounds69['friend']!.prompt), findsOneWidget);
        await _open(t, 'live-following');
        await _open(t, 'missed70');
        expect(key('missed70-latest-${answer.id}'), findsOneWidget);
        expect(
          find.textContaining(board.members[answer.authorId]!.name),
          findsNothing,
        );
        await saveReview(t, 'local-missed70-$variant');
        await _open(t, 'missed70-open-${answer.id}');
        expect(key('live-thread-entry-${answer.id}'), findsOneWidget);
        expect(
          find.textContaining(board.members[answer.authorId]!.name),
          findsNothing,
        );
        await _open(t, 'live-thread-back');
        await control.send('follow', {'member': peer.viewer, 'enabled': false});
        await t.pumpAndSettle();
        expect(key('missed70-latest-${answer.id}'), findsNothing);
        await _finish(t);
      },
    );
  }

  testWidgets(
    'Catch-up moves to the latest public turn, then drops blocked content',
    (t) async {
      final (me, peer) = await _mount(t);
      final scope = _scope(t);
      final control = scope.read(liveProvider.notifier);
      final board = scope.read(liveProvider).board!;
      final root = board.threads.first;
      final first = board.replies[root.id]!.single;
      String reply(LocalWorld member, String to, String body) {
        final id = member.uuid();
        member.mutate({
          'op': 'publish',
          'kind': 'reply',
          'id': id,
          'topic': root.topic,
          'parent': root.id,
          'replyTo': to,
          'body': body,
        });
        return id;
      }

      await control.send('follow', {'member': peer.viewer, 'enabled': true});
      await t.pumpAndSettle();
      await _open(t, 'live-following');
      await _open(t, 'missed70');
      expect(key('missed70-latest-${first.id}'), findsOneWidget);
      final mine = reply(me, first.id, 'بسأله الأول لو حابب يقعد.');
      await control.refresh();
      await t.pumpAndSettle();
      expect(key('missed70-row-${root.id}'), findsNothing);
      final last = reply(peer, mine, 'سألته فعلا قبل ما أقوم له، وكان موافق.');
      await control.refresh();
      await t.pumpAndSettle();
      expect(key('missed70-latest-$last'), findsOneWidget);
      expect(key('missed70-latest-${first.id}'), findsNothing);
      expect(find.text('بسأله الأول لو حابب يقعد.'), findsOneWidget);
      _ask(peer, _prompt);
      await control.refresh();
      await t.pumpAndSettle();
      await _open(t, 'live-all');
      expect(find.text(_prompt), findsOneWidget);
      peer.mutate({'op': 'block', 'member': me.viewer, 'enabled': true});
      await control.refresh();
      await t.pumpAndSettle();
      expect(find.text(_prompt), findsNothing);
      await _open(t, 'live-following');
      await _open(t, 'missed70');
      expect(key('missed70-row-${root.id}'), findsNothing);
      await _finish(t);
    },
  );

  testWidgets(
    'A swipe changes the question and the owner sees a reading action',
    (t) async {
      final (me, _) = await _mount(t);
      final scope = _scope(t);
      await t.drag(key('place-home69'), const Offset(100, 0));
      await t.pumpAndSettle();
      expect(find.text(placeRounds69['work']!.prompt), findsOneWidget);
      _ask(me, _prompt);
      await scope.read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(find.text(_prompt), findsOneWidget);
      expect(find.text('شوف الردود'), findsOneWidget);
      await _open(t, 'place-home69');
      expect(key('place-waiting70'), findsOneWidget);
      await _finish(t);
    },
  );
}
