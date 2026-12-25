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
  _Site(this.posts);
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
  final site = _Site(posts ?? _talk);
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
        expect(find.text('لو كنت مكاني'), findsNothing);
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
        final order = [
          key('discover69-people'),
          key('groups87-door'),
          key('questions91-door'),
        ];
        for (final part in order.skip(1)) {
          await _see(t, part);
          expect(part, findsOneWidget);
        }
        expect(find.text('لو كنت مكاني'), findsNothing);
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
      await _see(t, find.text('الإيجار زاد فجأة.'));
      expect(find.text('الإيجار زاد فجأة.'), findsOneWidget);
      expect(find.text('اسأل عن مكان القهوة.'), findsNothing);
      await _tap(t, key('person91-replies'));
      await _see(t, find.text('اسأل عن مكان القهوة.'));
      expect(find.text('اسأل عن مكان القهوة.'), findsOneWidget);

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

  testWidgets('The own page starts with the drawing and the first post', (
    t,
  ) async {
    await _start(t, posts: const []);
    await _tap(t, key('nav-portrait67'));
    expect(t.widget<Text>(key('live-profile-name')).data, _me);
    expect(key('profile-design86'), findsOneWidget);
    expect(find.byType(PersonaAvatar).hitTestable(), findsNothing);
    await _tap(t, key('person91-write'));
    expect(find.byType(TextField), findsWidgets);
    await _finish(t);
  });
}
