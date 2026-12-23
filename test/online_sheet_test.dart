import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/privacy/session_mode.dart';
import 'package:ghareeb/translation/online.dart';
import 'package:ghareeb/translation/phrases.dart';
import 'package:ghareeb/translation/sheet.dart';
import 'package:http/http.dart' as http;

import 'widget_helpers.dart' show key, press;

const _input = 'The violet bicycle waits near the old bridge.';
const _output = 'تنتظر الدراجة البنفسجية بالقرب من الجسر القديم.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(PhraseBook.load);

  final calls = <Uri>[];
  http.Response translated() => http.Response.bytes(
    utf8.encode(
      jsonEncode({
        'responseStatus': 200,
        'responseData': {'translatedText': _output},
      }),
    ),
    200,
  );

  Future<void> mount(
    WidgetTester t, {
    String? text,
    bool temporary = false,
    bool localOnly = false,
    bool draft = false,
    bool conversation = false,
    Future<http.Response> Function()? reply,
  }) async {
    calls.clear();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 740);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          temporarySessionProvider.overrideWithValue(temporary),
          onlineFactoryProvider.overrideWithValue(
            () => OnlineRequest(
              get: (url) async {
                calls.add(url);
                return reply == null ? translated() : await reply();
              },
              dispose: () {},
            ),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: TranslationSheet(
              content: text,
              example: false,
              initialTarget: AppLanguage.arabic,
              localOnly: localOnly,
              draft: draft,
              conversation: conversation,
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> typeAndRun(WidgetTester t, String text) async {
    await t.enterText(key('translation-input'), text);
    await t.pumpAndSettle();
    await press(t, key('translation-run'));
  }

  testWidgets('editor asks for each new text and handles UTF-8 in place', (
    t,
  ) async {
    await mount(t);
    await typeAndRun(t, _input);
    expect(calls, isEmpty);
    expect(key('online-session'), findsNothing);
    expect(key('translate-external'), findsNothing);
    await press(t, key('online-submit'));
    expect(calls, [
      Uri.https('api.mymemory.translated.net', '/get', {
        'q': _input,
        'langpair': 'en|ar',
      }),
    ]);
    expect(find.text('ترجمة عبر MyMemory'), findsOneWidget);
    expect(find.text(_output), findsOneWidget);
    await typeAndRun(t, 'The bicycle has a second basket.');
    expect(key('online-submit'), findsOneWidget);
    expect(find.text(_output), findsNothing);
    expect(calls, hasLength(1));
    await typeAndRun(t, 'Hello');
    expect(key('online-submit'), findsNothing);
    expect(key('translation-text'), findsOneWidget);
    expect(calls, hasLength(1));
  });

  testWidgets('reader only sends on confirmation, always retains original', (
    t,
  ) async {
    await mount(t, text: _input);
    expect(calls, isEmpty);
    expect(find.text(_input), findsOneWidget);
    await press(t, key('online-submit'));
    expect(find.text(_output), findsOneWidget);
    await press(t, key('translation-toggle'));
    expect(find.text(_input), findsOneWidget);
    expect(calls, hasLength(1));
  });

  testWidgets('quota failures keep text and never send an automatic retry', (
    t,
  ) async {
    await mount(t, text: _input, reply: () async => http.Response('', 429));
    await press(t, key('online-submit'));
    expect(
      find.text('وصلنا للحد المؤقت للترجمة. جرّب لاحقًا.'),
      findsOneWidget,
    );
    expect(find.text(_input), findsOneWidget);
    expect(key('online-submit'), findsOneWidget);
    expect(calls, hasLength(1));
  });

  testWidgets('editing during a request discards its late response', (t) async {
    final answer = Completer<http.Response>();
    await mount(t, reply: () => answer.future);
    await typeAndRun(t, _input);
    final submit = key('online-submit');
    await t.ensureVisible(submit);
    await t.pumpAndSettle();
    await t.tap(submit);
    await t.pump();
    expect(calls, hasLength(1));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await t.enterText(key('translation-input'), 'A new message');
    answer.complete(translated());
    await t.pumpAndSettle();
    expect(find.text(_output), findsNothing);
    expect(key('translation-run'), findsOneWidget);
    expect(calls, hasLength(1));
  });

  for (final mode in ['guest', 'private', 'draft', 'conversation']) {
    testWidgets('online option stays hidden in $mode mode', (t) async {
      await mount(
        t,
        text: _input,
        temporary: mode == 'guest',
        localOnly: mode == 'private' || mode == 'draft',
        draft: mode == 'draft',
        conversation: mode == 'conversation',
      );
      expect(key('translation-notice'), findsOneWidget);
      expect(key('online-submit'), findsNothing);
      expect(key('translate-external'), findsNothing);
      expect(calls, isEmpty);
    });
  }
}
