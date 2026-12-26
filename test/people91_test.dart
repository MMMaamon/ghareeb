// Who is talking stands beside the words from the start, and a member's page
// opens with the member. Questions keep one door, after the people.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/identity/fog.dart';
import 'package:ghareeb/identity/look.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

const _base = 'https://ghareeb-test.momomaabosh-a81.workers.dev/';
const _writer = 'قمر 836117', _other = 'نهر 627229', _me = 'أفق 873206';

final _looks = {
  'writer': const Look(figure: 2, sky: 4, scene: 2, item: 3).code,
  'other': const Look(figure: 5, sky: 1, scene: 1, item: 0).code,
  'reader': 1,
};

Json _face(String id, String name) => {
  'id': id,
  'name': name,
  'avatar': _looks[id],
  'created_at': '2026-03-01T07:00:00Z',
  'points': 0,
};

Json _post(
  String id,
  String author,
  String body, {
  String topic = 'work',
  int hour = 1,
  String? parent,
}) => {
  'id': id,
  'author_id': author,
  'topic': topic,
  'kind': parent == null ? 'story' : 'reply',
  'helpful': 0,
  'voted': false,
  'body': body,
  'parent_id': ?parent,
  'created_at': '2026-04-08T${'$hour'.padLeft(2, '0')}:20:00Z',
};

final _talk = [
  _post('first', 'writer', 'مديري شكر زميلي على شغلي قدّام الفريق.'),
  _post('answer', 'other', 'كلمته لوحدنا وبهدوء.', hour: 2, parent: 'first'),
  _post('second', 'writer', 'الإيجار زاد فجأة.', topic: 'money', hour: 3),
  _post('elsewhere', 'other', 'أول يوم ليا في شغل جديد.', hour: 4),
  _post('said', 'writer', 'اسأل عن مكان القهوة.', hour: 5, parent: 'elsewhere'),
  _post('own', 'reader', 'قلت لأ لطلب مش وقته.', topic: 'life', hour: 6),
];

class _Site {
  _Site(this.posts, {this.archive = false});
  final bool archive;
  final views = <String>[];
  Json history(Uri uri) {
    final result = <String, dynamic>{};
    for (final item
        in (jsonDecode(uri.queryParameters['history92'] ?? '[]') as List)
            .cast<Json>()) {
      final path = item['key'] as String;
      views.add(path);
      final older = item['items'] != null;
      result[path] = switch (path) {
        'saved' => {
          'items': {
            'ids': [older ? 'first' : 'said'],
            if (!older) 'next': [1, 'said'],
          },
        },
        'person:writer' => {
          'postCount': 61,
          'replyCount': 2,
          'topics': ['work', 'money'],
          'posts': {
            'ids': ['second', 'first'],
          },
          'answers': {
            'ids': ['again', 'said'],
          },
        },
        'thread:first' => {
          'total': 2,
          'items': {
            'ids': ['answer', 'again'],
          },
        },
        _ => <String, dynamic>{},
      };
    }
    return result;
  }

  final List<Json> posts;
  final asked = <Json>[];

  Future<http.Response> handle(http.Request request) async {
    http.Response json(Object value) =>
        http.Response.bytes(utf8.encode(jsonEncode(value)), 200);
    if (request.url.path == '/api/meet') {
      return json({
        'ok': true,
        'card': {'open': false, 'met': 0, 'picks': <Json>[]},
        'next': DateTime.now()
            .add(const Duration(hours: 9))
            .toUtc()
            .toIso8601String(),
        'ready': true,
      });
    }
    if (request.url.path == '/api/direct') {
      return json({'viewer': 'reader', 'conversations': <Json>[]});
    }
    if (request.method == 'POST') {
      asked.add(jsonDecode(utf8.decode(request.bodyBytes)) as Json);
      return json({'ok': true});
    }
    return json({
      'signedIn': true,
      'post_intents': true,
      'extended72': true,
      'me': _face('reader', _me),
      'members': [_face('writer', _writer), _face('other', _other)],
      'following': <String>[],
      'place69': {'rounds': <String, Object>{}, 'answered': <String>[]},
      'mutual': <String>[],
      'hasUnreadDirect': false,
      'posts': posts,
      if (archive) ...{
        'history92': history(request.url),
        'saved': ['first', 'said'],
      },
    });
  }
}

late SharedPreferences _device;

Future<_Site> _start(
  WidgetTester t, {
  List<Json>? posts,
  Size size = const Size(390, 844),
  double scale = 1,
  bool nameless = false,
  bool archive = false,
}) async {
  t.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  t.platformDispatcher
    ..textScaleFactorTestValue = scale
    ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  SharedPreferences.setMockInitialValues({});
  _device = await SharedPreferences.getInstance();
  final site = _Site(posts ?? _talk, archive: archive);
  final client = MockClient(site.handle);
  addTearDown(client.close);
  await _open(t, client);
  if (nameless) {
    await _switchNames(t);
    await _tap(t, key('live-tab-0'));
  }
  return site;
}

Future<void> _open(WidgetTester t, http.Client client) async {
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        localStoreProvider.overrideWithValue(_device),
        liveHttpProvider.overrideWithValue(client),
        liveLocationProvider.overrideWithValue(Uri.parse(_base)),
        liveVaultProvider.overrideWithValue(
          (input) async => {
            'password': '1' * 64,
            'vault': {'pub': 'test', 'wrapped': 'test'},
            'local': 'test',
            'code': 'abcde-12345-abcde-12345-abcde-12345-abcde-12345',
          },
        ),
      ],
      child: const LiveNetwork(),
    ),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

/// Looks down the page, then back up it.
Future<void> _see(WidgetTester t, Finder f) async {
  for (final step in const [-120.0, 120.0]) {
    for (var i = 0; i < 45 && f.hitTestable().evaluate().isEmpty; i++) {
      final page = find.byType(Scrollable).hitTestable().evaluate();
      if (page.isEmpty) return;
      final area = page
          .map((e) => t.getRect(find.byWidget(e.widget)))
          .reduce((a, b) => b.width > a.width ? b : a);
      await t.dragFrom(Offset(area.left + 5, area.center.dy), Offset(0, step));
      await t.pumpAndSettle();
    }
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await _see(t, f);
  await t.tap(f.hitTestable().first);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> _switchNames(WidgetTester t) async {
  await _tap(t, key('live-tab-4'));
  await _tap(t, key('look85-open'));
  await _tap(t, key('names91'));
  await _back(t);
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(loadReviewFonts);

  testWidgets(
    'Read the same voice in two contexts and ask on the original reply without publishing',
    (t) async {
      final api = await _start(
        t,
        size: const Size(390, 844),
        posts: [
          ..._talk,
          {
            ..._post(
              'shared',
              'writer',
              'قلت له هرد عليك بكرة.',
              topic: 'life',
              hour: 8,
              parent: 'own',
            ),
            'intent': 'disagree',
          },
        ],
      );
      await _tap(t, key('nav-discover67'));
      final card = key('voices93');
      expect(
        find.descendant(of: card, matching: find.text('قلت له هرد عليك بكرة.')),
        findsOneWidget,
      );
      await _tap(t, key('voice-other93'));
      expect(
        find.descendant(of: card, matching: find.text('اسأل عن مكان القهوة.')),
        findsOneWidget,
      );
      await _tap(t, key('voice-profile93'));
      await _tap(t, key('together94'));
      expect(key('watch93-own'), findsOneWidget);
      await _tap(t, key('people94'));
      await _tap(t, key('lens93-different'));
      await _tap(t, key('moment-ask93'));
      expect(key('live-composer'), findsOneWidget);
      expect(
        find.text('إيه اللي حابب تفهمه عن التصرّف ده أو ردّ فعل الطرف التاني؟'),
        findsWidgets,
      );
      expect(api.asked, isEmpty);
      await _finish(t);
    },
  );

  for (final width in [320.0, 390.0, 1150.0]) {
    testWidgets(
      'Separate history, linked dialogue, another discussion and saved cursor at $width',
      (t) async {
        final api = await _start(
          t,
          size: Size(width, 840),
          archive: true,
          posts: [
            ..._talk,
            {
              ..._post(
                'again',
                'writer',
                'سمعت رأيه واتفقنا نوضّح الموضوع سوا.',
                hour: 7,
                parent: 'first',
              ),
              'reply_to': 'answer',
              'intent': 'rethink',
            },
          ],
        );
        await _tap(t, find.text(_writer).first);
        expect(api.views, contains('person:writer'));
        expect(find.text('مواقفه · 61'), findsOneWidget);
        expect(key('public-dialogue92'), findsOneWidget);
        final card = key('public-dialogue92');
        expect(key('favorite93'), findsOneWidget);
        expect(key('lens93-supported'), findsNothing);
        await _tap(t, key('lens93-changed'));
        expect(
          find.descendant(
            of: card,
            matching: find.text('سمعت رأيه واتفقنا نوضّح الموضوع سوا.'),
          ),
          findsOneWidget,
        );
        expect(key('watch93-first'), findsOneWidget);
        expect(key('moment-next92'), findsNothing);
        await _tap(t, key('lens93-all'));
        expect(
          find.descendant(
            of: card,
            matching: find.text('كلمته لوحدنا وبهدوء.'),
          ),
          findsOneWidget,
        );
        await _tap(t, key('moment-next92'));
        expect(
          find.descendant(
            of: card,
            matching: find.text('اسأل عن مكان القهوة.'),
          ),
          findsOneWidget,
        );
        await _tap(t, key('moment-next92'));
        await _tap(t, key('moment-thread92'));
        expect(api.views, contains('thread:first'));
        expect(key('live-thread'), findsOneWidget);
        await _back(t);
        expect(key('public-dialogue92'), findsOneWidget);
        await _back(t);
        await _tap(t, key('home-saved92'));
        expect(api.views, contains('saved'));
        expect(find.text('اسأل عن مكان القهوة.'), findsWidgets);
        await _tap(t, key('history-older92'));
        expect(
          find.text('مديري شكر زميلي على شغلي قدّام الفريق.'),
          findsWidgets,
        );
        await _tap(t, key('history-newer92'));
        expect(find.text('اسأل عن مكان القهوة.'), findsWidgets);
        expect(api.asked, isEmpty);
        await _finish(t);
      },
    );
  }

  testWidgets(
    'A short multiline turn stays intact and long replies expand in the same exchange',
    (t) async {
      const middle =
          'إنك رجعت له الأول. كان سهل تفترض إن القص كفاية.\n\nهسيب الصورة لينا، وأنزّل صورة السفرة بعد ما قمنا. كل واحد فينا هيعرف طبقه.';
      final long = '${'سألته قبل ما أنزّلها. ' * 10} واتفقنا نحتفظ بالصورة.';
      await _start(
        t,
        size: const Size(320, 720),
        archive: true,
        posts: [
          _post('first', 'writer', 'كنا عايزين ننزل صورة.'),
          _post('answer', 'other', middle, hour: 2, parent: 'first'),
          {
            ..._post('again', 'writer', long, hour: 3, parent: 'first'),
            'reply_to': 'answer',
          },
        ],
      );
      await _tap(t, find.text(_writer).first);
      final card = key('public-dialogue92');
      final turn = find.descendant(of: card, matching: find.text(middle));
      expect(t.widget<Text>(turn).maxLines, isNull);
      final full = find.descendant(of: card, matching: find.text(long));
      expect(full, findsNothing);
      final expand = key('moment-expand92-again');
      await _tap(t, expand);
      expect(full, findsOneWidget);
      await _tap(t, expand);
      expect(full, findsNothing);
      expect(turn, findsOneWidget);
      await _finish(t);
    },
  );

  testWidgets('Words stand beside a nickname and a drawing from the start', (
    t,
  ) async {
    final talk = t.ensureSemantics();
    await _start(t);
    expect(find.text(_writer), findsWidgets);
    expect(find.text('اعرفه من مواقفه'), findsNothing);
    // The drawing beside a nickname is not read out as another name.
    expect(find.bySemanticsLabel(RegExp('^$_writer')), findsWidgets);
    // A reply under a post says whose it is, and leads to them.
    await _see(t, key('who91-answer'));
    expect(
      find.descendant(of: key('who91-answer'), matching: find.text(_other)),
      findsOneWidget,
    );
    expect(find.text('ردّ من النقاش'), findsNothing);
    await _tap(t, key('who91-answer'));
    expect(t.widget<Text>(key('live-profile-name')).data, _other);
    await _back(t);
    await _tap(t, key('nav-discover67'));
    expect(find.text('اعرفه من مواقفه'), findsNothing);
    talk.dispose();
    await _finish(t);
  });

  testWidgets('Reading without nicknames is kept on the device', (t) async {
    final site = await _start(t, nameless: true);
    expect(find.text(_writer), findsNothing);
    expect(find.text(_other), findsNothing);
    expect(find.text('اعرفه من مواقفه'), findsWidgets);
    expect(_device.getKeys().where((k) => k.endsWith('names91')), hasLength(1));
    // Nobody is told about it.
    expect(site.asked, isEmpty);

    // It holds in the discussion, and after the site opens again.
    await _tap(t, find.text('مديري شكر زميلي على شغلي قدّام الفريق.'));
    expect(find.text(_writer), findsNothing);
    expect(find.text('صاحب النقاش'), findsWidgets);
    final client = MockClient(site.handle);
    addTearDown(client.close);
    await _open(t, client);
    expect(find.text(_writer), findsNothing);

    // The way back stands above the page while names are hidden.
    await _tap(t, key('social-mask68'));
    expect(find.text(_writer), findsWidgets);
    expect(key('social-mask68'), findsNothing);
    await _finish(t);
  });

  for (final (size, scale) in const [
    (Size(320, 640), 1.0),
    (Size(320, 640), 2.0),
    (Size(390, 844), 1.0),
    (Size(1280, 860), 1.0),
  ]) {
    testWidgets(
      'An empty community asks for words at ${size.width}×${size.height}, '
      '$scale',
      (t) async {
        String? copied;
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        await _start(t, posts: const [], size: size, scale: scale);
        expect(key('first91'), findsOneWidget);
        // No choice is asked for here.
        expect(key('daily75-first'), findsNothing);
        // This is a shortcut, not a forced poll in the feed.
        expect(key('home-place92'), findsOneWidget);
        expect(
          find.descendant(
            of: key('home-place92'),
            matching: find.text('لو كنت مكاني'),
          ),
          findsOneWidget,
        );
        expect(key('home-saved92'), findsOneWidget);
        await _tap(t, key('invite91'));
        // The way in says nothing about who sent it.
        expect(Uri.parse(copied!.split('\n').last).path, '/');
        expect(Uri.parse(copied!.split('\n').last).hasQuery, isFalse);
        expect(Uri.parse(copied!.split('\n').last).hasFragment, isFalse);
        expect(copied, isNot(contains(_me)));
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        await _tap(t, key('first91-vent'));
        expect(find.byType(TextField), findsWidgets);
        await _finish(t);
      },
    );

    testWidgets(
      'Explore starts with people at ${size.width}×${size.height}, $scale',
      (t) async {
        await _start(t, size: size, scale: scale);
        await _tap(t, key('nav-discover67'));
        await _see(t, key('discover69-people'));
        expect(key('groups87-door'), findsNothing);
        await _tap(t, key('communities94'));
        await _see(t, key('groups87-door'));
        expect(key('groups87-door'), findsOneWidget);
        expect(key('discover69-people'), findsNothing);
        expect(key('stranger88-open'), findsNothing);
        await _tap(t, key('questions91-door'));
        for (final part in [
          key('stranger88-open'),
          find.text('لو كنت مكاني'),
          key('live-daily'),
        ]) {
          await _see(t, part);
          expect(part, findsOneWidget);
        }
        await _back(t);
        expect(key('questions91'), findsNothing);
        await _finish(t);
      },
    );

    testWidgets('A member is met before what is known about them at '
        '${size.width}×${size.height}, $scale', (t) async {
      await _start(t, size: size, scale: scale);
      await _tap(t, find.text(_writer));
      expect(t.widget<Text>(key('live-profile-name')).data, _writer);
      final name = t.getRect(key('live-profile-name'));
      final scene = t.getRect(find.byType(FogScene).hitTestable().first);
      expect(scene.top, lessThan(name.top));
      await _tap(t, key('person91-posts'));
      await _see(t, find.text('الإيجار زاد فجأة.'));
      expect(find.text('الإيجار زاد فجأة.'), findsOneWidget);
      // Full cards and public interactions have separate sections.
      await _tap(t, key('people94'));
      await _see(t, key('public-dialogue92'));
      final row = key('person91-row-said');
      final answer = find.text('اسأل عن مكان القهوة.');
      expect(
        find.descendant(of: key('public-dialogue92'), matching: answer),
        findsOneWidget,
      );
      expect(row, findsNothing);
      await _tap(t, key('person91-replies'));
      await _see(t, row);
      expect(find.descendant(of: row, matching: answer), findsOneWidget);
      expect(key('person91-row-second'), findsNothing);

      // One button holds the rest, and the way back is the page itself.
      await _tap(t, key('person91-more'));
      expect(key('person91-posts'), findsNothing);
      await _back(t);
      await _see(t, key('person91-posts'));
      expect(key('person91-posts'), findsOneWidget);
      await _back(t);
      expect(key('live-home'), findsOneWidget);
      await _finish(t);
    });
  }

  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets(
      'Main actions stay in the same place from profile and question at $size',
      (t) async {
        await _start(t, size: size);
        final inbox = key('live-tab-3');
        final rect = t.getRect(inbox);
        await _tap(t, key('nav-portrait67'));
        expect(t.getRect(inbox), rect);
        await _tap(t, key('live-tab-0'));
        expect(key('detail94'), findsNothing);
        await _tap(t, key('home-place92'));
        expect(key('detail94'), findsOneWidget);
        expect(t.getRect(inbox), rect);
        await _tap(t, key('nav-discover67'));
        expect(key('people-tab94'), findsOneWidget);
        expect(key('detail94'), findsNothing);
        await _finish(t);
      },
    );
  }

  testWidgets('The own page starts with the drawing and the first post', (
    t,
  ) async {
    await _start(t, posts: const []);
    await _tap(t, key('nav-portrait67'));
    expect(t.widget<Text>(key('live-profile-name')).data, _me);
    expect(key('profile-design86'), findsOneWidget);
    expect(key('detail94'), findsOneWidget);
    expect(key('live-tab-3').hitTestable(), findsOneWidget);
    expect(
      find.descendant(
        of: key('nav-portrait67'),
        matching: find.byType(PersonaAvatar),
      ),
      findsOneWidget,
    );
    await _tap(t, key('person91-write'));
    expect(find.byType(TextField), findsWidgets);
    await _finish(t);
  });
}
