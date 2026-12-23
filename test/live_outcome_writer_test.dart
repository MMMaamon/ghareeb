import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/outcome.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

const _root = <String, dynamic>{
  'id': 'meeting',
  'author_id': 'writer',
  'kind': 'ask',
  'body':
      'اتفقت مع زميلي أتكلم مكانه في الاجتماع. كان المفروض أشجّعه يتكلم بنفسه؟',
  'topic': 'work',
  'created_at': '2026-06-01T09:00:00Z',
  'voted': false,
  'helpful': 0,
};
final _suggestion = <String, dynamic>{
  ..._root,
  'id': 'suggestion',
  'parent_id': 'meeting',
  'author_id': 'peer',
  'kind': 'reply',
  'body': 'ممكن تسأله عايز يتكلم بنفسه ولا محتاج مساعدة؟',
  'created_at': '2026-06-01T12:00:00Z',
};
const _words =
    'اعتذرت له إني استعجلت واتكلمت مكانه. اتفقنا إنه يبدأ المرة الجاية وأنا أسانده لو احتاجني.';

Json _member(String id, int avatar) => {
  'id': id,
  'name': 'مدار 10203$avatar',
  'avatar': avatar,
  'created_at': '2026-05-22T12:00:00Z',
  'points': 0,
};

Future<List<Json>> _open(
  WidgetTester t,
  Size size,
  double scale,
  bool dark, {
  int failedWrites = 0,
  List<Json>? posts,
  bool linked = false,
  bool launch = true,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  t.platformDispatcher.platformBrightnessTestValue = dark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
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
  final writes = <Json>[];
  final client = MockClient((request) async {
    if (request.method == 'GET') {
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'signedIn': true,
            'me': _member('writer', 1),
            'members': [_member('peer', 2)],
            'posts': posts ?? [_root, if (linked) _suggestion],
            'post_intents': true,
          }),
        ),
        200,
      );
    }
    writes.add(jsonDecode(utf8.decode(request.bodyBytes)) as Json);
    if (writes.length <= failedWrites) {
      return http.Response('{"error":"gh_network"}', 503);
    }
    return http.Response('{"ok":true}', 200);
  });
  addTearDown(client.close);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(prefs),
        liveHttpProvider.overrideWithValue(client),
      ],
      child: const RepaintBoundary(
        key: ValueKey('review-screen'),
        child: LiveNetwork(),
      ),
    ),
  );
  await t.pumpAndSettle();
  if (linked) await _tap(t, 'live-open-meeting');
  if (launch) {
    await _tap(t, linked ? 'live-update-suggestion' : 'live-update-meeting');
  }
  return writes;
}

Future<void> _tap(WidgetTester t, String name) async {
  final target = key(name);
  if (target.evaluate().isEmpty) {
    final vertical = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await t.scrollUntilVisible(target, 200, scrollable: vertical.first);
    await t.pumpAndSettle();
  }
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: name);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t) async {
  final field = key('live-body');
  await t.ensureVisible(field);
  await t.pumpAndSettle();
  await t.enterText(field, _words);
  await t.pumpAndSettle();
}

Future<void> _refresh(WidgetTester t) async {
  await ProviderScope.containerOf(
    t.element(find.byType(LiveNetwork)),
    listen: false,
  ).read(liveProvider.notifier).refresh();
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  test(
    'Only reply rows have outcomes, never a post intent or a reply style',
    () {
      for (final value in Outcome.values) {
        final row = Entry.fromJson({
          ..._suggestion,
          'author_id': 'writer',
          'intent': value.name,
        }, allowIntent: true);
        expect(row.outcome, value);
        expect(row.replyStyle, isNull);
        expect(row.intent, isNull);
        for (final other in [
          _root,
          {..._suggestion, 'kind': 'story'},
        ]) {
          expect(
            Entry.fromJson({
              ...other,
              'intent': value.name,
            }, allowIntent: true).outcome,
            isNull,
          );
        }
      }
      for (final raw in [null, 'future', 'rethink', 'listen', 12]) {
        expect(Entry.fromJson({..._suggestion, 'intent': raw}).outcome, isNull);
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
      'An author updates a situation in their own words at $variant',
      (t) async {
        final writes = await _open(t, size, scale, dark);
        expect(key('live-reply-style-support'), findsNothing);
        await _tap(t, 'live-outcome-changed');
        expect(find.text(Outcome.changed.prompt), findsOneWidget);
        await _tap(t, 'live-outcome-repaired');
        expect(find.text(Outcome.changed.prompt), findsNothing);
        expect(find.text(Outcome.repaired.prompt), findsOneWidget);
        expect(t.widget<TextField>(key('live-body')).controller!.text, isEmpty);
        await _type(t);
        await saveReview(t, 'live-outcome-write-$variant');
        await _tap(t, 'live-review');
        expect(
          t.widget<Text>(key('live-preview-outcome')).data,
          Outcome.repaired.label,
        );
        expect(t.widget<Text>(key('live-preview-text')).data, _words);
        expect(find.text(Outcome.repaired.prompt), findsNothing);
        expect(writes, isEmpty);
        await _tap(t, 'live-publish');
        expect(writes.single['intent'], 'repaired');
        expect(writes.single['body'], _words);
        expect(writes.single['parent'], 'meeting');
        expect(writes.single['kind'], 'reply');
        expect(writes.single.containsKey('replyTo'), isFalse);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('A label and personal text are both required', (t) async {
    final writes = await _open(t, const Size(320, 640), 2, false);
    await _tap(t, 'live-review');
    expect(key('live-publish'), findsNothing);
    await _tap(t, 'live-outcome-changed');
    await _tap(t, 'live-review');
    expect(key('live-publish'), findsNothing);
    await _type(t);
    await _tap(t, 'live-review');
    expect(key('live-publish'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(t.widget<TextField>(key('live-body')).controller!.text, _words);
    expect(find.text(Outcome.changed.prompt), findsOneWidget);
    expect(writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Keep only the linked ID on retry and change request ID on edit',
    (t) async {
      final writes = await _open(
        t,
        const Size(390, 844),
        1,
        false,
        linked: true,
        failedWrites: 2,
      );
      await _tap(t, 'live-outcome-tried');
      await _type(t);
      await _tap(t, 'live-review');
      await _tap(t, 'live-publish');
      await _tap(t, 'live-publish');
      expect(writes, hasLength(2));
      expect(writes[0], writes[1]);
      expect(writes.first['intent'], 'tried');
      expect(writes.first['replyTo'], 'suggestion');
      expect(writes.first['body'], _words);
      expect(jsonEncode(writes), isNot(contains(_suggestion['body'])));
      await _tap(t, 'live-edit');
      await _tap(t, 'live-outcome-changed');
      await _tap(t, 'live-review');
      await _tap(t, 'live-publish');
      expect(writes, hasLength(3));
      expect(writes.last['id'], isNot(writes.first['id']));
      expect(writes.last['intent'], 'changed');
      expect(writes.last['parent'], 'meeting');
      expect(writes.last['replyTo'], 'suggestion');
      expect(writes.last['body'], _words);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('A hidden reply permanently revokes its open preview', (t) async {
    final posts = <Json>[_root, _suggestion];
    final writes = await _open(
      t,
      const Size(390, 844),
      1,
      false,
      linked: true,
      posts: posts,
    );
    await _tap(t, 'live-outcome-tried');
    await _type(t);
    await _tap(t, 'live-review');
    expect(key('live-publish'), findsOneWidget);
    posts.removeLast();
    await _refresh(t);
    expect(key('live-publish'), findsNothing);
    expect(key('live-preview-text'), findsNothing);
    expect(find.text(_suggestion['body'] as String), findsNothing);
    posts.add(_suggestion);
    await _refresh(t);
    expect(key('live-publish'), findsNothing);
    expect(writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Other posts and the author’s own replies cannot be update targets',
    (t) async {
      await _open(
        t,
        const Size(1280, 900),
        1,
        false,
        linked: true,
        launch: false,
        posts: [
          _root,
          {..._suggestion, 'author_id': 'writer'},
          {..._root, 'id': 'other', 'author_id': 'peer'},
        ],
      );
      expect(key('live-update-suggestion'), findsNothing);
      expect(key('live-update-other'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
