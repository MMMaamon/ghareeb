import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

const prompt =
    'اتنقلت لفريق جديد، ولقيت زميلي دايمًا لوحده وقت الغدا. لو كنت مكاني هتعمل إيه؟';
const act = 'عزمته ينزل معانا وسيبت له حرية الاختيار.';
const result = 'قال لي إن الدوشة بتتعبه، واتفقنا نتغدّى سوا في مكان أهدى.';
const advice = 'هسأله على انفراد لو حابب ينضم لينا.';
const reason = 'ممكن يكون محتاج وقت لنفسه، وممكن يكون مستني دعوة.';
String create(LocalWorld w) {
  final id = w.uuid();
  w.mutate({
    'op': 'place69',
    'task': 'create',
    'id': id,
    'prompt': prompt,
    'choices': ['أعزمه معانا', 'أسيبه براحته'],
  });
  return id;
}

String vote(LocalWorld w, String id, int n) {
  w.useExample(w.examples[n]);
  w.mutate({
    'op': 'place69',
    'task': 'answer',
    'scenario': id,
    'vote': 0,
    'action': n == 1 ? advice : 'هروح أقعد معاه ونختار مكان سوا.',
    'why': reason,
  });
  return (((w.placeView69()['rounds'] as Json)[id] as List).last as Json)['id']
      as String;
}

Json update(String id, String? link) => {
  'op': 'return70',
  'scenario': id,
  'action': act,
  'result': result,
  if (link != null) 'inspiredBy': link,
};
Json? outcome(LocalWorld w, String id) =>
    ((w.feed()['place69'] as Json)['returns'] as Json?)?[id] as Json?;

Future<void> tap(WidgetTester t, String id) async {
  final f = key(id);
  expect(f, findsOneWidget, reason: id);
  if (f.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(f), alignment: .4);
    await t.pumpAndSettle();
  }
  await t.tap(f.hitTestable());
  await t.pumpAndSettle();
}

void main() {
  final denied = throwsA(isA<CommunityError>());
  test('Result alerts are per answer, private and do not hide outcomes', () {
    final w = LocalWorld.seeded(), owner = w.viewer;
    final id = create(w);
    final first = vote(w, id, 1);
    final request = {
      'op': 'place69',
      'task': 'result93',
      'scenario': id,
      'id': first,
      'enabled': false,
    };
    w.mutate(request);
    expect(jsonEncode(w.placeView69()), contains('quietResult93'));
    w.useExample(owner);
    expect(jsonEncode(w.placeView69()), isNot(contains('quietResult93')));
    expect(() => w.mutate(request), denied);
    w.mutate(update(id, first));
    w.useExample(w.examples[1]);
    expect(outcome(w, id)?['result'], result);
    expect(
      (w.feed()['activity'] as List).whereType<Json>().where(
        (r) => r['kind'] == 'placeReturn' && r['scenario'] == id,
      ),
      isEmpty,
    );
    expect(() => w.mutate(request), denied);
  });
  test(
    'only host after a visible answer can publish one separate, validated update',
    () {
      final w = LocalWorld.seeded(), owner = w.viewer;
      final id = create(w);
      expect(() => w.mutate(update(id, null)), denied);
      final first = vote(w, id, 1);
      expect(() => w.mutate(update(id, first)), denied);
      w.useExample(owner);
      final other = create(w);
      final second = vote(w, other, 1);
      w.useExample(owner);
      final valid = update(id, first);
      for (final bad in <Json>[
        {'action': 'x'},
        {'action': 'كلمني على 0123', 'result': '4567890'},
        {'action': result},
        {'result': 'https://example.com'},
        {'inspiredBy': second},
        {'viewer': w.examples[1]},
        {'scenario': 'friend'},
      ]) {
        expect(() => w.mutate({...valid, ...bad}), denied);
      }
      w.mutate(valid);
      expect(() => w.mutate(valid), denied);
      expect(outcome(w, id)?['action'], act);
      expect(outcome(w, id)?['inspiredBy'], first);
      expect(outcome(w, other), isNull);
      expect(jsonEncode(w.placeView69()['prompts']), isNot(contains(result)));
      final decoded = LocalWorld.decode(w.encode());
      expect(outcome(decoded, id), outcome(w, id));
      decoded.useExample(w.examples[2]);
      expect(jsonEncode(decoded.snapshot()), isNot(contains(result)));
      decoded.useExample(w.examples[1]);
      expect(outcome(decoded, id)?['result'], result);
      decoded.mutate({
        'op': 'place69',
        'task': 'withdraw',
        'scenario': id,
        'id': first,
      });
      expect(outcome(decoded, id), isNull);
      expect(jsonEncode(decoded.snapshot()), isNot(contains(result)));
      decoded.useExample(owner);
      expect(outcome(decoded, id)?['inspiredBy'], isNull);
      decoded.mutate({'op': 'place69', 'task': 'delete', 'scenario': id});
      expect(jsonEncode(decoded.encode()), isNot(contains(result)));
    },
  );
  test(
    'a block removes the linked quote, a stale withdrawal cannot delete a new conclusion',
    () {
      final w = LocalWorld.seeded(), owner = w.viewer;
      final id = create(w), first = vote(w, id, 1);
      vote(w, id, 2);
      w.useExample(owner);
      w.mutate(update(id, first));
      final remove = {
        'op': 'return70',
        'scenario': id,
        'withdraw': outcome(w, id)!['id'],
      };
      w.useExample(w.examples[2]);
      expect(() => w.mutate(remove), denied);
      expect(outcome(w, id)?['inspiredBy'], first);
      w.mutate({'op': 'block', 'member': w.examples[1], 'enabled': true});
      expect(outcome(w, id)?['inspiredBy'], isNull);
      expect(outcome(w, id)?['action'], act);
      w.mutate({'op': 'block', 'member': owner, 'enabled': true});
      expect(outcome(w, id), isNull);
      w.useExample(owner);
      w.mutate(remove);
      expect(outcome(w, id), isNull);
      w.mutate(update(id, null));
      expect(() => w.mutate(remove), denied);
      expect(outcome(w, id)?['action'], act);
      w.erasePlace69(owner);
      expect(outcome(w, id), isNull);
    },
  );
  setUpAll(loadReviewFonts);
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'two live local panes create, answer, finish and withdraw without a refresh $variant',
      (t) async {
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
        final w = LocalWorld.seeded();

        await t.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('review-screen'),
            child: LocalPlayground(nameless: true, temporary: true, world: w),
          ),
        );
        await t.pumpAndSettle();
        await tap(t, 'local-picker');
        await tap(t, 'local-dual69');
        final phone = size.width < 800;
        await Scrollable.ensureVisible(
          t.element(key('place-home69').first),
          alignment: .5,
        );
        await t.pumpAndSettle();
        await t.tap(key('place-home69').first);
        await t.pumpAndSettle();
        final createButton = key('place-create70').first;
        await Scrollable.ensureVisible(t.element(createButton), alignment: .5);
        await t.pumpAndSettle();
        await t.tap(createButton);
        await t.pumpAndSettle();
        await t.enterText(key('place-question70'), prompt);
        await t.enterText(key('place-option70-0'), 'أعزمه معانا');
        await t.enterText(key('place-option70-1'), 'أسيبه براحته');
        await t.pumpAndSettle();
        await tap(t, 'place-check70');
        await tap(t, 'place-publish70');
        expect(key('place-waiting70'), findsOneWidget);
        if (phone) await tap(t, 'dual69-side-1');
        await tap(t, 'place-home69');
        expect(find.text(prompt), phone ? findsOneWidget : findsNWidgets(2));
        await tap(t, 'place-choice69-0');
        await tap(t, 'place-vote81');
        await tap(t, 'place-write81');
        await t.enterText(key('place-action69'), advice);
        await t.enterText(key('place-why69'), reason);
        await t.pumpAndSettle();
        await tap(t, 'place-preview69');
        await tap(t, 'place-send69');
        final alert = key('place-result93');
        expect(alert, findsOneWidget);
        await tap(t, 'place-result93');
        expect(t.widget<SwitchListTile>(alert).value, isFalse);
        await tap(t, 'place-result93');
        expect(t.widget<SwitchListTile>(alert).value, isTrue);
        if (phone) await tap(t, 'dual69-side-0');
        expect(key('place-waiting70'), findsNothing);
        expect(find.text(advice), phone ? findsOneWidget : findsNWidgets(2));
        await tap(t, 'write-return70');
        await t.enterText(key('return-action70'), act);
        await t.enterText(key('return-result70'), result);
        await t.pumpAndSettle();
        await tap(t, 'submit-return70');
        if (phone) await tap(t, 'dual69-side-1');
        expect(find.text(result), phone ? findsOneWidget : findsNWidgets(2));
        for (final element in key('shared-return70').evaluate()) {
          await Scrollable.ensureVisible(element, alignment: .60);
          await t.pumpAndSettle();
        }
        await saveReview(t, 'local-pair70-$variant');
        if (phone) await tap(t, 'dual69-side-0');
        await tap(t, 'withdraw-return70');
        await tap(t, 'live-confirm');
        if (phone) await tap(t, 'dual69-side-1');
        expect(find.text(result), findsNothing);
        expect(key('shared-return70'), findsNothing);
        expect(jsonEncode(w.snapshot()), isNot(contains(prompt)));
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      },
    );
    testWidgets(
      'host return links genuine help and updates own profile $variant',
      (t) async {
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
        final w = LocalWorld.seeded();
        final owner = w.viewer;
        final id = create(w), first = vote(w, id, 1);
        w.useExample(owner);
        await t.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('review-screen'),
            child: LocalPlayground(nameless: true, temporary: true, world: w),
          ),
        );
        await t.pumpAndSettle();
        await tap(t, 'place-home69');
        await tap(t, 'write-return70');
        await t.enterText(key('return-action70'), act);
        await t.enterText(key('return-result70'), result);
        await t.pumpAndSettle();
        await tap(t, 'inspired70-$first');
        await saveReview(t, 'local-editor70-$variant');
        await tap(t, 'submit-return70');
        expect(outcome(w, id)?['inspiredBy'], first);
        expect(find.text(result), findsOneWidget);
        await Scrollable.ensureVisible(
          t.element(key('shared-return70')),
          alignment: .36,
        );
        await t.pumpAndSettle();
        await saveReview(t, 'local-return70-$variant');
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await tap(t, 'nav-portrait67');
        await tap(t, 'person91-more');
        await tap(t, 'profile-place70');
        await saveReview(t, 'local-questions70-$variant');
        await tap(t, 'profile-question70-$id');
        expect(find.text(result), findsOneWidget);
        await tap(t, 'withdraw-return70');
        await tap(t, 'live-confirm');
        expect(outcome(w, id), isNull);
        expect(key('write-return70'), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
