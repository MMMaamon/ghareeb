import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

const _writer = 'موج 781245';
const _peer = 'ورق 947826';
const _root = 'الفريق شكرني على فكرة زميلي وسكتّ.';
const _suggestion = 'ممكن تردّ في نفس المجموعة وتقول الفكرة لمين؟';
const _update = 'كتبت إن الفكرة فكرته، وسيبت له يشرحها بنفسه.';
const _earlier = 'كلمت زميلي واعتذرت له.';
const _other = 'بعتّ له رسالة وسألته إيه اللي يناسبه.';
const _wrong = 'ردّ من شخص تاني مش صاحب الموقف.';

String _at(int minute) =>
    DateTime.utc(2026, 12, 18, 10, minute).toIso8601String();

Json _person(String id, String name, int avatar) => {
  'id': id,
  'name': name,
  'avatar': avatar,
  'created_at': _at(0),
  'points': 0,
};

Json _entry(
  String id,
  String author,
  int minute,
  String text, {
  String? root,
  String? replyTo,
  String? intent,
  String topic = 'work',
}) => {
  'id': id,
  'author_id': author,
  'body': text,
  'topic': topic,
  'kind': root == null ? 'story' : 'reply',
  'created_at': _at(minute),
  'voted': false,
  'helpful': 0,
  if (root != null) 'parent_id': root,
  if (replyTo != null) 'reply_to': replyTo,
  if (intent != null) 'intent': intent,
};

class _Stories {
  final entries = [
    _entry('idea', 'owner', 1, _root),
    _entry(
      'story',
      'another',
      2,
      'كنت ناوي أزور صاحبي من غير معاد.',
      topic: 'relations',
    ),
    _entry('earlier', 'owner', 3, _earlier, root: 'idea', intent: 'repaired'),
    _entry('advice', 'peer', 4, _suggestion, root: 'idea', intent: 'ask'),
    _entry(
      'other',
      'another',
      5,
      _other,
      root: 'story',
      topic: 'relations',
      intent: 'changed',
    ),
    _entry(
      'result',
      'owner',
      6,
      _update,
      root: 'idea',
      replyTo: 'advice',
      intent: 'tried',
    ),
  ];
  final blocked = <String>{};
  final watched = <String>{};
  final activity = <Json>[];
  final writes = <Json>[];

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final op = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      writes.add(op);
      if (op['op'] == 'watch') {
        final post = op['post'] as String;
        if (op['enabled'] == true) {
          watched.add(post);
        } else {
          watched.remove(post);
        }
      }
      return http.Response('{"ok":true}', 200);
    }
    final members = [
      _person('owner', _writer, 3),
      _person('peer', _peer, 1),
      _person('another', 'وتر 423561', 6),
    ];
    final data = {
      'signedIn': true,
      'me': _person('me', 'سحاب 672854', 7),
      'members': members,
      'blocked': members.where((m) => blocked.contains(m['id'])).toList(),
      'watched': watched.toList(),
      'activity': activity,
      'post_intents': true,
      // Newest-first results intentionally place the update before its source.
      'posts': entries.reversed.toList(),
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<void> _press(WidgetTester t, String id) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final list = find.descendant(
      of: find.byType(RefreshIndicator),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: list.first,
      maxScrolls: 12,
    );
    await t.pumpAndSettle();
  }
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<_Stories> _open(
  WidgetTester t,
  Size size, {
  double scale = 1,
  bool dark = false,
  bool outcomes = true,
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
  final prefs = await SharedPreferences.getInstance();
  final api = _Stories();
  final client = MockClient(api.handle);
  addTearDown(client.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        liveHttpProvider.overrideWithValue(client),
        localStoreProvider.overrideWithValue(prefs),
      ],
      child: const RepaintBoundary(
        key: ValueKey('review-screen'),
        child: LiveNetwork(),
      ),
    ),
  );
  await t.pumpAndSettle();
  if (outcomes) await _press(t, 'live-feed-outcomes');
  return api;
}

Future<_Stories> _openRecipientActivity(WidgetTester t) async {
  final api = await _open(t, const Size(390, 844), outcomes: false);
  api.entries.singleWhere((row) => row['id'] == 'advice')['author_id'] = 'me';
  api.entries.add(
    _entry(
      'comment',
      'peer',
      7,
      'ممكن كمان تسيب له مساحة يشرح.',
      root: 'idea',
      replyTo: 'advice',
    ),
  );
  api.activity.addAll([
    {
      'id': 'ordinary',
      'kind': 'reply',
      'actor': 'peer',
      'post': 'comment',
      'created_at': _at(7),
    },
    {
      'id': 'notice',
      'kind': 'update',
      'actor': 'owner',
      'post': 'result',
      'created_at': _at(6),
    },
  ]);
  await _press(t, 'live-refresh');
  await _press(t, 'live-tab-2');
  expect(key('live-event-ordinary'), findsOneWidget);
  expect(key('live-event-notice'), findsOneWidget);
  await _press(t, 'live-activity-update');
  expect(key('live-event-ordinary'), findsNothing);
  for (final words in [_update, 'ربط تحديثه بردّك']) {
    expect(
      find.descendant(
        of: key('live-event-notice'),
        matching: find.textContaining(words),
      ),
      findsOneWidget,
    );
  }
  return api;
}

Finder _card(String update) => key('live-outcome-card-$update');
Finder _line(String update, String words) =>
    find.descendant(of: _card(update), matching: find.textContaining(words));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  testWidgets(
    'History keeps chronological order and jumps to the selected update in the same thread',
    (t) async {
      final api = await _open(t, const Size(1024, 1550));
      await _press(t, 'live-outcome-context-idea');
      await _press(t, 'live-thread-history');
      expect(key('live-thread-history-sheet'), findsOneWidget);
      final first = key('live-thread-history-open-earlier');
      final last = key('live-thread-history-open-result');
      expect(t.getTopLeft(first).dy, lessThan(t.getTopLeft(last).dy));
      expect(key('live-thread-history-open-other'), findsNothing);
      expect(find.textContaining(_writer), findsNothing);
      await _press(t, 'live-thread-history-open-earlier');
      expect(key('live-thread-history-sheet'), findsNothing);
      expect(
        find.descendant(
          of: key('live-thread-entry-earlier'),
          matching: key('live-thread-share-reply'),
        ),
        findsOneWidget,
      );
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'An update menu follows its original discussion, not its author',
    (t) async {
      final api = await _open(t, const Size(390, 844));
      for (final enable in [true, false]) {
        await _press(t, 'live-menu-result');
        expect(key('live-share-result'), findsOneWidget);
        await _press(t, 'live-watch-result');
        expect(api.writes.last['post'], 'idea');
        expect(api.writes.last['op'], 'watch');
        expect(api.writes.last['enabled'], enable);
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'Searching visible updates can recover an earlier turn and clear back to the latest',
    (t) async {
      await _open(t, const Size(390, 844));
      await _press(t, 'live-search-button');
      await t.enterText(key('live-search'), 'واعتذرت');
      await t.pumpAndSettle();
      expect(_card('earlier'), findsOneWidget);
      expect(_card('result'), findsNothing);
      await _press(t, 'live-search-button');
      expect(_card('earlier'), findsNothing);
      expect(_card('result'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('A masked update opens the exact turn at $variant', (t) async {
      final api = await _open(t, size, scale: scale, dark: dark);
      expect(_card('result'), findsOneWidget);
      expect(key('live-outcome-pick'), findsNothing);
      for (final words in [_root, _suggestion, _update]) {
        expect(_line('result', words), findsOneWidget);
      }
      expect(find.textContaining(_writer), findsNothing);
      expect(find.textContaining(_peer), findsNothing);
      expect(find.textContaining(_earlier), findsNothing);
      await saveReview(t, 'live-outcomes-$variant');
      await _press(t, 'live-outcome-open-result');
      expect(key('live-thread-body-result'), findsOneWidget);
      expect(
        find.descendant(
          of: key('live-thread-entry-result'),
          matching: key('live-thread-share-reply'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining(_writer), findsNothing);
      expect(find.textContaining(_peer), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'The recipient opens the update linked to their suggestion from activity',
    (t) async {
      await _openRecipientActivity(t);
      await _press(t, 'live-event-notice');
      expect(key('live-thread-body-result'), findsOneWidget);
      expect(
        find.descendant(
          of: key('live-thread-entry-result'),
          matching: key('live-thread-share-reply'),
        ),
        findsOneWidget,
      );
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'After withdrawing a suggestion, only watching can keep the update in activity',
    (t) async {
      final api = await _openRecipientActivity(t);
      api.entries.removeWhere((row) => row['id'] == 'advice');
      await _press(t, 'live-refresh');
      expect(key('live-event-notice'), findsNothing);
      expect(find.textContaining(_update), findsNothing);
      api.watched.add('idea');
      await _press(t, 'live-refresh');
      expect(key('live-event-notice'), findsOneWidget);
      expect(find.textContaining('رجع يحكي اللي حصل'), findsOneWidget);
      expect(find.textContaining('ربط تحديثه بردّك'), findsNothing);
      expect(find.textContaining(_suggestion), findsNothing);
      api.entries.removeWhere((row) => row['id'] == 'result');
      await _press(t, 'live-refresh');
      expect(key('live-event-notice'), findsNothing);
      expect(find.textContaining(_update), findsNothing);
      expect(key('live-event-ordinary'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'The feed menu opens an update composer for the chosen personal post only',
    (t) async {
      const mine = 'قاطعت صاحبي وهو بيحكيلي عن يومه.';
      const recent = 'اتأخرت على اجتماع الفريق.';
      final api = await _open(t, const Size(390, 844), outcomes: false);
      api.entries.addAll([
        _entry('mine', 'me', 7, mine, topic: 'relations'),
        _entry('recent', 'me', 8, recent),
        _entry('my-reply', 'me', 9, 'هسأله الأول.', root: 'idea'),
      ]);
      await _press(t, 'live-refresh');
      await _press(t, 'live-feed-options');
      await _press(t, 'live-select-outcomes');
      expect(_card('result'), findsOneWidget);
      await _press(t, 'live-outcome-pick');
      expect(key('live-pick-recent'), findsOneWidget);
      expect(key('live-pick-idea'), findsNothing);
      expect(key('live-pick-my-reply'), findsNothing);
      await _press(t, 'live-pick-mine');
      final composer = key('live-composer');
      expect(
        find.descendant(of: composer, matching: find.textContaining(mine)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: composer, matching: find.textContaining(recent)),
        findsNothing,
      );
      expect(key('live-outcome-tried'), findsOneWidget);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Only the latest owner update per root survives, across topics', (
    t,
  ) async {
    final api = await _open(t, const Size(1080, 2200));
    api.entries.addAll([
      _entry('forged', 'peer', 7, _wrong, root: 'idea', intent: 'changed'),
      _entry(
        'comment',
        'owner',
        8,
        'تعليق من غير تحديث.',
        root: 'idea',
        intent: 'rethink',
      ),
    ]);
    await _press(t, 'live-refresh');
    expect(_card('result'), findsOneWidget);
    expect(_line('other', _other), findsOneWidget);
    expect(
      t.getTopLeft(_card('result')).dy,
      lessThan(t.getTopLeft(_card('other')).dy),
    );
    expect(_card('forged'), findsNothing);
    expect(_card('comment'), findsNothing);
    expect(_card('earlier'), findsNothing);
    expect(find.textContaining(_wrong), findsNothing);
    api.entries.removeWhere((row) => row['id'] == 'result');
    await _press(t, 'live-refresh');
    expect(_card('result'), findsNothing);
    expect(_line('earlier', _earlier), findsOneWidget);
    expect(
      t.getTopLeft(_card('other')).dy,
      lessThan(t.getTopLeft(_card('earlier')).dy),
    );
    api.entries.removeWhere((row) => row['id'] == 'idea');
    await _press(t, 'live-refresh');
    expect(_card('earlier'), findsNothing);
    expect(_card('other'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final reason in ['blocked', 'withdrawn', 'redacted']) {
    testWidgets(
      'A $reason suggestion cannot be replayed or replaced by another reply',
      (t) async {
        final api = await _open(t, const Size(390, 844));
        expect(_line('result', _suggestion), findsOneWidget);
        const alternate = 'نصيحة من شخص تاني.';
        api.entries.add(
          _entry('separate', 'another', 5, alternate, root: 'idea'),
        );
        if (reason == 'blocked') {
          api.blocked.add('peer');
        } else {
          api.entries.removeWhere((row) => row['id'] == 'advice');
          if (reason == 'redacted') {
            api.entries.singleWhere((row) => row['id'] == 'result')
              ..remove('reply_to')
              ..['reply_target_unavailable'] = true;
          }
        }
        await _press(t, 'live-refresh');
        expect(_line('result', _update), findsOneWidget);
        expect(find.textContaining(_suggestion), findsNothing);
        expect(find.textContaining(alternate), findsNothing);
        expect(find.textContaining(_peer), findsNothing);
        api.blocked.add('owner');
        await _press(t, 'live-refresh');
        expect(_card('result'), findsNothing);
        expect(find.textContaining(_root), findsNothing);
        expect(find.textContaining(_update), findsNothing);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Reply and react target the update, while watching targets the original post',
    (t) async {
      final api = await _open(t, const Size(1080, 1400));
      for (final action in ['reply', 'impact']) {
        expect(
          find.descendant(
            of: _card('result'),
            matching: key('live-$action-result'),
          ),
          findsOneWidget,
        );
      }
      await _press(t, 'live-outcome-watch-idea');
      await _press(t, 'live-outcome-watch-idea');
      expect(api.writes.map((w) => [w['op'], w['post'], w['enabled']]), [
        ['watch', 'idea', true],
        ['watch', 'idea', false],
      ]);
      await _press(t, 'live-reply-result');
      expect(
        find.descendant(
          of: key('live-composer'),
          matching: find.textContaining(_update),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: key('live-composer'),
          matching: find.textContaining(_suggestion),
        ),
        findsNothing,
      );
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
