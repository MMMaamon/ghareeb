import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

const _first = 'سؤالك خلاني أسمع صاحبي للآخر قبل ما أحكم عليه.';
const _reply = 'حلو إنك اديته فرصة. إيه اللي اتغيّر بعدها؟';
const _draft = 'مسودة خاصة لسه ما بعتهاش';

// Only the platform crypto bridge is replaced. The widget, local transport,
// mutual follow rules, session switching and inbox projections are real.
// Keep fixture text in this test object. Persist only opaque fixture handles.
class _FixtureVault {
  _FixtureVault(this.world);
  final LocalWorld world;
  int created = 0;
  final records = <String, Json>{};
  final opened = <String, Set<String>>{};

  Future<Json> call(Json input) async {
    if (input['op'] == 'create') {
      final id = ++created;
      return {
        'local': 'fixture-key-$id',
        'vault': <String, dynamic>{
          'pub': '04${id.toRadixString(16).padLeft(128, '0')}',
        },
      };
    }
    final who = world.viewer;
    final sender = input['sender'] as String,
        recipient = input['recipient'] as String;
    final peer = sender == who ? recipient : sender;
    final id = input['id'] as String;
    if ((sender != who && recipient != who) ||
        input['local'] == null ||
        input['local'] != world.exampleSessions[who] ||
        input['peer'] == null ||
        input['peer'] != world.publicKeys[peer] ||
        input['channel'] == null) {
      throw StateError(
        'The wrong local character tried to open a conversation',
      );
    }
    if (input['op'] == 'seal' && sender == who) {
      final box = (records.length + 1).toRadixString(16).padLeft(128, '0');
      records[box] = {
        'id': id,
        'sender': sender,
        'recipient': recipient,
        'channel': input['channel'],
        'body': input['body'],
      };
      return {'box': box};
    }
    final sealed = records[input['box']];
    if (input['op'] != 'open' ||
        sealed == null ||
        sealed['id'] != id ||
        sealed['sender'] != sender ||
        sealed['recipient'] != recipient ||
        sealed['channel'] != input['channel']) {
      throw StateError('The local envelope changed context');
    }
    opened.putIfAbsent(id, () => <String>{}).add(who);
    return {'body': sealed['body']};
  }
}

Future<void> _tap(WidgetTester t, String id) async {
  final target = key(id);
  expect(target, findsOneWidget, reason: id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _as(WidgetTester t, LocalWorld world, String id) async {
  await _tap(t, 'local-picker');
  await _tap(t, 'local-person-$id');
  expect(world.viewer, id);
  expect(key('live-chat-body'), findsNothing);
  for (final text in [_first, _reply, _draft]) {
    expect(find.text(text), findsNothing);
    expect(jsonEncode(world.snapshot()), isNot(contains(text)));
    expect(world.encode(), isNot(contains(text)));
  }
}

Future<void> _openInbox(WidgetTester t) async {
  await _tap(t, 'live-tab-3');
  expect(key('live-inbox'), findsOneWidget);
  expect(find.text(_first), findsNothing);
  expect(find.text(_reply), findsNothing);
}

Future<void> _chat(WidgetTester t, String peer) async {
  await _openInbox(t);
  await _tap(t, 'live-direct-$peer');
  expect(key('live-chat'), findsOneWidget);
  expect(t.widget<TextField>(key('live-chat-body')).controller!.text, isEmpty);
}

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
  expect(key('live-inbox'), findsOneWidget);
  expect(key('live-chat'), findsNothing);
}

Future<String> _send(
  WidgetTester t,
  LocalWorld w,
  String peer,
  String text,
) async {
  final original = w.messages.length;
  await t.enterText(key('live-chat-body'), text);
  await _tap(t, 'live-chat-send');
  expect(w.messages, hasLength(original + 1));
  final last = w.messages.last;
  expect(last['actor'], w.viewer);
  expect(last['member'], peer);
  expect(last['box'], isA<String>());
  expect(last.containsKey('body'), isFalse);
  expect(w.encode(), isNot(contains(text)));
  expect(find.text(text), findsOneWidget);
  expect(t.widget<TextField>(key('live-chat-body')).controller!.text, isEmpty);
  return last['id'] as String;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  testWidgets(
    'Local characters exchange, read and reply without leaking a draft or changing audiences',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      SharedPreferences.setMockInitialValues({});
      final world = LocalWorld.seeded();
      final a = world.examples[0],
          b = world.examples[1],
          other = world.examples.last;
      final vault = _FixtureVault(world);
      await t.pumpWidget(
        LocalPlayground(temporary: true, world: world, vault: vault.call),
      );
      await t.pumpAndSettle();
      expect(world.viewer, a);
      expect(world.mutual(a, b), isTrue);
      await _chat(t, b);
      final firstId = await _send(t, world, b, _first);
      expect(world.hasUnread(b), isTrue);
      expect(world.hasUnread(other), isFalse);
      final sent = t.widget<Text>(key('live-receipt-$firstId')).data;
      await t.enterText(key('live-chat-body'), _draft);
      await _back(t);

      await _as(t, world, other);
      await _openInbox(t);
      expect(key('live-direct-$a'), findsNothing);
      expect(key('live-direct-$b'), findsNothing);
      expect(world.hasUnread(b), isTrue);
      expect(vault.opened[firstId], {a});

      await _as(t, world, b);
      await _chat(t, a);
      expect(find.text(_first), findsOneWidget);
      expect(find.text(_draft), findsNothing);
      expect(world.hasUnread(b), isFalse);
      expect(vault.opened[firstId], {a, b});
      final replyId = await _send(t, world, a, _reply);
      expect(world.hasUnread(a), isTrue);
      await _back(t);

      await _as(t, world, a);
      await _chat(t, b);
      expect(find.text(_first), findsOneWidget);
      expect(find.text(_reply), findsOneWidget);
      expect(find.text(_draft), findsNothing);
      expect(t.widget<Text>(key('live-receipt-$firstId')).data, isNot(sent));
      expect(vault.opened[replyId], {a, b});
      expect(world.hasUnread(a), isFalse);
      expect(world.messages, hasLength(2));
      expect(world.messages.first['channel'], world.messages.last['channel']);
      expect(world.publicKeys[a], isNot(world.publicKeys[b]));
      expect(vault.records, hasLength(2));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
