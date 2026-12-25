import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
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

const _post = 'زميلي بطل يتكلم في الاجتماعات بعد آخر خلاف بينّا.';
const _target = 'سألته على انفراد لو يحب أسمعه من غير ما أقاطعه.';
const _sibling = 'بعت له رسالة قبل ما أرجع البيت.';
const _words = 'كنت فاكر إن سكوته موافقة. كلامك خلّاني أسأله عن رأيه.';
const _ordinary = 'أنا كمان مرّيت بموقف مشابه.';
const _mine = 'افتكرت صاحبي اللي ساعدني وقتها، وكلمته أشكره.';
const _myReply = 'في الاجتماع اللي بعده سبت له مساحة يتكلم الأول.';
const _received = 'لما جرّبت كده مع أخويا ارتحت إننا اتكلمنا بهدوء.';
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
  // Two neighboring replies by the same member. Only the first has an effect.
  final rows = [
    _row('p', 'host', 1, _post),
    _row('t', 'peer', 2, _target, parent: 'p'),
    _row('s', 'peer', 3, _sibling, parent: 'p'),
    _row(
      'q',
      'author',
      4,
      _words,
      parent: 'p',
      reply: 't',
      intent: 'effectPerspective',
    ),
    _row('x', 'host', 5, _ordinary, parent: 'p', reply: 't'),
  ];

  void includeMine() {
    rows.addAll([
      _row('mine', 'me', 6, _mine, parent: 'p', intent: 'effectSupport'),
      _row('myReply', 'me', 7, _myReply, parent: 'p'),
      _row(
        'in',
        'author',
        8,
        _received,
        parent: 'p',
        reply: 'myReply',
        intent: 'effectRelief',
      ),
    ]);
  }

  final impacts = <String, String>{};
  final saved = <String>{};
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
      if (body['op'] == 'impact') {
        final id = body['post'] as String;
        final target = row(id)['parent_id'] == null
            ? ContentRef.post(id)
            : ContentRef.reply(id);
        impacts[target.key] = body['kind'] as String;
      }
      if (body['op'] == 'save' && body['enabled'] == true) {
        saved.add(body['post'] as String);
      }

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
          'my_impacts': impacts,
          'saved': saved.toList(),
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
    await _press(t, 'live-feed-effects');
  }
  return api;
}

Finder _card(String id) => key('live-effect-card-$id');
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
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';

    testWidgets('Only the exact exchange appears at $variant', (t) async {
      final api = await _open(t, size, scale: scale, dark: dark);
      expect(_card('q'), findsOneWidget);
      final target = _inside('q', _target);
      final story = _inside('q', _words);
      for (final part in [target, story]) {
        expect(part, findsOneWidget);
      }
      expect(t.getTopLeft(target).dy, lessThan(t.getTopLeft(story).dy));
      for (final unrelated in [_post, _sibling, _ordinary]) {
        expect(_inside('q', unrelated), findsNothing);
      }
      _expectAnonymous();
      if (captureReview && size.width == 320) {
        await Scrollable.ensureVisible(t.element(target), alignment: .15);
        await t.pumpAndSettle();
      }
      await saveReview(t, 'live-effect-stories-$variant');
      expect(t.takeException(), isNull);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Separate private and public choices at $variant', (t) async {
      final api = await _open(
        t,
        size,
        scale: scale,
        dark: dark,
        startOnFeed: true,
      );
      await _press(t, 'live-impact-p');
      for (final kind in ImpactKind.values) {
        final id = kind.name;
        expect(key('live-effect-$id'), findsOneWidget);
      }
      final share = key('live-public-effect-p');
      expect(share, findsOneWidget);
      if (captureReview && size.width == 320) {
        await Scrollable.ensureVisible(t.element(share), alignment: .95);
        await t.pumpAndSettle();
      }
      await saveReview(t, 'live-effect-picker-$variant');
      expect(t.takeException(), isNull);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Each turn opens the cited entry and returns to the same feed', (
    t,
  ) async {
    final api = await _open(t, const Size(390, 844));
    for (final (turn, id) in [('target', 't'), ('reply', 'q')]) {
      await _press(t, 'live-effect-$turn-q');
      expect(key('live-thread-entry-$id'), findsOneWidget);
      _expectAnonymous();
      await _press(t, 'live-thread-back');
      expect(_card('q'), findsOneWidget);
    }
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Written and received filters follow the exact target in a shared thread',
    (t) async {
      final api = _Board()..includeMine();
      await _open(t, _wide, scenario: api);
      void shown(Set<String> ids) {
        for (final id in ['q', 'mine', 'in']) {
          expect(
            _card(id),
            ids.contains(id) ? findsOneWidget : findsNothing,
            reason: id,
          );
        }
      }

      shown({'q', 'mine', 'in'});
      expect(_inside('mine', _post), findsOneWidget);
      expect(_inside('mine', _mine), findsOneWidget);
      expect(_inside('in', _myReply), findsOneWidget);
      expect(_inside('in', _received), findsOneWidget);
      await _press(t, 'live-effects-mine');
      shown({'mine'});
      await _press(t, 'live-effects-received');
      shown({'in'});
      api.rows.removeWhere((e) => e['id'] == 'myReply');
      await _poll(t);
      shown({});
      await _press(t, 'live-effects-all');
      shown({'q', 'mine'});
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A thread owner does not receive public effects for other speakers',
    (t) async {
      final api = _Board();
      api.row('p')['author_id'] = 'me';
      api.rows.add(
        _row(
          'direct',
          'peer',
          7,
          _mine,
          parent: 'p',
          intent: 'effectUnderstood',
        ),
      );
      await _open(t, _wide, scenario: api);
      expect(_card('q'), findsOneWidget);
      await _press(t, 'live-effects-received');
      expect(_card('q'), findsNothing);
      expect(_card('direct'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Search covers both public texts without indexing other turns', (
    t,
  ) async {
    final api = await _open(t, _wide);
    await _press(t, 'live-search-button');
    for (final (phrase, match) in [
      ('أسمعه', true),
      ('بعد آخر خلاف', false),
      ('بعت له', false),
      ('بموقف مشابه', false),
      ('سكوته موافقة', true),
    ]) {
      await t.enterText(key('live-search'), phrase);
      await t.pumpAndSettle();
      expect(_card('q'), match ? findsOneWidget : findsNothing, reason: phrase);
    }
    api.rows.removeWhere((e) => e['id'] == 't');
    await _poll(t);
    expect(_card('q'), findsNothing);
    expect(find.textContaining(_words), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Reveal and hide both speakers without the root author', (
    t,
  ) async {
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
  });

  testWidgets('Only the five explicit public intents produce an exchange', (
    t,
  ) async {
    final api = await _open(t, _wide);
    for (final (wire, kind) in [
      ('effectUnderstood', ImpactKind.understood),
      ('effectPerspective', ImpactKind.perspective),
      ('effectLaughter', ImpactKind.laughter),
      ('effectSupport', ImpactKind.support),
      ('effectRelief', ImpactKind.relief),
    ]) {
      api.row('q')['intent'] = wire;
      await _poll(t);
      expect(_inside('q', kind.label), findsOneWidget, reason: wire);
      api.row('q')['intent'] = kind.name;
      await _poll(t);
      expect(_card('q'), findsNothing, reason: kind.name);
    }
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'No exchange with oneself, another effect, a missing or unrelated turn',
    (t) async {
      final api = _Board();
      api.rows.add(_row('other', 'peer', 1, _ordinary));
      await _open(t, _wide, scenario: api);
      final original = Json.of(api.row('q'));
      for (final (field, value) in <(String, Object)>[
        ('author_id', 'peer'),
        ('reply_to', 'missing'),
        ('topic', 'money'),
        ('parent_id', 'other'),
        ('created_at', _at(2)),
        ('body', 'قصير'),
        ('body', 'س' * 601),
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
          'again',
          'peer',
          9,
          _mine,
          parent: 'p',
          reply: 'q',
          intent: 'effectRelief',
        ),
      );
      await _poll(t);
      expect(_card('q'), findsOneWidget);
      expect(_card('again'), findsNothing);
      api.row('t')['reply_target_unavailable'] = true;
      await _poll(t);
      expect(_card('q'), findsNothing);
      expect(_card('again'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final member in ['peer', 'author', 'host']) {
    testWidgets('Blocking $member withdraws both sides of the exchange', (
      t,
    ) async {
      final api = await _open(t, const Size(390, 844));
      expect(_card('q'), findsOneWidget);
      api.blocked.add(member);
      await _poll(t);
      expect(_card('q'), findsNothing);
      for (final words in [_target, _words]) {
        expect(find.textContaining(words), findsNothing);
      }
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('A private response remains private even after a thank-you', (
    t,
  ) async {
    final api = _Board();
    api.rows.removeWhere((e) => e['id'] == 'q');
    api.impacts['post:p'] = 'laughter';
    api.notify('private', 'p', kind: 'thanks');
    api.activity.single['effect'] = 'laughter';
    await _open(t, _wide, scenario: api, startOnFeed: true);
    expect(key('live-effect-preview-p'), findsNothing);
    await _press(t, 'live-impact-p');
    expect(key('live-effect-clear'), findsOneWidget);
    await _press(t, 'live-public-effect-p');
    expect(key('live-effect-editor'), findsOneWidget);
    expect(t.widget<Text>(key('live-effect-origin')).data, _post);
    expect(
      t.widget<TextField>(key('live-effect-input')).controller!.text,
      isEmpty,
    );
    for (final kind in ImpactKind.values) {
      final name = kind.name;
      expect(
        t.widget<ChoiceChip>(key('live-effect-kind-$name')).selected,
        isFalse,
      );
    }
    await _press(t, 'live-effect-editor-close');
    expect(key('live-effect-preview-p'), findsNothing);
    await _press(t, 'live-feed-effects');
    expect(_card('p'), findsNothing);
    expect(find.textContaining(_post), findsNothing);
    expect(find.textContaining(_target), findsNothing);
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Card reactions and saves address the public reply only', (
    t,
  ) async {
    final api = await _open(t, _wide);
    expect(key('live-impact-t'), findsNothing);
    expect(key('live-reply-q'), findsOneWidget);
    await _press(t, 'live-impact-q');
    expect(key('live-public-effect-q'), findsNothing);
    await _press(t, 'live-effect-laughter');
    expect(api.writes.single, {
      'op': 'impact',
      'post': 'q',
      'kind': 'laughter',
      'viewer': 'me',
    });
    expect(_inside('q', ImpactKind.perspective.label), findsOneWidget);
    await _press(t, 'live-save-q');
    expect(api.writes.last, {
      'op': 'save',
      'post': 'q',
      'enabled': true,
      'viewer': 'me',
    });
    expect(api.writes, hasLength(2));
    api.rows.removeWhere((e) => e['id'] == 'q');
    await _poll(t);
    expect(_card('q'), findsNothing);
    expect(key('live-save-q'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'The post excerpt opens its public reply and vanishes on withdrawal',
    (t) async {
      final api = _Board();
      api.rows.add(
        _row('direct', 'peer', 6, _mine, parent: 'p', intent: 'effectSupport'),
      );
      api.impacts['post:p'] = 'laughter';
      await _open(t, _wide, scenario: api, startOnFeed: true);
      final excerpt = key('live-effect-preview-p');
      expect(excerpt, findsOneWidget);
      expect(
        find.descendant(of: excerpt, matching: find.textContaining(_mine)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: excerpt, matching: find.textContaining(_words)),
        findsNothing,
      );
      _expectAnonymous();
      await _press(t, 'live-effect-preview-p');
      expect(
        find.descendant(
          of: key('live-thread-entry-direct'),
          matching: key('live-thread-share-reply'),
        ),
        findsOneWidget,
      );
      await _press(t, 'live-thread-back');
      api.rows.removeWhere((row) => row['id'] == 'direct');
      await _poll(t);
      expect(excerpt, findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Open an existing effect instead of duplicating it or changing the private reaction',
    (t) async {
      final api = _Board()..includeMine();
      api.impacts['post:p'] = 'laughter';
      await _open(t, _wide, scenario: api, startOnFeed: true);
      await _press(t, 'live-impact-p');
      expect(key('live-public-effect-p'), findsNothing);
      await _press(t, 'live-open-effect-p');
      expect(key('live-thread-entry-mine'), findsOneWidget);
      expect(key('live-effect-editor'), findsNothing);
      expect(api.writes, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('The menu on a neighboring comment cites only its own words', (
    t,
  ) async {
    final api = await _open(t, _wide, startOnFeed: true);
    await _press(t, 'live-open-p');
    await _press(t, 'live-menu-s');
    await _press(t, 'live-menu-effect-s');
    expect(key('live-effect-editor'), findsOneWidget);
    expect(t.widget<Text>(key('live-effect-origin')).data, _sibling);
    expect(api.writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Activity limits public effects to exact incoming and watched replies',
    (t) async {
      final api = _Board()..includeMine();
      api.watched.add('p');
      api.notify('received', 'in');
      api.notify('observed', 'q', kind: 'watch');
      api.notify('ordinary', 'x', kind: 'watch');
      api.notify('wrongRecipient', 'q');
      api.notify('wrongActor', 'in');
      api.activity.last['actor'] = 'host';
      api.notify('private', 'mine', kind: 'impact');
      api.activity.last.addAll({
        'actor': 'peer',
        'effect': 'support',
        'thanked': false,
      });
      await _open(t, _wide, scenario: api);
      await _press(t, 'live-tab-2');
      expect(key('live-event-ordinary'), findsOneWidget);
      expect(key('live-event-private'), findsOneWidget);
      await _press(t, 'live-activity-effects');
      for (final id in [
        'ordinary',
        'private',
        'wrongRecipient',
        'wrongActor',
      ]) {
        expect(key('live-event-$id'), findsNothing, reason: id);
      }
      for (final id in ['received', 'observed']) {
        expect(key('live-event-$id'), findsOneWidget);
      }
      await _press(t, 'live-event-received');
      expect(key('live-thread-entry-in'), findsOneWidget);
      await _press(t, 'live-thread-back');
      api.watched.clear();
      await _poll(t);
      expect(key('live-event-observed'), findsNothing);
      expect(key('live-event-received'), findsOneWidget);
      api.rows.removeWhere((row) => row['id'] == 'myReply');
      await _poll(t);
      expect(key('live-event-received'), findsNothing);
      expect(find.textContaining(_received), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
