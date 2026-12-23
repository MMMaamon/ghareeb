import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  late LocalWorld w;
  late String a, b, c, d, post;
  const words = 'حكيت لزميلي حاجة خاصة، فحكاها لكل اللي معانا في الشغل.';

  Matcher denied(String code) =>
      throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

  void act(String actor, String op, Json data) {
    w.useExample(actor);
    w.mutate({'op': op, 'viewer': actor, ...data});
  }

  String publish(String actor, String body, {String? parent, String? target}) {
    final id = w.uuid();
    act(actor, 'publish', {
      'id': id,
      'topic': 'life',
      'kind': parent == null ? 'story' : 'reply',
      'body': body,
      'parent': parent,
      if (target != null) 'replyTo': target,
    });
    return id;
  }

  void judge(String actor, String op) =>
      act(actor, 'safety67', {'choice': op, 'post': post});
  void report(String id) =>
      act(id, 'report', {'post': post, 'reason': 'privacy'});
  void pref(String actor, String id, {bool enabled = true}) =>
      act(actor, 'safety67', {'choice': id, 'enabled': enabled});

  List<Json> read(String actor, [String key = 'queue']) {
    w.useExample(actor);
    return (w.safetyView67()[key] as List).cast<Json>();
  }

  setUp(() {
    w = LocalWorld.seeded();
    [a, b, c, d] = w.examples;
    post = publish(b, words);
  });

  test(
    'Separate reviewers, no identity in the task, protected appeals and stale reads',
    () {
      report(a);
      judge(a, 'refer');
      expect(read(b, 'cases'), isEmpty);
      expect(read(d), isEmpty);
      expect(read(a, 'cases').single['status'], 'referred');
      final task = read(c).single;
      for (final private in [a, b, words]) {
        expect(jsonEncode(task), isNot(contains(private)));
      }
      expect(w.reviewWords69(post, 'referred'), words);
      expect(w.reviewWords69(post, 'appealed'), isNull);
      for (final id in [a, b, d]) {
        expect(() => judge(id, 'hide'), denied('gh_missing'));
        expect(w.reviewWords69(post, 'referred'), isNull);
      }
      judge(c, 'pause');
      expect(w.reviewWords69(post, 'referred'), isNull);
      expect(w.visible(d, post), isFalse);
      judge(b, 'appeal');
      expect(w.safetyView67()['paused'], isTrue);
      w = LocalWorld.decode(w.encode());
      for (final id in [a, b, c]) {
        expect(() => judge(id, 'restore'), denied('gh_missing'));
        expect(w.reviewWords69(post, 'appealed'), isNull);
      }
      expect(read(d).single['status'], 'appealed');
      expect(jsonEncode(w.feed()), isNot(contains(words)));
      expect(w.reviewWords69(post, 'appealed'), words);
      judge(d, 'restore');
      expect(w.visible(c, post), isTrue);
      expect(w.visible(a, post), isFalse);
      expect(read(b, 'cases').single['status'], 'restored');
      expect(w.safetyView67()['paused'], isFalse);
      expect(() => judge(d, 'keep'), denied('gh_missing'));
    },
  );

  test(
    'Disqualification, lack of a neutral reviewer and withdrawal revoke read and write access',
    () {
      report(a);
      judge(a, 'refer');
      expect(read(c), hasLength(1));
      act(c, 'block', {'member': b, 'enabled': true});
      expect(read(c), isEmpty);
      expect(() => judge(c, 'hide'), denied('gh_missing'));
      expect(read(d), hasLength(1));
      report(d);
      expect(read(d), isEmpty);
      expect(read(a, 'cases').single['waiting'], isTrue);
      expect(() => judge(d, 'close'), denied('gh_missing'));
      act(b, 'withdraw', {'post': post});
      expect(read(a, 'cases'), isEmpty);
      expect(read(c), isEmpty);
      expect(w.reviewWords69(post, 'referred'), isNull);
    },
  );

  test(
    'Only followed accounts may submit new direct and nested replies when limited',
    () {
      act(b, 'follow', {'member': d, 'enabled': false});
      act(c, 'follow', {'member': d, 'enabled': false});
      final reply = publish(c, 'أنا كنت هسأله ليه حكى.', parent: post);
      pref(b, 'limitedReplies');
      pref(c, 'limitedReplies');
      w = LocalWorld.decode(w.encode());
      for (final anchor in [null, reply]) {
        expect(
          () => publish(d, 'هسأله بيني وبينه.', parent: post, target: anchor),
          denied('gh_limited_reply'),
        );
      }
      act(c, 'follow', {'member': d, 'enabled': true});
      publish(d, 'ممكن تكلمه لوحده.', parent: post, target: reply);
      pref(b, 'limitedReplies', enabled: false);
      publish(d, 'أنا كنت هستنى شوية.', parent: post);
      expect(w.visible(d, reply), isTrue);
    },
  );

  test(
    'Quiet categories only change badges for the current persona and leave their activity intact',
    () {
      publish(c, 'ممكن تتكلم معاه بهدوء.', parent: post);
      pref(b, 'quietReplies');
      pref(b, 'quietReactions');
      pref(b, 'quietFollowing');
      w = LocalWorld.decode(w.encode());
      final state = LiveState.fromJson(w.feed());
      expect(
        state.activity.where((item) => item['kind'] == 'reply'),
        isNotEmpty,
      );
      bool unread(LiveState state, String kind) => state.unread({
        'kind': kind,
        'created_at': DateTime.now()
            .add(const Duration(days: 1))
            .toIso8601String(),
      });
      for (final k in [
        'reply',
        'quote',
        'opinion',
        'impact',
        'thanks',
        'follow',
      ]) {
        expect(unread(state, k), isFalse);
      }
      expect(unread(state, 'watch'), isTrue);
      pref(b, 'quietWatch');
      expect(unread(LiveState.fromJson(w.feed()), 'watch'), isFalse);
      w.useExample(c);
      expect(unread(LiveState.fromJson(w.feed()), 'reply'), isTrue);
    },
  );

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final v = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets(
      'Only assigned reviewer may open the original text on demand $v',
      (t) async {
        report(a);
        judge(a, 'refer');
        w.useExample(c);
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
        Future<void> tap(String id) async {
          final target = key(id);
          if (target.hitTestable().evaluate().isEmpty) {
            await Scrollable.ensureVisible(t.element(target), alignment: .4);
            await t.pumpAndSettle();
          }
          await t.tap(target);
          await t.pumpAndSettle();
        }

        await tap('live-tab-4');
        if (key('account-safety67').evaluate().isEmpty) {
          await t.scrollUntilVisible(
            key('account-safety67'),
            180,
            scrollable: find
                .descendant(
                  of: find.byKey(const PageStorageKey('live-account')),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await t.pumpAndSettle();
        }
        await tap('account-safety67');
        await tap('safety67-review');
        expect(find.text(words), findsNothing);
        if (key('safety69-read-$post').evaluate().isEmpty) {
          await t.scrollUntilVisible(
            key('safety69-read-$post'),
            160,
            scrollable: find
                .descendant(
                  of: key('safety67-screen'),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await t.pumpAndSettle();
        }
        await tap('safety69-read-$post');
        expect(find.text(words), findsOneWidget);
        await Scrollable.ensureVisible(
          t.element(find.text(words)),
          alignment: .5,
        );
        await t.pumpAndSettle();
        await saveReview(t, 'local-review69-$v');
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpAndSettle();
      },
    );
  }
}
