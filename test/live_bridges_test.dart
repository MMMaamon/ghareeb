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

const _writer = 'ورق 947826';
const _sourceWriter = 'موج 781245';
const _otherWriter = 'وتر 423561';
const _question = 'صاحبي حكى لي عن يوم صعب. أسمعه بس ولا أقول له يعمل إيه؟';
const _reply = 'بسأله الأول، تحب أسمعك ولا نفكّر في حل سوا؟';
const _nearby = 'أنا بفضّل أسيبه يرتاح شوية.';
const _story =
    'زميلي كان متضايق من الشغل. سألته لو محتاج رأيي، قال لي أسمعه بس. قعدت معاه لحد ما خلّص كلامه.';
const _other =
    'لما أخويا حكى لي عن مشكلة، بدأت أقترح حلول. وقفت واعتذرت له، وسيبته يحكي براحته.';

String _at(int minute) =>
    DateTime.utc(2026, 12, 18, 10, minute).toIso8601String();

Json _person(String id, String name, int avatar) => {
  'id': id,
  'name': name,
  'avatar': avatar,
  'created_at': _at(0),
  'points': 0,
};

Json _row(
  String id,
  String author,
  int minute,
  String text, {
  String? parent,
  String? quote,
  String topic = 'relations',
}) => {
  'id': id,
  'author_id': author,
  'body': text,
  'topic': topic,
  'kind': parent == null ? 'story' : 'reply',
  'created_at': _at(minute),
  'voted': false,
  'helpful': 0,
  if (parent != null) 'parent_id': parent,
  if (quote != null) 'quote_id': quote,
};

class _Board {
  final rows = [
    _row('topic', 'host', 1, _question),
    _row('suggestion', 'peer', 2, _reply, parent: 'topic'),
    _row('nearby', 'host', 3, _nearby, parent: 'topic'),
    _row('family', 'peer', 4, _other, quote: 'topic'),
    _row('office', 'author', 5, _story, quote: 'suggestion', topic: 'work'),
  ];
  final blocked = <String>{};
  final activity = <Json>[];
  final writes = <Json>[];

  Json row(String id) => rows.singleWhere((item) => item['id'] == id);
  void redact(String id) {
    row(id)
      ..remove('quote_id')
      ..['quote_unavailable'] = true;
  }

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final body = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      writes.add(body);
      if (body['op'] == 'unlink') redact(body['post'] as String);
      return http.Response('{"ok":true}', 200);
    }
    final members = [
      _person('host', _otherWriter, 4),
      _person('peer', _sourceWriter, 3),
      _person('author', _writer, 1),
    ];
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'signedIn': true,
          'me': _person('me', 'سحاب 672854', 7),
          'members': members,
          'blocked': members.where((m) => blocked.contains(m['id'])).toList(),
          'post_intents': true,
          'activity': activity,
          // A reference normally arrives before the earlier entry it points to.
          'posts': rows.reversed.toList(),
        }),
      ),
      200,
    );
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

Future<_Board> _open(
  WidgetTester t,
  Size size, {
  double scale = 1,
  bool dark = false,
  bool bridges = true,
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
  final api = _Board();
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
  if (bridges) await _press(t, 'live-feed-bridges');
  return api;
}

Finder _card(String id) => key('live-bridge-card-$id');
Finder _inside(String id, String words) =>
    find.descendant(of: _card(id), matching: find.textContaining(words));

void _expectAnonymous() {
  for (final alias in [_writer, _sourceWriter, _otherWriter]) {
    expect(find.textContaining(alias), findsNothing);
  }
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
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets(
      'A linked personal story opens in a masked discussion at $variant',
      (t) async {
        final api = await _open(t, size, scale: scale, dark: dark);
        expect(_card('office'), findsOneWidget);
        expect(_inside('office', _story), findsOneWidget);
        expect(_inside('office', _reply), findsOneWidget);
        expect(_inside('office', _nearby), findsNothing);
        expect(key('live-unlink-office'), findsNothing);
        _expectAnonymous();
        await saveReview(t, 'live-bridges-$variant');
        await _press(t, 'live-bridge-open-office');
        expect(key('live-thread-body-office'), findsOneWidget);
        _expectAnonymous();
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Open the exact cross-topic reply and the original post independently',
    (t) async {
      final api = await _open(t, const Size(1080, 1800), bridges: false);
      await _press(t, 'live-feed-options');
      await _press(t, 'live-select-bridges');
      expect(_inside('family', _question), findsOneWidget);
      expect(_inside('family', _other), findsOneWidget);
      expect(_inside('family', _reply), findsNothing);
      expect(
        t.getTopLeft(_card('office')).dy,
        lessThan(t.getTopLeft(_card('family')).dy),
      );
      await _press(t, 'live-bridge-source-office');
      expect(
        find.descendant(
          of: key('live-thread-entry-suggestion'),
          matching: key('live-thread-share-reply'),
        ),
        findsOneWidget,
      );
      _expectAnonymous();
      await _press(t, 'live-thread-back');
      await _press(t, 'live-bridge-source-family');
      expect(key('live-thread-body-topic'), findsOneWidget);
      expect(key('live-thread-share-reply'), findsNothing);
      _expectAnonymous();
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Search matches the original words and the new story but never a nearby reply',
    (t) async {
      await _open(t, const Size(1080, 1800));
      await _press(t, 'live-search-button');
      for (final (query, id) in [
        ('نفكّر في حل', 'office'),
        ('واعتذرت', 'family'),
        ('يرتاح شوية', ''),
      ]) {
        await t.enterText(key('live-search'), query);
        await t.pumpAndSettle();
        for (final story in ['office', 'family']) {
          expect(
            _card(story),
            story == id ? findsOneWidget : findsNothing,
            reason: query,
          );
        }
      }
      await _press(t, 'live-search-button');
      expect(_card('office'), findsOneWidget);
      expect(_card('family'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Self-quotes and direct chains do not create people or stories in the list',
    (t) async {
      final api = await _open(t, const Size(1080, 1800));
      api.rows.addAll([
        _row('self', 'peer', 6, 'كلامي من نفس النقاش.', quote: 'suggestion'),
        _row(
          'chain',
          'host',
          7,
          'حكاية مربوطة بحكاية مرتبطة أصلًا.',
          quote: 'office',
        ),
      ]);
      await _press(t, 'live-refresh');
      expect(_card('office'), findsOneWidget);
      expect(_card('family'), findsOneWidget);
      expect(_card('self'), findsNothing);
      expect(_card('chain'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final cause in ['blocked', 'withdrawn', 'unlinked', 'missing root']) {
    testWidgets(
      'A $cause source disappears without a fallback or stale preview',
      (t) async {
        final api = await _open(t, const Size(390, 844));
        expect(_inside('office', _reply), findsOneWidget);
        switch (cause) {
          case 'blocked':
            api.blocked.add('peer');
          case 'withdrawn':
            api.rows.removeWhere((e) => e['id'] == 'suggestion');
          case 'unlinked':
            api.redact('office');
          case 'missing root':
            api.rows.removeWhere((e) => e['id'] == 'topic');
        }
        await _press(t, 'live-refresh');
        expect(_card('office'), findsNothing);
        expect(key('live-bridge-source-office'), findsNothing);
        expect(find.textContaining(_reply), findsNothing);
        expect(find.textContaining(_story), findsNothing);
        expect(find.textContaining(_nearby), findsNothing);
        _expectAnonymous();
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'The source author can cancel or detach only the association without erasing either entry',
    (t) async {
      final api = await _open(t, const Size(390, 844));
      api.row('suggestion')['author_id'] = 'me';
      await _press(t, 'live-refresh');
      expect(key('live-unlink-family'), findsNothing);
      await _press(t, 'live-unlink-office');
      final cancel = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('إلغاء'),
      );
      expect(cancel, findsOneWidget);
      await t.tap(cancel);
      await t.pumpAndSettle();
      expect(api.writes, isEmpty);
      expect(_card('office'), findsOneWidget);
      await _press(t, 'live-unlink-office');
      expect(
        find.descendant(
          of: key('live-confirm'),
          matching: find.text('فكّ الربط'),
        ),
        findsOneWidget,
      );
      await _press(t, 'live-confirm');
      expect(api.writes.single, {
        'op': 'unlink',
        'post': 'office',
        'viewer': 'me',
      });
      expect(_card('office'), findsNothing);
      expect(_card('family'), findsOneWidget);
      expect(api.row('office')['body'], _story);
      expect(api.row('suggestion')['body'], _reply);
      await _press(t, 'live-all');
      expect(key('live-card-office'), findsOneWidget);
      expect(
        find.descendant(
          of: key('live-card-office'),
          matching: find.textContaining(_reply),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: key('live-card-office'),
          matching: find.textContaining(_story),
        ),
        findsOneWidget,
      );
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Only an active link to the viewer survives the quote activity filter',
    (t) async {
      final api = await _open(t, const Size(390, 844), bridges: false);
      api.row('suggestion')['author_id'] = 'me';
      api.activity.addAll([
        {
          'id': 'notice',
          'kind': 'quote',
          'actor': 'author',
          'post': 'office',
          'created_at': _at(5),
        },
        {
          'id': 'other',
          'kind': 'quote',
          'actor': 'peer',
          'post': 'family',
          'created_at': _at(4),
        },
        {
          'id': 'follow',
          'kind': 'follow',
          'actor': 'host',
          'created_at': _at(3),
        },
      ]);
      await _press(t, 'live-refresh');
      await _press(t, 'live-tab-2');
      expect(key('live-event-follow'), findsOneWidget);
      await _press(t, 'live-activity-quote');
      expect(key('live-event-follow'), findsNothing);
      expect(key('live-event-other'), findsNothing);
      expect(key('live-event-notice'), findsOneWidget);
      await _press(t, 'live-event-notice');
      expect(key('live-thread-body-office'), findsOneWidget);
      await _press(t, 'live-thread-back');
      api.redact('office');
      await _press(t, 'live-refresh');
      expect(key('live-event-notice'), findsNothing);
      expect(find.textContaining(_story), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
