import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

const _writer = 'سحاب 630315';
const _host = 'وتر 580741';
const _other = 'مدار 270381';

Map<String, Object> _member(String id, String name, int avatar) => {
  'id': id,
  'name': name,
  'avatar': avatar,
  'created_at': '2026-03-01T07:00:00Z',
  'points': 0,
};

Map<String, Object> _entry(
  String id,
  String author,
  int minute,
  String body, {
  String? root,
  String? target,
  String? style,
}) => {
  'id': id,
  'author_id': author,
  'kind': root == null ? 'story' : 'reply',
  'topic': (root ?? id) == 'team' ? 'work' : 'relations',
  'body': body,
  'created_at': DateTime.utc(2026, 12, 19, 12, minute).toIso8601String(),
  if (root != null) 'parent_id': root,
  if (target != null) 'reply_to': target,
  if (style != null) 'intent': style,
  'helpful': 0,
  'voted': false,
};

const _initial = 'اعتذرت لزميلي عن إني اتكلمت مكانه في الاجتماع.';
const _check = 'يعني كنت عايز تسهّل عليه الكلام قدام الناس؟';
const _answer = 'كنت مستعجل ومفهمتش إنه عايز يكمل بنفسه.';
const _nested = 'بتلخبط لما الكل يعرض حل وأنا لسه بحكي.';
const _listen = 'قصدك محتاج حد يسمعك الأول ويسيبلك وقتك؟';
const _confirm = 'بالضبط، وأقول بنفسي إمتى أبقى محتاج رأي.';
const _unanswered = 'هو كان متضايق من طريقتك في الكلام؟';
const _notAnAnswer = 'ممكن نتكلم عن تفاصيل الاجتماع؟';
const _ordinary = 'ليه اتكلمت مكانه من غير ما تسأله؟';
const _ordinaryReply = 'حسيت إني أقدر أساعده من غير ما أستأذنه.';

class _Examples {
  bool hideCheck = false;
  bool hideTarget = false;
  bool hidePeer = false;
  bool hideWriter = false;
  bool asWriter = false;
  bool onlyIncoming = false;
  bool includeOrdinary = false;
  bool answered = true;
  bool confirmed = true;

  Future<http.Response> handle(http.Request request) async {
    expect(request.url.path, '/api/community');
    expect(request.method, 'GET');
    final host = _member('host', _host, 6);
    final author = _member('writer', _writer, 7);
    final other = _member('other', _other, 3);
    final data = {
      'signedIn': true,
      'post_intents': true,
      'me': asWriter ? author : _member('reader', 'ورق 150832', 1),
      'members': [if (!asWriter) author, host, other],
      'blocked': [if (hidePeer) other, if (hideWriter) author],
      'posts': [
        _entry('plan', 'writer', 10, _initial),
        _entry(
          'incoming',
          'host',
          14,
          _unanswered,
          root: 'plan',
          style: 'echoCheck',
        ),
        if (!onlyIncoming) ...[
          if (!hideCheck)
            _entry(
              'prompt',
              'other',
              11,
              _check,
              root: 'plan',
              style: 'echoCheck',
            ),
          if (answered)
            _entry(
              'answer',
              'writer',
              12,
              _answer,
              root: 'plan',
              target: 'prompt',
              style: 'echoClarify',
            ),
          _entry(
            'ordinary',
            'writer',
            15,
            _notAnAnswer,
            root: 'plan',
            target: 'incoming',
          ),
          _entry('team', 'host', 1, 'محتاج أسمع تجاربكم في المواقف دي.'),
          if (!hideTarget) _entry('nested', 'other', 2, _nested, root: 'team'),
          _entry(
            'listen',
            'writer',
            3,
            _listen,
            root: 'team',
            target: 'nested',
            style: 'echoCheck',
          ),
          if (confirmed)
            _entry(
              'confirmation',
              'other',
              20,
              _confirm,
              root: 'team',
              target: 'listen',
              style: 'echoConfirm',
            ),
        ],
        if (includeOrdinary) ...[
          _entry('ask', 'host', 16, _ordinary, root: 'plan', style: 'ask'),
          _entry(
            'regular',
            'writer',
            17,
            _ordinaryReply,
            root: 'plan',
            target: 'ask',
          ),
        ],
      ],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  }
}

Future<_Examples> _launch(
  WidgetTester t,
  Size size,
  double scale,
  bool dark, {
  bool self = false,
  _Examples? example,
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
      for (var index = 0; index < 8; index++) {
        if (!context.mounted) return;
        await precacheImage(
          AssetImage(PersonaAvatar.characterAsset(index)),
          context,
        );
      }
    });
  }
  SharedPreferences.setMockInitialValues(nameless91);
  final prefs = await SharedPreferences.getInstance();
  final api = (example ?? _Examples())..asWriter = self;
  final client = MockClient(api.handle);
  addTearDown(client.close);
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
  if (self) {
    await _press(t, 'live-tab-4');
    await _press(t, 'live-my-portrait');
  } else {
    await _press(t, 'live-open-plan');
    await _press(t, 'live-thread-speaker-plan');
  }
  return api;
}

Future<void> _press(WidgetTester t, String name) async {
  final target = key(name);
  if (target.evaluate().isEmpty) {
    final page = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    await t.scrollUntilVisible(target, 200, scrollable: page);
    await t.pumpAndSettle();
  }
  if (target.hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: name);
  await t.tap(target);
  await t.pumpAndSettle();
}

void _masked() {
  for (final name in [_writer, _host, _other]) {
    expect(find.textContaining(name), findsNothing);
  }
  expect(find.byType(PersonaAvatar), findsNothing);
  expect(key('live-profile-invite'), findsNothing);
  expect(find.textContaining(_notAnAnswer), findsNothing);
  expect(find.textContaining(_unanswered), findsNothing);
}

Finder _exchange(String check) => key('live-profile-understanding-$check');

Future<void> _refresh(WidgetTester t) async {
  await t.pump(const Duration(seconds: 13));
  await t.pumpAndSettle();
}

const _wide = Size(900, 2600);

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

    testWidgets('Read a clarification without showing aliases at $variant', (
      t,
    ) async {
      await _launch(t, size, scale, dark);
      expect(
        t.widget<ChoiceChip>(key('live-profile-dialogue')).selected,
        isTrue,
      );
      expect(key('live-profile-scope-check'), findsOneWidget);
      await _press(t, 'live-profile-scope-answer');
      expect(_exchange('prompt'), findsOneWidget);
      expect(_exchange('listen'), findsNothing);
      expect(_exchange('incoming'), findsNothing);
      expect(key('live-impact-answer'), findsOneWidget);
      expect(key('live-impact-prompt'), findsNothing);
      for (final line in [_initial, _check, _answer]) {
        expect(find.textContaining(line), findsOneWidget);
      }
      _masked();
      if (captureReview) {
        if (size.width < 500) {
          await Scrollable.ensureVisible(
            t.element(_exchange('prompt')),
            alignment: size.width == 320 ? .6 : .55,
          );
          await t.pumpAndSettle();
        }
        await saveReview(t, 'live-understanding-profile-$variant');
      }
      await _press(t, 'live-understanding-answer-prompt');
      expect(key('live-thread-speaker-answer').hitTestable(), findsOneWidget);
      for (final name in [_host, _writer, _other]) {
        expect(find.textContaining(name), findsNothing);
      }
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'Sort and react by the member’s own words, not by a late confirmation',
    (t) async {
      await _launch(t, _wide, 1, false);
      expect(
        t.getTopLeft(_exchange('prompt')).dy,
        lessThan(t.getTopLeft(_exchange('listen')).dy),
      );
      _masked();
      await _press(t, 'live-profile-scope-check');
      for (final line in [_nested, _listen, _confirm]) {
        expect(find.textContaining(line), findsOneWidget);
      }
      expect(_exchange('prompt'), findsNothing);
      expect(_exchange('incoming'), findsNothing);
      expect(key('live-impact-listen'), findsOneWidget);
      expect(key('live-save-listen'), findsOneWidget);
      expect(key('live-reply-listen'), findsOneWidget);
      expect(key('live-impact-confirmation'), findsNothing);
      _masked();
      await _press(t, 'live-understanding-target-listen');
      expect(key('live-thread-speaker-nested').hitTestable(), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Asking about someone does not cause a public queue on their profile',
    (t) async {
      await _launch(
        t,
        _wide,
        1,
        false,
        example: _Examples()..onlyIncoming = true,
      );
      expect(key('live-profile-dialogue'), findsNothing);
      expect(_exchange('incoming'), findsNothing);
      expect(find.textContaining(_initial), findsOneWidget);
      _masked();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A withdrawn answer cannot fall back to an ordinary response or another check',
    (t) async {
      final api = await _launch(t, _wide, 1, false);
      await _press(t, 'live-profile-scope-answer');
      api.answered = false;
      await _refresh(t);
      for (final id in ['prompt', 'listen', 'incoming']) {
        expect(_exchange(id), findsNothing);
      }
      expect(find.textContaining(_answer), findsNothing);
      expect(find.text('مفيش حوار كامل متاح دلوقتي.'), findsOneWidget);
      _masked();
      await _press(t, 'live-profile-scope-all');
      expect(_exchange('listen'), findsOneWidget);
      expect(key('live-profile-scope-answer'), findsNothing);
      api.hideTarget = true;
      await _refresh(t);
      expect(_exchange('listen'), findsNothing);
      expect(find.textContaining(_listen), findsNothing);
      expect(find.textContaining(_confirm), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Removing the check or blocking the peer hides linked context on refresh',
    (t) async {
      final api = await _launch(t, _wide, 1, false);
      api.hideCheck = true;
      await _refresh(t);
      expect(_exchange('prompt'), findsNothing);
      expect(_exchange('listen'), findsOneWidget);
      expect(find.textContaining(_answer), findsNothing);
      api.hidePeer = true;
      await _refresh(t);
      expect(_exchange('listen'), findsNothing);
      expect(find.textContaining(_confirm), findsNothing);
      _masked();
      api.hideWriter = true;
      await _refresh(t);
      expect(find.text('المشاركات دي مبقتش متاحة.'), findsOneWidget);
      api.hideWriter = false;
      await _refresh(t);
      expect(find.text('المشاركات دي مبقتش متاحة.'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Revealing one speaker never reveals the peer or the opened discussion',
    (t) async {
      await _launch(t, _wide, 1, false);
      await _press(t, 'live-profile-reveal');
      expect(find.text(_writer), findsOneWidget);
      for (final name in [_host, _other]) {
        expect(find.textContaining(name), findsNothing);
      }
      await _press(t, 'live-understanding-check-listen');
      expect(key('live-thread-speaker-listen').hitTestable(), findsOneWidget);
      for (final name in [_host, _writer, _other]) {
        expect(find.textContaining(name), findsNothing);
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Own profile keeps listening and explaining separate from ordinary exchanges',
    (t) async {
      await _launch(
        t,
        _wide,
        1,
        false,
        self: true,
        example: _Examples()..includeOrdinary = true,
      );
      expect(key('live-profile-invite'), findsOneWidget);
      expect(key('live-profile-dialogue-regular'), findsOneWidget);
      expect(_exchange('listen'), findsOneWidget);
      expect(_exchange('prompt'), findsOneWidget);
      expect(_exchange('incoming'), findsNothing);
      await _press(t, 'live-profile-scope-ask');
      expect(key('live-profile-dialogue-regular'), findsOneWidget);
      expect(find.textContaining(_ordinaryReply), findsOneWidget);
      expect(_exchange('listen'), findsNothing);
      expect(_exchange('prompt'), findsNothing);
      await _press(t, 'live-profile-scope-answer');
      expect(key('live-profile-dialogue-regular'), findsNothing);
      expect(_exchange('prompt'), findsOneWidget);
      expect(_exchange('incoming'), findsNothing);
      expect(find.textContaining(_other), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A check the member wrote stays visible when a peer withdraws confirmation',
    (t) async {
      final api = await _launch(t, _wide, 1, false);
      await _press(t, 'live-profile-scope-check');
      api.confirmed = false;
      await _refresh(t);
      expect(_exchange('listen'), findsOneWidget);
      expect(find.textContaining(_listen), findsOneWidget);
      expect(find.textContaining(_confirm), findsNothing);
      expect(key('live-understanding-answer-listen'), findsNothing);
      expect(key('live-impact-listen'), findsOneWidget);
      _masked();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A detached reply retains its own text without a misleading clarification badge',
    (t) async {
      final api = await _launch(t, _wide, 1, false);
      await _press(t, 'live-profile-replies');
      expect(key('live-profile-understanding-label-answer'), findsOneWidget);
      expect(key('live-profile-understanding-label-listen'), findsOneWidget);
      api.hideCheck = true;
      await _refresh(t);
      expect(key('live-profile-understanding-label-answer'), findsNothing);
      expect(key('live-profile-line-answer'), findsOneWidget);
      expect(find.textContaining(_check), findsNothing);
      expect(key('live-profile-understanding-label-listen'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
