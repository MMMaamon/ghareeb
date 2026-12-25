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

const _post = 'بعد خلاف في الشغل سيبت الاجتماع قبل ما نخلص.';
const _target = 'باخد وقتي قبل ما أردّ.';
const _sibling = 'بحب نتمشّى مع بعض بعد الشغل.';
const _question = 'تقصد إنك مستني زميلك يبدأ بالصلح؟';
const _clarification = 'أنا محتاج أهدى، وبعدها هبدأ أنا الكلام.';
const _offTopic = 'أيوه، الصلح حلو لو حد بدأ.';
const _unlabelled = 'أنا كنت بفكّر في الموضوع امبارح.';
const _extra = 'طب ينفع تكلمه في التليفون؟';
const _asked = 'تقصد إنك محتاج حد يسمعك للآخر؟';
const _myWords = 'لما اتقاطعت سكتّ، مع إن رأيي كان مهم.';
const _ownCheck = 'كنت مستني فرصة ترجع للاجتماع؟';
const _confirmed = 'بالضبط، وطلبت أكمل شرح الفكرة بعد الاستراحة.';
const _wide = Size(1080, 2600);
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
  String? reply,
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
  if (reply != null) 'reply_to': reply,
  if (intent != null) 'intent': intent,
};

class _Board {
  // A check on a reply belongs to that reply's writer. Several people may
  // answer in the thread without settling what the writer actually meant.
  final rows = [
    _row('p', 'host', 1, _post),
    _row('t', 'peer', 2, _target, parent: 'p'),
    _row('s', 'peer', 3, _sibling, parent: 'p'),
    _row(
      'q',
      'author',
      4,
      _question,
      parent: 'p',
      reply: 't',
      intent: 'echoCheck',
    ),
    _row(
      'x',
      'host',
      5,
      _offTopic,
      parent: 'p',
      reply: 'q',
      intent: 'echoConfirm',
    ),
    _row('y', 'peer', 6, _unlabelled, parent: 'p', reply: 'q'),
    _row(
      'r',
      'peer',
      7,
      _clarification,
      parent: 'p',
      reply: 'q',
      intent: 'echoClarify',
    ),
  ];

  void includeMine() {
    rows.addAll([
      _row('m', 'me', 8, _myWords, intent: 'listen'),
      _row('in', 'author', 9, _asked, parent: 'm', intent: 'echoCheck'),
      _row('mine', 'me', 10, _ownCheck, parent: 'p', intent: 'echoCheck'),
      _row(
        'yes',
        'host',
        11,
        _confirmed,
        parent: 'p',
        reply: 'mine',
        intent: 'echoConfirm',
      ),
      _row('unrelated', 'host', 12, _extra, parent: 'm', intent: 'ask'),
    ]);
  }

  final watched = <String>{};
  void notify(String id, String post, {String kind = 'reply'}) {
    activity.add({
      'id': id,
      'post': post,
      'actor': row(post)['author_id'],
      'created_at': row(post)['created_at'],
      'kind': kind,
    });
  }

  final blocked = <String>{};
  final activity = <Json>[];
  final writes = <Json>[];
  Json row(String id) => rows.singleWhere((item) => item['id'] == id);
  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    if (request.method == 'POST') {
      final body = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      writes.add(body);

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
          'watched': watched.toList(),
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
  _Board? scenario,
  bool startOnFeed = false,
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
  if (!startOnFeed) {
    await _press(t, 'live-feed-dialogues');
    await _press(t, 'live-dialogues-understanding');
  }
  return api;
}

Finder _card(String id) => key('live-understanding-card-$id');
Finder _inside(String id, String words) =>
    find.descendant(of: _card(id), matching: find.textContaining(words));

Future<void> _poll(WidgetTester t) async {
  await t.pump(const Duration(seconds: 13));
  await t.pumpAndSettle();
}

void _expectAnonymous() {
  for (final alias in [_writer, _sourceWriter, _otherWriter]) {
    expect(find.textContaining(alias), findsNothing);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  testWidgets(
    'Return to the original dialogue view after filtering questions',
    (t) async {
      await _open(t, const Size(390, 844));
      await _press(t, 'live-understanding-inbox');
      expect(key('live-dialogues-understanding'), findsNothing);
      await _press(t, 'live-understanding-back');
      expect(key('live-dialogues-understanding'), findsOneWidget);
      expect(key('live-understanding-inbox'), findsNothing);
      await _press(t, 'live-dialogues-understanding');
      expect(_card('q'), findsOneWidget);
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

    testWidgets(
      'Only the person asked can explain the exact words at $variant',
      (t) async {
        final api = await _open(t, size, scale: scale, dark: dark);
        expect(_card('q'), findsOneWidget);
        final target = _inside('q', _target);
        final question = _inside('q', _question);
        final answer = _inside('q', _clarification);
        for (final part in [target, question, answer]) {
          expect(part, findsOneWidget);
        }
        expect(t.getTopLeft(target).dy, lessThan(t.getTopLeft(question).dy));
        expect(t.getTopLeft(question).dy, lessThan(t.getTopLeft(answer).dy));
        for (final unrelated in [_sibling, _offTopic, _unlabelled]) {
          expect(_inside('q', unrelated), findsNothing);
        }
        expect(key('live-understanding-confirm-q'), findsNothing);
        expect(key('live-understanding-clarify-q'), findsNothing);
        _expectAnonymous();
        if (captureReview && size.width == 320) {
          await Scrollable.ensureVisible(t.element(target), alignment: .15);
          await t.pumpAndSettle();
        }
        await saveReview(t, 'live-understanding-$variant');
        expect(t.takeException(), isNull);
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Open each linked entry, preserve anonymity and return to the selected conversation',
    (t) async {
      final api = await _open(t, const Size(390, 844));
      for (final (turn, id) in [
        ('target', 't'),
        ('check', 'q'),
        ('answer', 'r'),
      ]) {
        await _press(t, 'live-understanding-$turn-q');
        expect(key('live-thread-entry-$id'), findsOneWidget);
        _expectAnonymous();
        await _press(t, 'live-thread-back');
        expect(_card('q'), findsOneWidget);
      }
      _expectAnonymous();
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Inbox separates incoming pending checks from my checks and all answered ones',
    (t) async {
      final api = _Board()..includeMine();
      await _open(t, _wide, scenario: api);

      void shown(Set<String> ids) {
        for (final id in ['q', 'in', 'mine']) {
          expect(
            _card(id),
            ids.contains(id) ? findsOneWidget : findsNothing,
            reason: id,
          );
        }
      }

      shown({'q', 'in', 'mine'});
      expect(_inside('mine', _confirmed), findsOneWidget);
      expect(_inside('in', _myWords), findsOneWidget);
      expect(_inside('in', _asked), findsOneWidget);
      expect(_inside('in', _extra), findsNothing);
      await _press(t, 'live-understanding-mine');
      shown({'mine'});
      await _press(t, 'live-understanding-answered');
      shown({'q', 'mine'});
      await _press(t, 'live-understanding-inbox');
      shown({'in'});
      for (final action in ['confirm', 'clarify']) {
        expect(key('live-understanding-$action-in'), findsOneWidget);
      }
      api.rows.add(
        _row(
          'said',
          'me',
          13,
          'أيوه، عايز بس أكمّل كلامي من غير مقاطعة.',
          parent: 'm',
          reply: 'in',
          intent: 'echoConfirm',
        ),
      );
      await _poll(t);
      shown({});
      await _press(t, 'live-understanding-all');
      shown({'q', 'in', 'mine'});
      expect(key('live-understanding-answer-in'), findsOneWidget);
      for (final action in ['confirm', 'clarify']) {
        expect(key('live-understanding-$action-in'), findsNothing);
      }
      api.rows.removeWhere((row) => row['id'] == 'said');
      await _poll(t);
      await _press(t, 'live-understanding-inbox');
      shown({'in'});
      expect(key('live-understanding-answer-in'), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final action in ['confirm', 'clarify']) {
    testWidgets('Only a check on my own exact reply offers $action', (t) async {
      final api = _Board();
      api.row('t')['author_id'] = 'me';
      api.rows.removeWhere((e) => e['id'] == 'r');
      await _open(t, _wide, scenario: api);
      expect(key('live-understanding-answer-q'), findsNothing);
      await _press(t, 'live-understanding-$action-q');
      expect(key('live-understanding-editor'), findsOneWidget);
      expect(find.textContaining(_question), findsWidgets);
      _expectAnonymous();
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'The root author cannot speak on behalf of another member in a nested exchange',
    (t) async {
      final api = _Board();
      api.row('p')['author_id'] = 'me';
      api.row('x')['author_id'] = 'me';
      api.rows.removeWhere((e) => e['id'] == 'r');
      await _open(t, _wide, scenario: api);
      expect(_card('q'), findsOneWidget);
      expect(key('live-understanding-answer-q'), findsNothing);
      expect(key('live-understanding-confirm-q'), findsNothing);
      expect(key('live-understanding-clarify-q'), findsNothing);
      await _press(t, 'live-understanding-inbox');
      expect(_card('q'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Search indexes the exact three visible texts, updates the matching set on withdrawal',
    (t) async {
      final api = await _open(t, _wide);
      await _press(t, 'live-search-button');
      for (final (phrase, match) in [
        ('باخد وقتي', true),
        ('زميلك يبدأ', true),
        ('نتمشّى', false),
        ('الصلح حلو', false),
        ('امبارح', false),
        ('محتاج أهدى', true),
      ]) {
        await t.enterText(key('live-search'), phrase);
        await t.pumpAndSettle();
        expect(
          _card('q'),
          match ? findsOneWidget : findsNothing,
          reason: phrase,
        );
      }
      api.rows.removeWhere((e) => e['id'] == 'r');
      await _poll(t);
      expect(_card('q'), findsNothing);
      await t.enterText(key('live-search'), 'زميلك يبدأ');
      await t.pumpAndSettle();
      expect(_card('q'), findsOneWidget);
      expect(key('live-understanding-answer-q'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Two checks on neighboring replies from one person keep separate answers',
    (t) async {
      final api = _Board();
      api.rows.addAll([
        _row(
          'another',
          'author',
          8,
          'تحب الكلام يبقى برّه المكتب؟',
          parent: 'p',
          reply: 's',
          intent: 'echoCheck',
        ),
        _row(
          'second',
          'peer',
          9,
          'أيوه، بنكون أهدى برّه.',
          parent: 'p',
          reply: 'another',
          intent: 'echoConfirm',
        ),
      ]);
      await _open(t, _wide, scenario: api);
      expect(_inside('q', _target), findsOneWidget);
      expect(_inside('q', _clarification), findsOneWidget);
      expect(_inside('another', _sibling), findsOneWidget);
      expect(_inside('another', _clarification), findsNothing);
      expect(_inside('another', 'بنكون أهدى'), findsOneWidget);
      expect(_inside('q', 'بنكون أهدى'), findsNothing);
      api.rows.removeWhere((row) => row['id'] == 't');
      await _poll(t);
      expect(_card('q'), findsNothing);
      expect(_inside('another', _sibling), findsOneWidget);
      expect(_inside('another', 'بنكون أهدى'), findsOneWidget);
      expect(find.textContaining(_clarification), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'No third-party assertion, free reply, redacted link or cross-topic answer resolves a check',
    (t) async {
      final api = await _open(t, _wide);
      final original = Json.of(api.row('r'));
      for (final (field, value) in <(String, Object)>[
        ('author_id', 'host'),
        ('reply_to', 's'),
        ('topic', 'money'),
        ('created_at', _at(4)),
        ('created_at', _at(3)),
        ('reply_target_unavailable', true),
        ('intent', 'support'),
      ]) {
        api.row('r')
          ..clear()
          ..addAll(original)
          ..[field] = value;
        await _poll(t);
        expect(_card('q'), findsOneWidget);
        expect(key('live-understanding-answer-q'), findsNothing, reason: field);
        for (final words in [_offTopic, _unlabelled, _clarification]) {
          expect(_inside('q', words), findsNothing);
        }
      }
      api.row('r')
        ..clear()
        ..addAll(original);
      await _poll(t);
      expect(_inside('q', _clarification), findsOneWidget);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'No checks on oneself, other checks, lost ancestors or posts in another thread',
    (t) async {
      final api = _Board();
      api.rows.add(_row('other', 'author', 8, 'موقف منفصل في نفس الموضوع.'));
      await _open(t, _wide, scenario: api);
      final original = Json.of(api.row('q'));
      for (final (field, value) in <(String, Object)>[
        ('author_id', 'peer'),
        ('reply_to', 'missing'),
        ('topic', 'money'),
        ('parent_id', 'other'),
        ('created_at', _at(2)),
        ('reply_target_unavailable', true),
      ]) {
        api.row('q')
          ..clear()
          ..addAll(original)
          ..[field] = value;
        await _poll(t);
        expect(_card('q'), findsNothing, reason: field);
      }
      api.row('q')
        ..clear()
        ..addAll(original);
      api.rows.add(
        _row(
          'double',
          'host',
          9,
          'فاهم إنك سألت زميلك الأول؟',
          parent: 'p',
          reply: 'q',
          intent: 'echoCheck',
        ),
      );
      await _poll(t);
      expect(_card('double'), findsNothing);
      expect(_card('q'), findsOneWidget);
      api.row('t')['reply_target_unavailable'] = true;
      await _poll(t);
      expect(_card('q'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final member in ['peer', 'author', 'host']) {
    testWidgets(
      'Blocking $member removes the entire excerpt from the current screen',
      (t) async {
        final api = await _open(t, const Size(390, 844));
        expect(_card('q'), findsOneWidget);
        api.blocked.add(member);
        await _poll(t);
        expect(_card('q'), findsNothing);
        for (final words in [_target, _question, _clarification]) {
          expect(find.textContaining(words), findsNothing);
        }
        expect(api.writes, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Activity shows exact incoming checks and answers as well as a watched reply, not free conversation',
    (t) async {
      final api = _Board()..includeMine();
      api.watched.add('p');
      api.notify('question', 'in');
      api.notify('answer', 'yes');
      api.notify('ordinary', 'unrelated');
      api.notify('observed', 'r', kind: 'watch');
      api.notify('invalid', 'x', kind: 'watch');
      await _open(t, _wide, scenario: api);
      await _press(t, 'live-tab-2');
      expect(key('live-event-ordinary'), findsOneWidget);
      await _press(t, 'live-activity-understanding');
      expect(key('live-event-ordinary'), findsNothing);
      expect(key('live-event-invalid'), findsNothing);
      for (final id in ['question', 'answer', 'observed']) {
        expect(key('live-event-$id'), findsOneWidget);
      }
      await _press(t, 'live-event-answer');
      expect(key('live-thread-entry-yes'), findsOneWidget);
      await _press(t, 'live-thread-back');
      api.rows.removeWhere((row) => row['id'] == 'mine');
      api.blocked.add('peer');
      await _poll(t);
      expect(key('live-event-observed'), findsNothing);
      expect(key('live-event-answer'), findsNothing);
      expect(key('live-event-question'), findsOneWidget);
      expect(find.textContaining(_confirmed), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Reactions and saves target the actual clarification and switch to its check on withdrawal',
    (t) async {
      final api = await _open(t, _wide);
      expect(key('live-impact-t'), findsNothing);
      expect(key('live-impact-q'), findsNothing);
      await _press(t, 'live-impact-r');
      await _press(t, 'live-effect-perspective');
      expect(api.writes.single, {
        'op': 'impact',
        'post': 'r',
        'kind': 'perspective',
        'viewer': 'me',
      });
      await _press(t, 'live-save-r');
      expect(api.writes.last, {
        'op': 'save',
        'post': 'r',
        'enabled': true,
        'viewer': 'me',
      });
      api.rows.removeWhere((row) => row['id'] == 'r');
      await _poll(t);
      expect(key('live-save-r'), findsNothing);
      expect(key('live-reply-q'), findsOneWidget);
      await _press(t, 'live-save-q');
      expect(api.writes.last['post'], 'q');
      expect(api.writes, hasLength(3));
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Reveal and conceal the two speakers without exposing a bystander',
    (t) async {
      await _open(t, _wide);
      _expectAnonymous();
      await _press(t, 'live-mask');
      for (final who in [_sourceWriter, _writer]) {
        expect(_inside('q', who), findsWidgets);
      }
      expect(_inside('q', _otherWriter), findsNothing);
      await _press(t, 'live-mask');
      _expectAnonymous();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'An ordinary post menu starts a check without publishing or revealing the speaker',
    (t) async {
      final api = await _open(t, _wide, startOnFeed: true);
      await _press(t, 'live-menu-p');
      await _press(t, 'live-menu-understand-p');
      expect(key('live-understanding-editor'), findsOneWidget);
      expect(t.widget<Text>(key('live-understanding-origin')).data, _post);
      _expectAnonymous();
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Checking a post does not prevent asking separately about a specific reply',
    (t) async {
      final api = _Board()..includeMine();
      await _open(t, _wide, scenario: api, startOnFeed: true);
      await _press(t, 'live-menu-p');
      expect(key('live-menu-understand-p'), findsNothing);
      await t.tapAt(const Offset(4, 4));
      await t.pumpAndSettle();
      await _press(t, 'live-open-p');
      await _press(t, 'live-menu-s');
      await _press(t, 'live-menu-understand-s');
      expect(key('live-understanding-editor'), findsOneWidget);
      expect(t.widget<Text>(key('live-understanding-origin')).data, _sibling);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'No check action on my own post, an unavailable reply, a check or its answer',
    (t) async {
      final api = _Board()..includeMine();
      api.row('s')['reply_target_unavailable'] = true;
      await _open(t, const Size(1080, 4000), scenario: api, startOnFeed: true);
      Future<void> unavailable(String id) async {
        await _press(t, 'live-menu-$id');
        expect(key('live-share-$id'), findsOneWidget);
        expect(key('live-menu-understand-$id'), findsNothing);
        await t.tapAt(const Offset(4, 4));
        await t.pumpAndSettle();
      }

      await unavailable('m');
      await _press(t, 'live-open-p');
      for (final id in ['s', 'q', 'r']) {
        await unavailable(id);
      }
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
