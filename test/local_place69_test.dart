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
const _reply = 'إيه اللي خلاك تختار الوقت ده؟';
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
List<Json> _comments(Json row) =>
    (row['comments'] as List).whereType<Json>().toList();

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

void main() {
  final denied = throwsA(isA<CommunityError>());
  test(
    'place69 blind gate is by exact topic and viewer and never exposed by generic posts',
    () {
      final w = LocalWorld.seeded();
      final original = w.posts.length;
      expect(w.placeView69(), {
        'answered': <String>[],
        'rounds': <String, dynamic>{},
      });
      expect(
        jsonEncode(w.snapshot()),
        isNot(contains('هوصّله وفي طريق الرجوع')),
      );
      w.mutate(_answer);
      expect(w.posts.length, original);
      expect(_rows(w), hasLength(3));
      expect(_rows(w).where((r) => r['sample'] == true), hasLength(2));
      expect(_rows(w, 'trust'), isEmpty);
      expect(_rows(w).last['member'], w.viewer);
      final next = LocalWorld.decode(w.encode());
      expect(next.placeView69(), w.placeView69());
      next.useExample(next.examples[1]);
      expect(_rows(next), isEmpty);
      expect(jsonEncode(next.snapshot()), isNot(contains(_what)));
      next.mutate({..._answer, 'action': 'هطلب منه يمر عليّا الأول.'});
      expect(_rows(next), hasLength(4));
      expect(_rows(next).any((r) => r['action'] == _what), isTrue);
    },
  );
  test(
    'place69 rejects invalid or repeated answers, stale authors and contact text',
    () {
      final w = LocalWorld.seeded();
      for (final bad in <Json>[
        {'vote': null},
        {'vote': -1},
        {'vote': 4},
        {'vote': '0'},
        {'scenario': 'gone'},
        {'action': 'قصير'},
        {'action': '  '},
        {'why': _what},
        {'action': 'اكتر من\nسطر'},
        {'viewer': w.examples[1]},
        {'why': 'تعالى على https://example.com'},
        {'action': 'كلمني على 0123', 'why': '4567890'},
        {'why': 'س' * 241},
      ]) {
        expect(
          () => w.mutate({..._answer, ...bad}),
          denied,
          reason: bad.toString(),
        );
      }
      expect(_rows(w), isEmpty);
      w.mutate(_answer);
      expect(() => w.mutate({..._answer, 'vote': 1}), denied);
      expect(_rows(w).last['vote'], 0);
    },
  );
  test(
    'place69 adds an exact comment and reply, respects blocks and cascading withdrawals',
    () {
      final w = LocalWorld.seeded();
      final me = w.viewer, other = w.examples[1];
      w.mutate(_answer);
      final id = _rows(w).last['id'];
      final comment = <String, dynamic>{
        'op': 'place69',
        'task': 'comment',
        'scenario': 'friend',
        'answer': id,
        'body': _reply,
      };
      expect(() => w.mutate(comment), denied);
      w.useExample(other);
      expect(() => w.mutate(comment), denied);
      w.mutate({..._answer, 'action': 'هتصل بيه أفهم منه الأول.'});
      expect(() => w.mutate({...comment, 'body': '0112223333355'}), denied);
      w.useExample(me);
      w.mutate({'op': 'follow', 'member': other, 'enabled': false});
      w.mutate({'op': 'safety67', 'choice': 'limitedReplies', 'enabled': true});
      w.useExample(other);
      expect(
        () => w.mutate(comment),
        throwsA(
          isA<CommunityError>().having(
            (e) => e.code,
            'code',
            'gh_limited_reply',
          ),
        ),
      );
      w.useExample(me);
      w.mutate({
        'op': 'safety67',
        'choice': 'limitedReplies',
        'enabled': false,
      });
      w.useExample(other);
      w.mutate(comment);
      expect(() => w.mutate(comment), denied);
      final target = _comments(
        _rows(w).singleWhere((r) => r['id'] == id),
      ).single['id'];
      w.useExample(me);
      expect(
        () => w.mutate({
          ...comment,
          'answer': _rows(w).first['id'],
          'target': target,
        }),
        denied,
      );
      w.mutate({
        ...comment,
        'target': target,
        'body': 'عشان لما يخلص هنبقى أهدى.',
      });
      expect(
        _comments(_rows(w).singleWhere((r) => r['id'] == id)),
        hasLength(2),
      );
      w.mutate({'op': 'block', 'member': other, 'enabled': true});
      expect(_comments(_rows(w).singleWhere((r) => r['id'] == id)), isEmpty);
      w.useExample(other);
      expect(_rows(w).any((r) => r['id'] == id), isFalse);
      expect(() => w.mutate(comment), denied);
      w.useExample(me);
      w.mutate({'op': 'block', 'member': other, 'enabled': false});
      final withdraw = {
        'op': 'place69',
        'task': 'withdraw',
        'scenario': 'friend',
        'id': id,
      };
      w.useExample(other);
      expect(() => w.mutate(withdraw), denied);
      w.useExample(me);
      w.mutate(withdraw);
      expect(_rows(w), isEmpty);
      expect(jsonEncode(w.place69), isNot(contains(_reply)));
      w.mutate(_answer);
      expect(_rows(w).last['id'], isNot(id));
      expect(_comments(_rows(w).last), isEmpty);
      w.erasePlace69(me);
      expect(_rows(w), isEmpty);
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
      'place69 blind reply before results, revise, reveal, respond and return $variant',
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
        await saveReview(t, 'local-place69-$variant');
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
        final row = _rows(w).first;
        final nickname = LiveState.fromJson(
          w.feed(),
        ).board!.members[row['member']]!.name;
        expect(find.textContaining(nickname), findsNothing);
        await saveReview(t, 'local-reveal69-$variant');
        await _tap(t, 'place-mask69');
        expect(find.textContaining(nickname), findsOneWidget);
        await _tap(t, "place-reply69-${row['id']}");
        await t.enterText(key('place-comment69'), _reply);
        await t.pumpAndSettle();
        await _tap(t, 'place-post69');
        expect(_comments(_rows(w).first).single['body'], _reply);
        expect(find.text(_reply), findsOneWidget);
        await _tap(t, 'place-scenario69-work');
        expect(find.text(_reply), findsNothing);
        expect(key('place-poll69'), findsNothing);
        await _tap(t, 'place-scenario69-friend');
        expect(find.text(_reply), findsOneWidget);
        await _tap(t, "place-withdraw69-${_rows(w).last['id']}");
        await _tap(t, 'live-confirm');
        expect(_rows(w), isEmpty);
        expect(key('place-poll69'), findsNothing);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
