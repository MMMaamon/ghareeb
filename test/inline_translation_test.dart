import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/inline_translation.dart';
import 'package:ghareeb/community/reading_body.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/translation/engine.dart';
import 'package:ghareeb/translation/phrases.dart';
import 'package:ghareeb/translation/platform.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart' show key;

class _Board implements CommunityRepository {
  String body = 'نص للنقاش خارج قاموس العبارات';
  @override
  bool get demo => false;
  @override
  Future<Json> load() async => {
    'me': {
      'id': 'reader',
      'name': 'قارئ',
      'avatar': 1,
      'points': 0,
      'created_at': '2026-01-01',
    },
    'posts': [
      {
        'id': 'item',
        'author_id': 'reader',
        'kind': 'ask',
        'topic': 'work',
        'body': body,
        'created_at': '2026-01-01',
        'helpful': 0,
        'voted': false,
      },
    ],
  };
  @override
  Future<void> mutate(String name, Json params) async =>
      fail('Unexpected write');
}

class _Device implements DeviceTranslator {
  final result = Completer<String>();
  final calls = <(String, String, String)>[];
  int closed = 0;
  @override
  bool get supported => true;
  @override
  Future<String?> detect(String text) async => null;
  @override
  Future<String> translate({
    required String text,
    required String source,
    required String target,
  }) {
    calls.add((text, source, target));
    return result.future;
  }

  @override
  void dispose() => closed++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await PhraseBook.load();
  });

  late _Board board;
  late List<_Device> devices;
  late ProviderContainer scope;
  final toggle = key('reading-toggle-item');

  Future<void> mount(WidgetTester t) async {
    board = _Board();
    devices = [];
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    scope = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(board),
        localStoreProvider.overrideWithValue(store),
        translatorFactoryProvider.overrideWithValue(() {
          final device = _Device();
          devices.add(device);
          return device;
        }),
      ],
    );
    addTearDown(scope.dispose);
    await scope.read(communityProvider.future);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (_, ref, _) {
                final entry = ref
                    .watch(communityProvider)
                    .requireValue
                    .entries['item']!;
                return ReadingBody(
                  entry: entry,
                  builder: (value, expanded) =>
                      Text(value, maxLines: expanded ? null : 3),
                );
              },
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(devices, isEmpty);
    expect(t.widget<Text>(find.text(board.body)).maxLines, 3);
    await t.tap(toggle);
    await t.pump();
    expect(devices.single.calls, [(board.body, 'ar', 'en')]);
  }

  testWidgets('One tap expands authored text and toggling reuses the result', (
    t,
  ) async {
    await mount(t);
    devices.single.result.complete('Translated post');
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.text('Translated post')).maxLines, isNull);
    expect(devices.single.closed, 1);
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.text(board.body)).maxLines, isNull);
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(find.text('Translated post'), findsOneWidget);
    expect(devices, hasLength(1));
    expect(scope.read(localStoreProvider).getKeys(), isEmpty);
  });

  testWidgets('Cancel leaves the original and discards late output', (t) async {
    await mount(t);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(devices.single.closed, 1);
    devices.single.result.complete('Late result');
    await t.pumpAndSettle();
    expect(find.text('Late result'), findsNothing);
    expect(find.text(board.body), findsOneWidget);
    expect(key('reading-target-item'), findsNothing);
  });

  testWidgets(
    'Editing the same ID prevents an old result replacing the new text',
    (t) async {
      await mount(t);
      board.body = 'النص بعد تعديل المنشور';
      await scope.read(communityProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(devices.single.closed, 1);
      devices.single.result.complete('Outdated post');
      await t.pumpAndSettle();
      expect(find.text(board.body), findsOneWidget);
      expect(find.text('Outdated post'), findsNothing);
      expect(devices, hasLength(1));
    },
  );

  testWidgets(
    'Unavailable pair keeps text and lets the reader retry in another language inline',
    (t) async {
      await mount(t);
      devices.single.result.completeError(DeviceTranslationIssue.unsupported);
      await t.pumpAndSettle();
      expect(find.text(board.body), findsOneWidget);
      expect(
        t.widget<InlineTranslation>(find.byType(InlineTranslation)).mode,
        InlineMode.unavailable,
      );
      await t.tap(key('reading-target-item'));
      await t.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(key('reading-all-item'), findsNothing);
      await t.tap(key('reading-choice-item-fr'));
      await t.pump();
      expect(devices.last.calls, [(board.body, 'ar', 'fr')]);
      devices.last.result.complete('Texte traduit');
      await t.pumpAndSettle();
      expect(find.text('Texte traduit'), findsOneWidget);
      expect(key('reading-choice-item-fr'), findsNothing);
      expect(scope.read(localStoreProvider).getKeys(), isEmpty);
    },
  );
}
