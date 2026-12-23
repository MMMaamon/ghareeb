import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

const _prompt =
    'صاحبي اعتذر لي في رسالة بعد ما زعّق لي قدّام الشلة. أسامحه دلوقتي ولا أطلب منه يوضّح قدّامهم؟';
const _choices = ['أقبل الاعتذار بيننا', 'أطلب منه يوضّح قدّامهم'];
const _action = 'هقبل الاعتذار وأحكيله إيه اللي ضايقني.';
const _why = 'محتاج نرجّع الثقة بينّا قبل ما نتكلم قدّام حد.';
const _question = 'لو اتكرر الموقف، هتطلب منه إيه؟';
const _reply = 'هنختار كلمة توقف النقاش قبل ما نزعّل بعض.';

Json _create(String id) => {
  'op': 'place69',
  'task': 'create',
  'id': id,
  'prompt': _prompt,
  'choices': _choices,
};
Json _vote(String id, {int n = 0}) => {
  'op': 'place69',
  'task': 'answer',
  'scenario': id,
  'vote': n,
  'action': _action,
  'why': _why,
};
Json _task(String kind, String id, [Json? extra]) => {
  'op': 'place69',
  'task': kind,
  'scenario': id,
  ...?extra,
};
List<Json> _prompts(LocalWorld w) =>
    (w.placeView69()['prompts'] as List? ?? const [])
        .whereType<Json>()
        .toList();
List<Json>? _rows(LocalWorld w, String id) =>
    ((w.placeView69()['rounds'] as Json)[id] as List?)
        ?.whereType<Json>()
        .toList();
List<Json> _comments(Json row) =>
    (row['comments'] as List).whereType<Json>().toList();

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
  final denied = throwsA(isA<CommunityError>());
  test(
    'custom questions validate the entire submission and require two distinct choices',
    () {
      final (a, b) = LocalWorld.pair69();
      final id = a.uuid();
      for (final change in <Json>[
        {'id': 'friend'},
        {'viewer': b.viewer},
        {'prompt': 'قصير'},
        {'prompt': 'أ' * 361},
        {
          'prompt': 'اكتب لي على 01234',
          'choices': ['5678', 'أساعده'],
        },
        {
          'choices': ['عادي', 'عادي!'],
        },
        {
          'choices': ['موافق', 'تصرف تاني'],
        },
        {
          'choices': ['موافق'],
        },
        {
          'choices': ['عادي', 'ثاني', 'ثالث'],
        },
        {
          'choices': ['a' * 53, 'اختيار'],
        },
        {
          'choices': ['ينفع', 'www.example.com'],
        },
        {
          'choices': ['ردّ', 'يا غبي'],
        },
        {
          'choices': ['اختيار', 'آخر\nسطر'],
        },
      ]) {
        expect(
          () => a.mutate({..._create(id), ...change}),
          denied,
          reason: change.toString(),
        );
      }
      expect(_prompts(a), isEmpty);
      a.mutate(_create(id));
      final original = a.encode();
      a.mutate(_create(id));
      expect(a.encode(), original);
      expect(() => b.mutate(_create(id)), denied);
      expect(
        () => a.mutate({
          ..._create(id),
          'prompt': 'موقف تاني مش هو الموقف الأصلي.',
        }),
        denied,
      );
      expect(() => b.mutate(_vote(id, n: 3)), denied);
      expect(() => a.mutate(_vote(id)), denied);
      expect(() => b.mutate(_task('delete', id)), denied);
      expect(() => a.mutate(_task('delete', 'friend')), denied);
      final q = _prompts(b).single;
      expect(q['choices'], _choices);
      (q['choices'] as List)[0] = 'changed';
      expect(_prompts(a).single['choices'], _choices);
      expect(_rows(b, id), isNull);
      expect(_rows(a, id), isEmpty);
    },
  );
  test(
    'reader answers first, author asks without voting and exact follow-up survives reload',
    () {
      final (a, b) = LocalWorld.pair69();
      final id = a.uuid(), other = a.uuid(), count = a.posts.length;
      a.mutate(_create(id));
      a.mutate(_create(other));
      expect(_prompts(b).first['id'], other);
      b.mutate(_vote(id, n: 2));
      final row = _rows(a, id)!.single, answer = row['id'] as String;
      expect(row['member'], b.viewer);
      expect(row['vote'], 2);
      expect(row['created_at'], isA<String>());
      expect(a.posts.length, count);
      expect(a.placeView69()['answered'], isNot(contains(id)));
      expect(b.placeView69()['answered'], contains(id));
      expect(_rows(b, other), isNull);
      final ask = _task('comment', id, {'answer': answer, 'body': _question});
      expect(() => a.mutate({...ask, 'scenario': other}), denied);
      a.mutate(ask);
      final question = _comments(_rows(b, id)!.single).single;
      expect(question['member'], a.viewer);
      expect(question['created_at'], isA<String>());
      b.mutate(
        _task('comment', id, {
          'answer': answer,
          'target': question['id'],
          'body': _reply,
        }),
      );
      final restored = LocalWorld.decode(a.encode());
      expect(_comments(_rows(restored, id)!.single).last['body'], _reply);
      restored.useExample(a.examples.last);
      expect(_rows(restored, id), isNull);
      expect(jsonEncode(restored.snapshot()), isNot(contains(_question)));
      expect(jsonEncode(restored.snapshot()), isNot(contains(_action)));
      expect(() => restored.mutate(ask), denied);
      expect(
        () => restored.mutate(
          _task('report', id, {'id': answer, 'reason': 'abuse'}),
        ),
        denied,
      );
      expect(jsonEncode(_prompts(restored)), isNot(contains(_action)));
      restored.mutate(_vote(id));
      expect(_rows(restored, id), hasLength(2));
      expect(_comments(_rows(restored, id)!.first).last['body'], _reply);
      a.mutate(_task('delete', id));
      expect(_rows(b, id), isNull);
      expect(_prompts(a).single['id'], other);
      expect(jsonEncode(a.place69), isNot(contains(_action)));
      expect(jsonEncode(a.place69), isNot(contains(_question)));
      expect(() => b.mutate(_vote(id)), denied);
      expect(() => a.mutate(_create(id)), denied);
      expect(() => a.mutate(ask), denied);
    },
  );

  test(
    'blocks, hiding, reporting and erasure revoke visibility without leaking a decision',
    () {
      final (a, b) = LocalWorld.pair69();
      final id = a.uuid();
      a.mutate(_create(id));
      b.mutate(_vote(id));
      final answer = _rows(a, id)!.single['id'];
      a.mutate({'op': 'block', 'member': b.viewer, 'enabled': true});
      expect(_prompts(b), isEmpty);
      expect(_rows(b, id), isNull);
      expect(_rows(a, id), isEmpty);
      expect(() => b.mutate(_vote(id)), denied);
      a.mutate({'op': 'block', 'member': b.viewer, 'enabled': false});
      final ask = _task('comment', id, {'answer': answer, 'body': _question});
      a.mutate(ask);
      final note = _comments(_rows(b, id)!.single).single;
      b.mutate(_task('hide', id, {'id': note['id']}));
      expect(_comments(_rows(b, id)!.single), isEmpty);
      expect(_comments(_rows(a, id)!.single), hasLength(1));
      expect(
        () =>
            a.mutate(_task('report', id, {'id': answer, 'reason': 'unknown'})),
        denied,
      );
      a.mutate(_task('report', id, {'id': answer, 'reason': 'privacy'}));
      expect(_rows(a, id), isEmpty);
      expect(_rows(b, id), hasLength(1));
      expect(() => a.mutate(ask), denied);
      b.mutate(_task('report', id, {'reason': 'spam'}));
      expect(_prompts(b), isEmpty);
      expect(_prompts(a), hasLength(1));
      expect(_rows(b, id), isNull);
      final restored = LocalWorld.decode(b.encode());
      expect(_prompts(restored), isEmpty);
      a.erasePlace69(a.viewer);
      expect(_prompts(a), isEmpty);
      expect(jsonEncode(b.place69), isNot(contains(_prompt)));
      expect(jsonEncode(b.place69), isNot(contains(_action)));
      expect(jsonEncode(b.place69), isNot(contains(_question)));
    },
  );

  test(
    'malformed saved prompts cannot reveal answers or masquerade as another author',
    () {
      final (a, b) = LocalWorld.pair69();
      final id = a.uuid();
      a.mutate(_create(id));
      b.mutate(_vote(id));
      final raw = a.place69['prompt:$id'] as Json;
      raw['return70'] = {'body': 'outcome withheld'};
      raw['secret'] = 'not in public prompts';
      expect(jsonEncode(_prompts(b)), isNot(contains('outcome withheld')));
      expect(jsonEncode(_prompts(b)), isNot(contains('not in public prompts')));
      raw['member'] = a.uuid();
      expect(_rows(b, id), isNull);
      raw['member'] = a.viewer;
      raw['choices'] = ['yes', 'yes'];
      expect(_rows(b, id), isNull);
      expect(_prompts(b), isEmpty);
      raw['choices'] = _choices;
      raw['created_at'] = a.now();
      expect(_rows(a, id), isEmpty);
      expect(_rows(b, id), isNull);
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
      'custom situation writer, review, owner answers, question, remove $variant',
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
        final (a, b) = LocalWorld.pair69();
        await t.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('review-screen'),
            child: LocalPlayground(temporary: true, world: a),
          ),
        );
        await t.pumpAndSettle();
        await _tap(t, 'place-home69');
        await _tap(t, 'place-create70');
        await t.enterText(key('place-question70'), _prompt);
        await t.enterText(key('place-option70-0'), _choices.first);
        await t.enterText(key('place-option70-1'), _choices.last);
        await t.pumpAndSettle();
        await _tap(t, 'place-check70');
        expect(_prompts(a), isEmpty);
        await _tap(t, 'place-edit70');
        expect(
          t.widget<TextField>(key('place-question70')).controller!.text,
          _prompt,
        );
        await saveReview(t, 'local-ask70-$variant');
        await _tap(t, 'place-check70');
        await _tap(t, 'place-publish70');
        expect(key('place-waiting70'), findsOneWidget);
        final id = _prompts(a).single['id'] as String;
        expect(key('place-writer69-$id'), findsNothing);
        expect(_rows(b, id), isNull);
        final scope = ProviderScope.containerOf(
          t.element(key('place69')),
          listen: false,
        );
        b.mutate(_vote(id));
        await scope.read(liveProvider.notifier).refresh();
        await t.pumpAndSettle();
        expect(key('place-waiting70'), findsNothing);
        expect(find.text(_action), findsOneWidget);
        final row = _rows(a, id)!.single;
        await saveReview(t, 'local-host70-$variant');
        await _tap(t, "place-reply69-${row['id']}");
        await t.enterText(key('place-comment69'), _question);
        await t.pumpAndSettle();
        await _tap(t, 'place-post69');
        expect(_comments(_rows(b, id)!.single).single['body'], _question);
        await _tap(t, 'place-delete70');
        await _tap(t, 'live-confirm');
        expect(_prompts(b), isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
