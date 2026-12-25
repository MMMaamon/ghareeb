import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/models.dart' show Entry;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

const _writer = 'ورق 947826';
const _sourceWriter = 'موج 781245';
const _otherWriter = 'وتر 423561';

const _guest = 'نهر 106045';
const _post = 'صاحبي متضايق من شغله. أقول له رأيي ولا أسيبه يحكي؟';
const _suggestion = 'هسأله الأول، تحب أسمعك ولا نفكّر في حل سوا؟';
const _other = 'هعرض عليه نتمشّى سوا لو حابب يغيّر جو.';
const _later = 'هسيبه يحكي للآخر وبعدها أشوف لو محتاج رأيي.';
const _aside = 'هو عنده شغل كتير الأسبوع ده.';
const _action = 'سألت زميلي لو محتاج رأيي. قال لي أسمعه بس، فسيبته يكمّل.';
const _result = 'تاني يوم رجع لي من نفسه وقال لي إنه جاهز نفكّر سوا.';
const _body = '$_action\n\n$_result';
const _tried =
    'عرضت على أخويا نتمشّى بعد العشا.\n\nوإحنا ماشيين حكى لي اللي مضايقه.';
const _revised =
    'بدأت أحكيله عن تجربة شبهها.\n\nقاطعني وقال لي إنه لسه ما خلّصش، فاعتذرت له وسكتّ.';
const _ordinary = 'مرة صاحبي عاتبني عشان استعجلت في الحكم عليه.';
const _wide = Size(1080, 2200);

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
  String? intent,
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
  if (intent != null) 'intent': intent,
};

class _Board {
  // The storyteller links the first choice, even though its writer has since
  // proposed a different action on the same post.
  final rows = [
    _row('p', 'host', 1, _post, intent: 'invite'),
    _row('first', 'peer', 2, _suggestion, parent: 'p', intent: 'moveHear'),
    _row('aside', 'host', 3, _aside, parent: 'p'),
    _row('walk', 'guest', 4, _other, parent: 'p', intent: 'moveHelp'),
    _row('next', 'peer', 5, _later, parent: 'p', intent: 'moveWait'),
    _row(
      'office',
      'author',
      6,
      _body,
      quote: 'first',
      intent: 'didAdjust',
      topic: 'work',
    ),
  ];

  void detach(String story) {
    row(story)
      ..remove('quote_id')
      ..['quote_unavailable'] = true;
  }

  void notify(String id, String story, String actor) {
    events.add({
      'id': id,
      'kind': 'quote',
      'actor': actor,
      'post': story,
      'created_at': row(story)['created_at'],
    });
  }

  final blocked = <String>{};
  final writes = <Json>[];
  final events = <Json>[];
  final impacts = <String, String>{};
  final saved = <String>{};
  Json row(String id) => rows.singleWhere((item) => item['id'] == id);
  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final body = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      writes.add(body);
      if (body['op'] == 'impact') {
        impacts['post:${body['post']}'] = body['kind'] as String;
      }
      if (body['op'] == 'unlink') detach(body['post'] as String);
      if (body['op'] == 'save' && body['enabled'] == true) {
        saved.add(body['post'] as String);
      }

      return http.Response('{"ok":true}', 200);
    }
    final members = [
      _person('host', _otherWriter, 4),
      _person('peer', _sourceWriter, 3),
      _person('author', _writer, 1),
      _person('guest', _guest, 5),
    ];
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'signedIn': true,
          'me': _person('me', 'سحاب 672854', 7),
          'members': members,
          'blocked': members.where((m) => blocked.contains(m['id'])).toList(),
          'post_intents': true,
          'my_impacts': impacts,
          'activity': events,
          'saved': saved.toList(),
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
  bool viaMenu = false,
  _Board? scenario,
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
  final api = scenario ?? _Board();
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
  if (viaMenu) {
    await _press(t, 'live-feed-options');
    await _press(t, 'live-select-practice');
  } else {
    await _press(t, 'live-feed-practice');
  }
  return api;
}

Finder _card(String id) => key('live-practice-card-$id');
Finder _choice(String id) => key('live-practice-choose-$id');
Finder _inside(Finder parent, String text) =>
    find.descendant(of: parent, matching: find.textContaining(text));

void _masked() {
  for (final alias in [_writer, _sourceWriter, _otherWriter, _guest]) {
    expect(find.textContaining(alias), findsNothing);
  }
}

void _expectDetached() {
  expect(_inside(_card('office'), _action), findsOneWidget);
  expect(_inside(_card('office'), _result), findsOneWidget);
  expect(key('live-bridge-source-office'), findsNothing);
  expect(key('live-unlink-office'), findsNothing);
  for (final words in [_suggestion, _later, _post, _aside, _other]) {
    expect(_inside(_card('office'), words), findsNothing);
  }
}

Future<void> _poll(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 13));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  test(
    'Only two distinct paragraphs on a practice story can become a card',
    () {
      final board = _Board();
      final source = board.row('office');
      // Count Unicode scalars rather than UTF-16 code units on both sides.
      final longest = 'قال لي${'🌱' * 593}';
      final valid = Entry.fromJson({...source, 'body': '$longest\n\n$_result'});
      expect(valid.practice?.action, longest);
      expect(valid.practice?.result, _result);
      for (final correction in <Json>[
        {'body': 'قصير\n\n$_result'},
        {'body': '$longest!\n\n$_result'},
        {'body': '$_action\n$_result'},
        {'body': '$_action\n\n$_action'},
        {'body': '$_action\n\n$_result\n\n$_aside'},
        {'body': '$_action\n\n$_result\n$_aside'},
        {'kind': 'reply', 'parent_id': 'p'},
        {'kind': 'ask'},
        {'intent': 'tried'},
        {'intent': 'invite'},
      ]) {
        expect(Entry.fromJson({...source, ...correction}).practice, isNull);
      }
    },
  );

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';

    testWidgets(
      'Distinguish the suggestion, actual action and outcome at $variant',
      (t) async {
        final api = await _open(t, size, scale: scale, dark: dark);
        expect(_card('office'), findsOneWidget);
        final proposal = _inside(_card('office'), _suggestion);
        final action = _inside(_card('office'), _action);
        final result = _inside(_card('office'), _result);
        for (final part in [proposal, action, result]) {
          expect(part, findsOneWidget);
        }
        expect(t.getTopLeft(proposal).dy, lessThan(t.getTopLeft(action).dy));
        expect(t.getTopLeft(action).dy, lessThan(t.getTopLeft(result).dy));
        expect(find.textContaining(_later), findsNothing);
        expect(find.textContaining(_aside), findsNothing);
        expect(key('live-unlink-office'), findsNothing);
        _masked();
        if (size.width == 320 && captureReview) {
          await Scrollable.ensureVisible(t.element(proposal), alignment: .13);
          await t.pumpAndSettle();
        }
        await saveReview(t, 'live-practice-$variant');
        if (size.width == 320 && captureReview) {
          Scrollable.of(
            t.element(proposal),
            axis: Axis.vertical,
          ).position.jumpTo(0);
          await t.pumpAndSettle();
        }
        await _press(t, 'live-practice-pick');
        expect(key('live-practice-search'), findsOneWidget);
        expect(_choice('aside'), findsNothing);
        expect(_choice('p'), findsNothing);
        expect(_choice('office'), findsNothing);
        _masked();
        await saveReview(t, 'live-practice-pick-$variant');
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Source and story keep separate writers, permissions and destinations',
    (t) async {
      final api = await _open(t, _wide, viaMenu: true);
      await _press(t, 'live-mask');
      expect(_inside(_card('office'), _writer), findsOneWidget);
      expect(_inside(_card('office'), _sourceWriter), findsOneWidget);
      expect(find.textContaining(_otherWriter), findsNothing);
      await _press(t, 'live-mask');
      _masked();
      // Another suggestion uses the same words. A jump still targets the
      // original ID rather than the newest reply or the newest matching text.
      api.row('walk')['body'] = _suggestion;
      await _poll(t);
      await _press(t, 'live-bridge-source-office');
      expect(
        find.descendant(
          of: key('live-thread-entry-first'),
          matching: key('live-thread-share-reply'),
        ),
        findsOneWidget,
      );
      _masked();
      await _press(t, 'live-thread-back');
      expect(_card('office'), findsOneWidget);
      await _press(t, 'live-practice-read-office');
      expect(key('live-thread-entry-office'), findsOneWidget);
      expect(key('live-thread-share-reply'), findsNothing);
      _masked();
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'The picker finds an older suggestion, excludes vanished sources and opens the exact composer',
    (t) async {
      final api = await _open(t, _wide);
      await _press(t, 'live-practice-pick');
      expect(_choice('first'), findsOneWidget);
      expect(_choice('next'), findsOneWidget);
      expect(_choice('walk'), findsOneWidget);
      api.blocked.add('guest');
      await _poll(t);
      expect(_choice('walk'), findsNothing);
      expect(find.textContaining(_other), findsNothing);
      await t.enterText(key('live-practice-search'), 'نفكّر في حل');
      await t.pumpAndSettle();
      expect(_choice('first'), findsOneWidget);
      expect(_choice('next'), findsNothing);
      await _press(t, 'live-practice-choose-first');
      expect(key('live-practice-editor'), findsOneWidget);
      expect(t.widget<Text>(key('live-practice-origin')).data, _suggestion);
      expect(key('live-practice-search'), findsNothing);
      _masked();
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'The picker keeps the query when scrolling beyond the search header and back',
    (t) async {
      final api = _Board();
      for (var i = 0; i < 14; i++) {
        api.rows.add(
          _row(
            'topic$i',
            'host',
            20 + i * 2,
            'موقف طويل في المكتبة',
            intent: 'invite',
          ),
        );
        api.rows.add(
          _row(
            'step$i',
            'peer',
            21 + i * 2,
            'هسأل لو محتاج مساعدة وأسمع منه الأول.',
            parent: 'topic$i',
            intent: 'moveHear',
          ),
        );
      }
      await _open(t, const Size(390, 844), scenario: api);
      await _press(t, 'live-practice-pick');
      final field = key('live-practice-search');
      await t.enterText(field, 'المكتبة');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      expect(_choice('step13'), findsOneWidget);
      final scroll = Scrollable.of(
        t.element(field),
        axis: Axis.vertical,
      ).position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await t.pumpAndSettle();
      expect(field, findsNothing);
      expect(_choice('step0'), findsOneWidget);
      expect(_choice('first'), findsNothing);
      scroll.jumpTo(0);
      await t.pumpAndSettle();
      expect(t.widget<TextField>(field).controller?.text, 'المكتبة');
      await t.enterText(field, '');
      await _press(t, 'live-practice-pick-all');
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'My suggestions and saved suggestions remain separate in the picker',
    (t) async {
      final api = _Board();
      api.row('next')['author_id'] = 'me';
      // Saving a discussion or someone else's story does not save its suggestion.
      api.saved.addAll(['walk', 'p', 'office']);
      await _open(t, _wide, scenario: api);
      await _press(t, 'live-practice-pick');
      await _press(t, 'live-practice-pick-own');
      expect(_choice('next'), findsOneWidget);
      expect(_choice('walk'), findsNothing);
      expect(_choice('first'), findsNothing);
      await _press(t, 'live-practice-pick-saved');
      expect(_choice('walk'), findsOneWidget);
      expect(_choice('next'), findsNothing);
      expect(_choice('first'), findsNothing);
      api.saved.remove('walk');
      await _poll(t);
      expect(_choice('walk'), findsNothing);
      await _press(t, 'live-practice-pick-all');
      expect(_choice('first'), findsOneWidget);
      expect(_choice('next'), findsOneWidget);
      expect(_choice('walk'), findsOneWidget);
      _masked();
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'An empty picker takes a new reader back to an unanswered invitation',
    (t) async {
      final api = _Board();
      api.rows.removeWhere((row) => row['id'] != 'p');
      await _open(t, const Size(390, 844), scenario: api);
      await _press(t, 'live-practice-pick');
      expect(key('live-practice-search'), findsNothing);
      await _press(t, 'live-practice-to-moves');
      expect(key('live-move-card-p'), findsOneWidget);
      expect(key('live-move-write-p'), findsOneWidget);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Search covers the linked idea, what was done and the result without borrowing nearby words',
    (t) async {
      final api = await _open(t, _wide);
      await _press(t, 'live-search-button');
      for (final (phrase, found) in [
        ('سألت زميلي', true),
        ('تاني يوم', true),
        ('بعدها أشوف', false),
        ('الأسبوع ده', false),
        ('نتمشّى', false),
        ('نفكّر في حل', true),
      ]) {
        await t.enterText(key('live-search'), phrase);
        await t.pumpAndSettle();
        expect(
          _card('office'),
          found ? findsOneWidget : findsNothing,
          reason: phrase,
        );
      }
      api.detach('office');
      await _poll(t);
      expect(_card('office'), findsNothing);
      await t.enterText(key('live-search'), 'تاني يوم');
      await t.pumpAndSettle();
      _expectDetached();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Filters separate acting on my own idea from trying a suggestion, and identify both sides of my contribution',
    (t) async {
      final api = _Board();
      api.row('next')['author_id'] = 'me';
      api.rows.addAll([
        _row('outdoor', 'guest', 7, _tried, quote: 'walk', intent: 'didTry'),
        _row(
          'advice',
          'peer',
          8,
          _revised,
          quote: 'next',
          intent: 'didRethink',
        ),
        _row(
          'my-story',
          'me',
          9,
          'عرضت نتمشّى سوا بعد الشغل.\n\nطلب مني نتكلم في وقت تاني فاحترمت رغبته.',
          quote: 'walk',
          intent: 'didAdjust',
        ),
      ]);
      await _open(t, const Size(1080, 3000), scenario: api);
      void only(Set<String> ids) {
        for (final id in ['office', 'outdoor', 'advice', 'my-story']) {
          expect(
            _card(id),
            ids.contains(id) ? findsOneWidget : findsNothing,
            reason: id,
          );
        }
      }

      only({'my-story', 'advice', 'outdoor', 'office'});
      expect(
        t.getTopLeft(_card('my-story')).dy,
        lessThan(t.getTopLeft(_card('advice')).dy),
      );
      await _press(t, 'live-practice-own');
      only({'outdoor'});
      expect(_inside(_card('outdoor'), _other), findsOneWidget);
      await _press(t, 'live-practice-other');
      only({'my-story', 'advice', 'office'});
      await _press(t, 'live-practice-mine');
      only({'advice', 'my-story'});
      api.detach('advice');
      await _poll(t);
      only({'my-story'});
      await _press(t, 'live-practice-all');
      only({'my-story', 'advice', 'outdoor', 'office'});
      expect(_inside(_card('advice'), _later), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'The same story never appears twice as a practice and a generic link, but remains in the normal timeline',
    (t) async {
      final api = _Board();
      api.rows.add(_row('bridge', 'host', 7, _ordinary, quote: 'first'));
      await _open(t, _wide, scenario: api);
      expect(_card('office'), findsOneWidget);
      expect(_card('bridge'), findsNothing);
      await _press(t, 'live-feed-bridges');
      expect(key('live-bridge-card-bridge'), findsOneWidget);
      expect(key('live-bridge-card-office'), findsNothing);
      await _press(t, 'live-all');
      final item = key('live-card-office');
      for (final words in [_action, _result, _suggestion]) {
        expect(_inside(item, words), findsOneWidget);
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Reacting and saving refer to the experience, never to the earlier suggestion',
    (t) async {
      final api = await _open(t, _wide);
      expect(key('live-impact-first'), findsNothing);
      expect(key('live-reply-office'), findsOneWidget);
      await _press(t, 'live-impact-office');
      await _press(t, 'live-effect-perspective');
      expect(api.writes.single, {
        'op': 'impact',
        'post': 'office',
        'kind': 'perspective',
        'viewer': 'me',
      });
      await _press(t, 'live-save-office');
      expect(api.saved, {'office'});
      await _poll(t);
      expect(
        _inside(key('live-impact-office'), ImpactKind.perspective.label),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: key('live-save-office'),
          matching: find.byIcon(Icons.bookmark_rounded),
        ),
        findsOneWidget,
      );
      await _press(t, 'live-tab-1');
      expect(key('live-card-office'), findsOneWidget);
      expect(key('live-card-first'), findsNothing);
      expect(api.writes, hasLength(2));
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final cause in [
    'blocked',
    'withdrawn',
    'unlinked',
    'missing root',
    'hidden target',
  ]) {
    testWidgets(
      'A $cause suggestion leaves only the independent story after refresh',
      (t) async {
        final api = await _open(t, const Size(390, 844));
        expect(_inside(_card('office'), _suggestion), findsOneWidget);
        switch (cause) {
          case 'blocked':
            api.blocked.add('peer');
          case 'withdrawn':
            api.rows.removeWhere((row) => row['id'] == 'first');
          case 'unlinked':
            api.detach('office');
          case 'missing root':
            api.rows.removeWhere((row) => row['id'] == 'p');
          case 'hidden target':
            api.row('first')['reply_target_unavailable'] = true;
        }
        await _poll(t);
        _expectDetached();
        _masked();
        api.blocked.add('author');
        await _poll(t);
        expect(_card('office'), findsNothing);
        expect(find.textContaining(_action), findsNothing);
        expect(find.textContaining(_result), findsNothing);
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'An author may detach a suggestion without deleting the other person’s story',
    (t) async {
      final api = _Board();
      api.row('first')['author_id'] = 'me';
      await _open(t, _wide, scenario: api);
      await _press(t, 'live-unlink-office');
      await _press(t, 'live-confirm');
      expect(api.writes.single, {
        'op': 'unlink',
        'post': 'office',
        'viewer': 'me',
      });
      _expectDetached();
      expect(api.row('office')['body'], _body);
      expect(api.row('first')['body'], _suggestion);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Only someone else using my live suggestion generates a practice notification',
    (t) async {
      final api = _Board();
      api.row('first')['author_id'] = 'me';
      api.rows.addAll([
        _row('mine', 'me', 7, _tried, quote: 'first', intent: 'didTry'),
        _row(
          'others',
          'guest',
          8,
          _revised,
          quote: 'next',
          intent: 'didRethink',
        ),
        _row('generic', 'host', 9, _ordinary, quote: 'first'),
      ]);
      api
        ..notify('yes', 'office', 'author')
        ..notify('self', 'mine', 'me')
        ..notify('unrelated', 'others', 'guest')
        ..notify('generic', 'generic', 'host')
        ..notify('wrong-person', 'office', 'guest');
      await _open(t, _wide, scenario: api);
      await _press(t, 'live-tab-2');
      expect(key('live-event-generic'), findsOneWidget);
      await _press(t, 'live-activity-practice');
      for (final id in ['self', 'unrelated', 'generic', 'wrong-person']) {
        expect(key('live-event-$id'), findsNothing);
      }
      expect(key('live-event-yes'), findsOneWidget);
      await _press(t, 'live-event-yes');
      expect(key('live-thread-entry-office'), findsOneWidget);
      await _press(t, 'live-thread-back');
      api.detach('office');
      await _poll(t);
      expect(key('live-event-yes'), findsNothing);
      expect(find.textContaining(_suggestion), findsNothing);
      expect(find.textContaining(_action), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
