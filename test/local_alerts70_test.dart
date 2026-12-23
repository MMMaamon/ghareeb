import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart' show key;

const _prompt = 'صاحبي بيتأخر عن معاده كل مرة. أعمل إيه المرة الجاية؟';
const _answer = 'هسأله لو في وقت أنسب ليه.';
const _comment = 'هتستنى شوية ولا هتكلّمه قبل ما تنزل؟';
const _result = 'اتفقنا نأكد على بعض قبلها بساعة.';

void main() {
  late LocalWorld w;
  late String a, b, c, d, scenario;

  void say(String member, String task, [Json data = const {}]) {
    w.useExample(member);
    w.mutate({
      'op': 'place69',
      'task': task,
      if (task != 'create') 'scenario': scenario,
      ...data,
    });
  }

  String ask() {
    final id = w.uuid();
    say(a, 'create', {
      'id': id,
      'prompt': _prompt,
      'choices': ['أستناه', 'أعتذر له'],
    });
    return id;
  }

  Json visible(String member) {
    w.useExample(member);
    return w.feed();
  }

  List<Json> events(String member) => LiveState.fromJson(
    visible(member),
  ).activity.where((r) => r.containsKey('scenario')).toList();

  String vote(String member) {
    say(member, 'answer', {
      'vote': 0,
      'action': _answer,
      'why': 'ممكن يكون عنده ظرف منعُه من الحضور في المعاد.',
    });
    final rows = (w.placeView69()['rounds'] as Json)[scenario] as List;
    return rows.whereType<Json>().singleWhere(
          (r) => r['member'] == member,
        )['id']
        as String;
  }

  String comment(String member, String root, {String? to}) {
    say(member, 'comment', {
      'answer': root,
      'body': _comment,
      if (to != null) 'target': to,
    });
    final rows = (w.placeView69()['rounds'] as Json)[scenario] as List;
    final turn = rows.whereType<Json>().singleWhere((r) => r['id'] == root);
    return (turn['comments'] as List).whereType<Json>().last['id'] as String;
  }

  String revisit() {
    w.useExample(a);
    w.mutate({
      'op': 'return70',
      'scenario': scenario,
      'action': 'اتكلمت معاه وهو راجع من الشغل.',
      'result': _result,
    });
    final places = w.feed()['place69'] as Json;
    return ((places['returns'] as Json)[scenario] as Json)['id'] as String;
  }

  setUp(() {
    w = LocalWorld.seeded();
    [a, b, c, d] = w.examples;
    scenario = ask();
  });

  test(
    'Hosts receive only their own answers. A comment on a comment reaches its exact recipient',
    () {
      final first = vote(b);
      vote(c);
      final question = comment(a, first);
      final response = comment(c, first, to: question);
      expect(events(b).single['id'], question);
      expect(events(b).single['kind'], 'placeComment');
      expect(events(c), isEmpty);
      final host = events(a);
      expect(host.map((r) => r['kind']), [
        'placeReply',
        'placeAnswer',
        'placeAnswer',
      ]);
      expect(host.first['id'], response);
      expect(host.last['id'], first);
      expect(jsonEncode(host), isNot(contains(_comment)));
      expect(jsonEncode(host), isNot(contains(_answer)));
      expect(jsonEncode(host), isNot(contains('vote')));
      expect(events(d), isEmpty);
      expect(jsonEncode(visible(d)), isNot(contains(_comment)));
      w = LocalWorld.decode(w.encode());
      expect(events(a), host);
      say(a, 'withdraw', {'id': question});
      expect(events(b), isEmpty);
      expect(events(a).map((r) => r['kind']), ['placeAnswer', 'placeAnswer']);
      say(b, 'withdraw', {'id': first});
      expect(events(a).single['actor'], c);
      say(a, 'delete');
      expect(events(a), isEmpty);
      expect(events(c), isEmpty);
    },
  );

  test(
    'Hiding, reporting, blocking or deleting the owner removes related activity and content',
    () {
      final answer = vote(b);
      final reply = comment(a, answer);
      say(b, 'report', {'reason': 'abuse', 'id': reply});
      expect(events(b), isEmpty);
      expect(jsonEncode(visible(b)), isNot(contains(_comment)));
      expect(events(a).single['id'], answer);
      say(a, 'hide', {'id': answer});
      expect(events(a), isEmpty);
      vote(c);
      revisit();
      expect(events(c).single['kind'], 'placeReturn');
      say(c, 'hide');
      expect(events(c), isEmpty);
      expect(jsonEncode(visible(c)), isNot(contains(_result)));
      vote(d);
      expect(events(a).first['actor'], d);
      w.mutate({'op': 'block', 'member': d, 'enabled': true});
      expect(events(a).map((r) => r['actor']), [c]);
      w.erasePlace69(a);
      for (final id in [a, b, c, d]) {
        expect(events(id), isEmpty);
      }
    },
  );

  test(
    'A follow-up only notifies current participants once and never treats a late join as new activity',
    () {
      final id = vote(b);
      final update = revisit();
      expect(events(b).single['id'], update);
      expect(events(a).single['id'], id);
      expect(events(c), isEmpty);
      expect(jsonEncode(visible(c)), isNot(contains(_result)));
      vote(c);
      expect(events(c), isEmpty);
      say(b, 'withdraw', {'id': id});
      expect(events(b), isEmpty);
      expect(jsonEncode(visible(b)), isNot(contains(_result)));
      vote(b);
      expect(events(b), isEmpty);
      w.useExample(a);
      w.mutate({'op': 'return70', 'scenario': scenario, 'withdraw': update});
      final fresh = revisit();
      expect(events(b).single['id'], fresh);
      expect(events(c).single['id'], fresh);
      w.useExample(a);
      w.mutate({'op': 'return70', 'scenario': scenario, 'withdraw': fresh});
      expect(events(b), isEmpty);
      expect(events(c), isEmpty);
    },
  );

  test(
    'Participants control their own attention badge and read state, independently of the activity history',
    () {
      final id = vote(b);
      comment(a, id);
      revisit();
      LiveState current() => LiveState.fromJson(visible(b));
      List<String> unread() {
        final s = current();
        return s.activity
            .where((r) => r.containsKey('scenario') && s.unread(r))
            .map((r) => r['kind'] as String)
            .toList();
      }

      expect(unread(), ['placeReturn', 'placeComment']);
      void mute(String pref, bool on) =>
          w.mutate({'op': 'safety67', 'choice': pref, 'enabled': on});
      mute('quietReplies', true);
      expect(unread(), ['placeReturn']);
      mute('quietWatch', true);
      expect(unread(), isEmpty);
      expect(events(b), hasLength(2));
      mute('quietReplies', false);
      expect(unread(), ['placeComment']);
      w.mutate({'op': 'seen'});
      expect(unread(), isEmpty);
      final host = LiveState.fromJson(visible(a));
      expect(host.unread(events(a).single), isTrue);
    },
  );

  test(
    'Built-in rounds send direct comment alerts but never show participation to non-voters',
    () {
      scenario = 'friend';
      final id = vote(b);
      expect(events(a), isEmpty);
      vote(a);
      final text = comment(a, id);
      expect(events(b).single['id'], text);
      expect(events(c), isEmpty);
      expect(events(d), isEmpty);
      (w.place69[text] as Json).remove('created_at');
      expect(events(b), isEmpty);
    },
  );

  test(
    'Forged cross-viewer, stale and duplicate round alerts are not rehydrated by the parser',
    () {
      final ans = vote(b);
      final row = events(a).single;
      final forged = [
        {...row, 'scenario': 'friend'},
        {...row, 'actor': d},
        {...row, 'kind': 'placeReply'},
        {...row, 'created_at': '2020-01-01T12:00:00.000Z'},
      ];
      final canonical = LiveState.fromJson({
        ...visible(a),
        'activity': [
          ...forged,
          {...row, 'body': 'injected'},
          row,
        ],
      });
      expect(canonical.activity, [row]);
      expect(
        LiveState.fromJson({
          ...visible(d),
          'activity': [row],
        }).activity,
        isEmpty,
      );
      say(b, 'withdraw', {'id': ans});
      expect(
        LiveState.fromJson({
          ...visible(a),
          'activity': [row],
        }).activity,
        isEmpty,
      );
    },
  );

  testWidgets(
    'Activity opens the exact custom scenario with aliases masked and refuses stale taps',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      SharedPreferences.setMockInitialValues({});
      final id = vote(b);
      ask();
      w.useExample(a);
      await t.pumpWidget(LocalPlayground(temporary: true, world: w));
      await t.pumpAndSettle();
      Future<void> tap(String id) async {
        final item = key(id);
        expect(item, findsOneWidget, reason: id);
        if (item.hitTestable().evaluate().isEmpty) {
          await Scrollable.ensureVisible(t.element(item), alignment: .4);
          await t.pumpAndSettle();
        }
        await t.tap(item);
        await t.pumpAndSettle();
      }

      await tap('live-tab-2');
      await tap('live-activity-place');
      expect(find.text(_prompt), findsOneWidget);
      expect(
        find.textContaining(w.members[b]!['name'] as String),
        findsNothing,
      );
      expect(find.text(_answer), findsNothing);
      await tap('live-event-$id');
      expect(key('place69'), findsOneWidget);
      expect(key('place-poll69'), findsOneWidget);
      expect(key('place-waiting70'), findsNothing);
      expect(
        find.textContaining(w.members[b]!['name'] as String),
        findsNothing,
      );
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      say(b, 'withdraw', {'id': id});
      w.useExample(a);
      await tap('live-event-$id');
      expect(key('place69'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
    },
  );
}
