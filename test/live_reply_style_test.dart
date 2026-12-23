import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/post_intent.dart';
import 'package:ghareeb/data/reply_style.dart';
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
const _words =
    'كنت هقول له يتكلم بنفسه، بس طالما اتفقتوا سوا فأنت احترمت اختياره.';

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
            'me': _member('viewer', 1),
            'members': [_member('writer', 2)],
            'posts': [_root],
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
  await _tap(t, 'live-reply-meeting');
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  test(
    'Styles apply only to replies and remain separate from root requests',
    () {
      final reply = {
        ..._root,
        'id': 'turn',
        'parent_id': 'meeting',
        'kind': 'reply',
      };
      for (final style in ReplyStyle.values) {
        final row = Entry.fromJson({
          ...reply,
          'intent': style.name,
        }, allowIntent: true);
        expect(row.replyStyle, style);
        expect(row.intent, isNull);
        expect(
          Entry.fromJson({
            ..._root,
            'intent': style.name,
          }, allowIntent: true).replyStyle,
          isNull,
        );
      }
      for (final raw in [null, 'futureValue', 3, PostIntent.listen.name]) {
        final row = Entry.fromJson({
          ...reply,
          'intent': raw,
        }, allowIntent: true);
        expect(row.replyStyle, isNull);
        expect(row.intent, isNull);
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
      'Review a change of mind without adding prompt text at $variant',
      (t) async {
        final writes = await _open(t, size, scale, dark);
        await _tap(t, 'live-reply-style-ask');
        expect(find.text(ReplyStyle.ask.prompt), findsOneWidget);
        await _tap(t, 'live-reply-style-rethink');
        expect(find.text(ReplyStyle.ask.prompt), findsNothing);
        expect(find.text(ReplyStyle.rethink.prompt), findsOneWidget);
        final field = key('live-body');
        await t.ensureVisible(field);
        await t.pumpAndSettle();
        await t.enterText(field, _words);
        await t.pumpAndSettle();
        await saveReview(t, 'live-reply-style-$variant');
        await _tap(t, 'live-review');
        expect(
          t.widget<Text>(key('live-preview-style')).data,
          ReplyStyle.rethink.label,
        );
        expect(t.widget<Text>(key('live-preview-text')).data, _words);
        expect(find.text(ReplyStyle.rethink.prompt), findsNothing);
        expect(writes, isEmpty);
        await _tap(t, 'live-publish');
        expect(writes.single['intent'], 'rethink');
        expect(writes.single['body'], _words);
        expect(writes.single['parent'], 'meeting');
        expect(writes.single['kind'], 'reply');
        await _tap(t, 'live-reply-meeting');
        expect(find.text(ReplyStyle.rethink.prompt), findsNothing);
        expect(t.widget<TextField>(key('live-body')).controller!.text, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('A label alone never posts and can be removed during review', (
    t,
  ) async {
    final writes = await _open(t, const Size(320, 640), 2, false);
    await _tap(t, 'live-reply-style-disagree');
    await _tap(t, 'live-review');
    expect(key('live-publish'), findsNothing);
    await t.ensureVisible(key('live-body'));
    await t.pumpAndSettle();
    await t.enterText(key('live-body'), _words);
    await t.pumpAndSettle();
    await _tap(t, 'live-review');
    await _tap(t, 'live-edit');
    await _tap(t, 'live-reply-style-disagree');
    expect(find.text(ReplyStyle.disagree.prompt), findsNothing);
    await _tap(t, 'live-review');
    expect(key('live-preview-style'), findsNothing);
    await _tap(t, 'live-publish');
    expect(writes.single.containsKey('intent'), isFalse);
    expect(writes.single['body'], _words);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Retries keep the same ID until the writer changes the style', (
    t,
  ) async {
    final writes = await _open(
      t,
      const Size(390, 844),
      1,
      false,
      failedWrites: 2,
    );
    await _tap(t, 'live-reply-style-support');
    await t.ensureVisible(key('live-body'));
    await t.pumpAndSettle();
    await t.enterText(key('live-body'), _words);
    await t.pumpAndSettle();
    await _tap(t, 'live-review');
    await _tap(t, 'live-publish');
    await _tap(t, 'live-publish');
    expect(writes, hasLength(2));
    expect(writes[0], writes[1]);
    expect(writes.first['intent'], 'support');
    await _tap(t, 'live-edit');
    await _tap(t, 'live-reply-style-rethink');
    await _tap(t, 'live-review');
    await _tap(t, 'live-publish');
    expect(writes, hasLength(3));
    expect(writes.last['id'], isNot(writes.first['id']));
    expect(writes.last['intent'], 'rethink');
    expect(writes.last['body'], _words);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
