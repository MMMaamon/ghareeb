import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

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

Future<LocalWorld> _mount(
  WidgetTester t, {
  Size size = const Size(390, 844),
  double scale = 1,
  bool dark = false,
  required LocalWorld w,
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
  SharedPreferences.setMockInitialValues({});

  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(
        temporary: true,
        world: w,
        vault: (op) async => switch (op['op']) {
          'create' => {
            'local': w.uuid(),
            'vault': {'pub': w.uuid()},
          },
          'open' => {'body': 'اختبار رد فوري مستقل'},
          'seal' => {'box': 'bc' * 62},
          _ => throw StateError('unexpected action'),
        },
      ),
    ),
  );
  await t.pumpAndSettle();

  return w;
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('live-home')), listen: false);

String addVote(LocalWorld w, String id) {
  w.mutate({
    'op': 'place69',
    'task': 'answer',
    'scenario': id,
    'vote': 0,
    'action': 'هوصله للمقابلة، ولما نرجع نتكلم على راحتنا.',
    'why': 'عشان ألحقه وفي نفس الوقت أفضل فاكر إني محتاج أفهم.',
  });
  final rows = (w.placeView69()['rounds'] as Json)[id] as List;
  return rows.whereType<Json>().singleWhere(
        (r) => r['member'] == w.viewer,
      )['id']
      as String;
}

const after = 'السر مش بس بتاعي، وهحتاج أطمن على الشخص التاني حالًا.';
String addSecond(LocalWorld w, String id) {
  final first = addVote(w, id);
  w.mutate({
    'op': 'place69',
    'task': 'second',
    'scenario': id,
    'answer': first,
    'vote': 1,
    'why': after,
  });
  return first;
}

Future<void> back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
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
      'compare exact answers from discovery, profile and round; revoke in place $variant',
      (t) async {
        final w = LocalWorld.seeded();
        final friend = addSecond(w, 'friend');
        final other = w.examples[2];
        addVote(w, 'street');
        await _mount(t, w: w, size: size, scale: scale, dark: dark);
        final scope = _scope(t);
        await _open(t, 'nav-discover67');
        await _open(t, 'discover69-people');
        await _open(t, 'people71-friend-$other');
        expect(find.text(after), findsOneWidget);
        expect(key('pair71-peer-after'), findsOneWidget);
        expect(
          find.text(scope.read(liveProvider).board!.members[other]!.name),
          findsNothing,
        );
        await saveReview(t, 'local-perspectives71-$variant');
        await Scrollable.ensureVisible(
          t.element(key('place-detail71')),
          alignment: .18,
        );
        await t.pumpAndSettle();
        await saveReview(t, 'local-together71-$variant');
        await _open(t, 'pair71-next');
        expect(key('pair71-peer-after'), findsNothing);
        expect(find.text(after), findsNothing);
        expect(find.text(placeRounds69['street']!.prompt), findsOneWidget);
        await _open(t, 'pair71-next');
        await _open(t, 'pair71-open');
        await _open(t, 'place-pair71-$other');
        expect(key('pair71-peer-after'), findsOneWidget);
        await back(t);
        await _open(t, 'place-person69-${w.examples[3]}');
        await _open(t, 'profile-pair71');
        expect(key('pair71-next'), findsNothing);
        expect(find.text(after), findsOneWidget);
        if (dark || size.width == 320) {
          w.mutate({'op': 'block', 'member': w.examples[3], 'enabled': true});
        } else {
          w.mutate({
            'op': 'place69',
            'task': 'withdraw',
            'scenario': 'friend',
            'id': friend,
          });
        }
        await scope.read(liveProvider.notifier).refresh();
        await t.pumpAndSettle();
        expect(key('pair71-gone'), findsOneWidget);
        expect(find.text(after), findsNothing);
        await _finish(t);
      },
    );
  }
  testWidgets(
    'Only show a return linked to an exact participating answer, and clear removed data',
    (t) async {
      final w = LocalWorld.seeded(), id = w.uuid();
      final owner = w.viewer, first = w.examples[1], other = w.examples[2];
      w.mutate({
        'op': 'place69',
        'task': 'create',
        'id': id,
        'prompt': 'اتخانقت مع صاحبي على سر بينا وهو محتاجني أوصله، أعمل إيه؟',
        'choices': ['أوصله', 'أعتذر'],
      });
      w.useExample(first);
      addVote(w, id);
      w.useExample(other);
      final target = addVote(w, id);
      w.useExample(owner);
      const result =
          'اتفقنا إن كل واحد فينا هيستأذن التاني قبل ما يحكي أي حاجة.';
      w.mutate({
        'op': 'return70',
        'scenario': id,
        'action': 'اتكلمنا في الطريق بعد ما خلص المقابلة.',
        'result': result,
        'inspiredBy': target,
      });
      w.useExample(first);
      await _mount(t, w: w);
      final scope = _scope(t);
      await _open(t, 'nav-discover67');
      await _open(t, 'discover69-people');
      await _open(t, 'people71-$id-$other');
      expect(find.text(result), findsOneWidget);
      expect(
        find.descendant(
          of: key('pair71-peer-first'),
          matching: find.text('صاحب الموقف قال إن الردّ ده فرّق معاه'),
        ),
        findsOneWidget,
      );
      expect(key('place-detail71'), findsNothing);
      w.mutate({'op': 'block', 'member': owner, 'enabled': true});
      await scope.read(liveProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('pair71-gone'), findsOneWidget);
      expect(find.text(result), findsNothing);
      await _finish(t);
    },
  );
}
