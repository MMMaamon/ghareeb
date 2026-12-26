import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

const _what = 'هوصّله وأقعد معاه بعد ما يخلص.';
const _why = 'عشان أقدر أسمع منه من غير ما نستعجل.';

const _answer = <String, dynamic>{
  'op': 'place69',
  'task': 'answer',
  'scenario': 'friend',
  'vote': 0,
  'action': _what,
  'why': _why,
};
List<Json> _rows(LocalWorld w, [String id = 'friend']) =>
    ((w.placeView69()['rounds'] as Json)[id] as List? ?? const [])
        .whereType<Json>()
        .toList();
Future<void> _tap(WidgetTester t, String id) async {
  final target = key(id);
  expect(target, findsOneWidget, reason: id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .4);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
}

const _reason = 'عايز أفهم مين عرف السر وأحمي خصوصيتي قبل أي حاجة.';
const _prompt =
    'صديقي محتاج حد يراجع معاه قبل الامتحان. أروح له ولا نذاكر سوا من البيت؟';
const _detail = 'البيت فيه دوشة وصديقي مش عارف يركّز لوحده.';
Json _create(String id) => {
  'op': 'place69',
  'task': 'create',
  'id': id,
  'prompt': _prompt,
  'choices': ['أروح له', 'نذاكر من البيت'],
  'detail': _detail,
};
Json _second(String round, String id) => {
  'op': 'place69',
  'task': 'second',
  'scenario': round,
  'answer': id,
  'vote': 1,
  'why': _reason,
};
String _enter(LocalWorld w, String id) {
  w.mutate({..._answer, 'scenario': id});
  return _rows(w, id).singleWhere((r) => r['member'] == w.viewer)['id']
      as String;
}

Json _details(LocalWorld w) => w.placeView69()['details71'] as Json? ?? {};
List<Json> _decisions(LocalWorld w, String id) =>
    _rows(w, id).map((r) => r['second71']).whereType<Json>().toList();

void main() {
  final denied = throwsA(isA<CommunityError>());
  test('four existing dilemmas each have their own two independent gates', () {
    final w = LocalWorld.seeded();
    for (final id in starterRounds69.keys) {
      final detail = placeDetails71[id]!;
      expect(jsonEncode(w.snapshot()), isNot(contains(detail)));
      final answer = _enter(w, id);
      expect(_details(w)[id], detail);
      expect(_decisions(w, id), isEmpty);
      w.mutate(_second(id, answer));
      expect(_decisions(w, id), hasLength(3));
      expect(_decisions(w, id).where((d) => d['why'] == _reason), hasLength(1));
      expect(
        _rows(w, id).where((r) => r['sample'] == true && r['second71'] != null),
        hasLength(2),
      );
      final restored = LocalWorld.decode(w.encode());
      expect(restored.placeView69(), w.placeView69());
    }
  });
  test(
    'participant has to answer twice before reading second votes, including after withdrawal',
    () {
      final (a, b) = LocalWorld.pair69();
      final own = _enter(a, 'friend');
      final decision = _second('friend', own);
      for (final change in <Json>[
        {'scenario': 'trust'},
        {'answer': a.uuid()},
        {'viewer': b.viewer},
        {'vote': null},
        {'vote': -1},
        {'vote': 4},
        {'vote': '1'},
        {'why': 'سبب'},
        {'why': 'x' * 241},
        {'why': 'https://example.com'},
      ]) {
        expect(
          () => a.mutate({...decision, ...change}),
          denied,
          reason: '$change',
        );
      }
      expect(() => b.mutate(decision), denied);
      a.mutate(decision);
      expect(() => a.mutate(decision), denied);
      expect(jsonEncode(b.snapshot()), isNot(contains(_reason)));
      final other = _enter(b, 'friend');
      expect(_rows(b), hasLength(4));
      expect(jsonEncode(b.snapshot()), isNot(contains(_reason)));
      expect(() => b.mutate(decision), denied);
      b.mutate({
        ..._second('friend', other),
        'why': 'هفضل على قراري وأسمعه في الطريق.',
      });
      expect(_decisions(b, 'friend'), hasLength(4));
      expect(jsonEncode(b.snapshot()), contains(_reason));
      final date =
          (_rows(a).singleWhere((r) => r['id'] == own)['second71']
              as Json)['created_at'];
      final undo = <String, dynamic>{
        'op': 'place69',
        'scenario': 'friend',
        'task': 'withdrawSecond',
        'answer': own,
        'created_at': date,
      };
      expect(() => b.mutate(undo), denied);
      a.mutate(undo);
      expect(_rows(a), hasLength(4));
      expect(_decisions(a, 'friend'), isEmpty);
      expect(_decisions(b, 'friend'), hasLength(3));
      expect(jsonEncode(b.snapshot()), isNot(contains(_reason)));
      a.mutate(decision);
      expect(() => a.mutate(undo), denied);
      a.mutate({
        'op': 'place69',
        'scenario': 'friend',
        'task': 'withdraw',
        'id': own,
      });
      expect(
        jsonEncode(a.snapshot()),
        isNot(contains(placeDetails71['friend'])),
      );
      expect(jsonEncode(a.place69), isNot(contains(_reason)));
      _enter(a, 'friend');
      expect(() => a.mutate(decision), denied);
      expect(_decisions(a, 'friend'), isEmpty);
    },
  );
  test(
    'optional private detail never goes in public prompts or generic feeds',
    () {
      final (a, b) = LocalWorld.pair69();
      final id = a.uuid();
      final data = _create(id);
      for (final invalid in [
        1,
        _prompt,
        'جديد',
        'أ' * 241,
        'ممكن تكلمني على 01237894565',
      ]) {
        expect(() => a.mutate({...data, 'detail': invalid}), denied);
      }
      a.mutate(data);
      a.mutate(data);
      expect(() => a.mutate({...data, 'detail': null}), denied);
      expect(_details(a)[id], _detail);
      expect(jsonEncode(a.placeView69()['prompts']), isNot(contains(_detail)));
      expect(jsonEncode(b.snapshot()), isNot(contains(_detail)));
      final answer = _enter(b, id);
      expect(_details(b)[id], _detail);
      final second = _second(id, answer);
      expect(() => a.mutate(second), denied);
      expect(() => b.mutate({...second, 'vote': 3}), denied);
      b.mutate(second);
      expect(_decisions(a, id).single['why'], _reason);
      a.useExample(a.examples[2]);
      expect(jsonEncode(a.snapshot()), isNot(contains(_reason)));
      expect(jsonEncode(a.snapshot()), isNot(contains(_detail)));
      _enter(a, id);
      expect(_details(a)[id], _detail);
      expect(jsonEncode(a.snapshot()), isNot(contains(_reason)));
      a.useExample(a.examples.first);
      a.mutate({'op': 'block', 'member': b.viewer, 'enabled': true});
      expect(_decisions(a, id), isEmpty);
      expect(_details(b)[id], isNull);
      a.mutate({'op': 'block', 'member': b.viewer, 'enabled': false});
      expect(_decisions(a, id).single['why'], _reason);
      a.mutate({
        'op': 'place69',
        'task': 'report',
        'scenario': id,
        'id': answer,
        'reason': 'privacy',
      });
      expect(jsonEncode(a.snapshot()), isNot(contains(_reason)));
      b.mutate({'op': 'place69', 'task': 'hide', 'scenario': id});
      expect(_details(b)[id], isNull);
      a.mutate({'op': 'place69', 'task': 'delete', 'scenario': id});
      expect(jsonEncode(a.place69), isNot(contains(_detail)));
      expect(jsonEncode(a.place69), isNot(contains(_reason)));
    },
  );
  test(
    'no-detail questions stay unchanged, damaged or copied decisions are ignored',
    () {
      final (a, b) = LocalWorld.pair69();
      final id = a.uuid();
      a.mutate({..._create(id), 'detail': null});
      final old = _enter(b, id);
      expect(_details(b)[id], isNull);
      expect(() => b.mutate(_second(id, old)), denied);
      final first = _enter(a, 'friend'), other = _enter(b, 'friend');
      a.mutate(_second('friend', first));
      final source = (a.place69[first] as Json)['second71'] as Json;
      final target = b.place69[other] as Json;
      target['second71'] = source;
      expect(_decisions(b, 'friend'), isEmpty);
      b.mutate(_second('friend', other));
      expect(_decisions(b, 'friend'), hasLength(4));
      source['vote'] = 9;
      expect(_decisions(a, 'friend'), isEmpty);
      expect(_decisions(b, 'friend'), hasLength(3));
      b.erasePlace69(b.viewer);
      expect(_rows(a).any((r) => r['id'] == other), isFalse);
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
      'place71 second decision gated, compared and withdrawn $variant',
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
        SharedPreferences.setMockInitialValues({});
        final w = LocalWorld.seeded();
        await t.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('review-screen'),
            child: LocalPlayground(temporary: true, world: w),
          ),
        );
        await t.pumpAndSettle();
        await _tap(t, 'place-home69');
        expect(key('place69'), findsOneWidget);
        expect(key('place-poll69'), findsNothing);
        expect(_rows(w), isEmpty);
        await _tap(t, 'place-choice69-0');
        expect(key('place-detail71'), findsNothing);
        // One choice opens the results. Nobody can tell who made it.
        await _tap(t, 'place-vote81');
        expect(key('place-poll69'), findsOneWidget);
        expect(_rows(w).any((r) => r['member'] == w.viewer), isFalse);
        expect(
          find.byKey(ValueKey("place-reply69-${_rows(w).first['id']}")),
          findsNothing,
        );
        await _tap(t, 'place-write81');
        await t.enterText(key('place-action69'), _what);
        await t.enterText(key('place-why69'), _why);
        await t.pumpAndSettle();
        await _tap(t, 'place-preview69');
        expect(_rows(w).any((r) => r['member'] == w.viewer), isFalse);
        await _tap(t, 'place-edit69');
        expect(
          t.widget<TextField>(key('place-action69')).controller!.text,
          _what,
        );
        await _tap(t, 'place-preview69');
        await _tap(t, 'place-send69');
        expect(key('place-poll69'), findsOneWidget);
        final answer = _rows(
          w,
        ).singleWhere((r) => r['member'] == w.viewer)['id'];
        expect(key('place-detail71'), findsOneWidget);
        expect(key('place-change71-$answer'), findsNothing);
        await saveReview(t, 'local-detail71-$variant');
        await _tap(t, 'place-open71');
        expect(key('place-decision71'), findsOneWidget);
        expect(t.widget<FilledButton>(key('place-post71')).onPressed, isNull);
        expect(key('place-poll69'), findsNothing);
        await _tap(t, 'place-choice71-1');
        await t.enterText(key('place-why71'), 'قصير');
        await t.pumpAndSettle();
        await _tap(t, 'place-post71');
        expect(_decisions(w, 'friend'), isEmpty);
        await t.enterText(key('place-why71'), _reason);
        await t.pumpAndSettle();
        await saveReview(t, 'local-second71-$variant');
        await _tap(t, 'place-post71');
        expect(key('place-change71-$answer'), findsOneWidget);
        expect(_decisions(w, 'friend'), hasLength(3));
        expect(find.text(_reason), findsOneWidget);
        expect(key('place-decision93'), findsOneWidget);
        expect(find.text('غيّرت اختيارك بعد التفصيلة الجديدة'), findsOneWidget);
        await _tap(t, 'place-filter93-3');
        expect(key('place-change71-$answer'), findsOneWidget);
        expect(find.text(_reason), findsOneWidget);
        await _tap(t, 'place-filter93-0');
        await saveReview(t, 'local-changes71-$variant');
        await _tap(t, 'place-withdraw71');
        await _tap(t, 'live-confirm');
        expect(_decisions(w, 'friend'), isEmpty);
        expect(key('place-open71'), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
