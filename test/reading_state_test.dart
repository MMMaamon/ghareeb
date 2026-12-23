import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/reading_state.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/translation/engine.dart';
import 'package:ghareeb/translation/phrases.dart';
import 'package:ghareeb/translation/platform.dart';

class _Board implements CommunityRepository {
  @override
  bool get demo => false;
  String body = 'نص للنقاش خارج قاموس العبارات';
  bool visible = true;
  @override
  Future<Json> load() async => {
    'me': {
      'id': 'member',
      'name': 'قارئ',
      'avatar': 2,
      'points': 0,
      'created_at': '2026-01-01',
    },
    'posts': [
      if (visible)
        {
          'id': 'post',
          'author_id': 'member',
          'topic': 'work',
          'kind': 'ask',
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
  final pending = Completer<String>();
  final calls = <String>[];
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
    calls.add(text);
    return pending.future;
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
  final selected = readingEntryProvider((
    id: 'post',
    target: AppLanguage.english,
  ));
  setUp(() async {
    board = _Board();
    devices = [];
    scope = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(board),
        readingTranslatorFactoryProvider.overrideWithValue(() {
          final device = _Device();
          devices.add(device);
          return device;
        }),
      ],
    );
    addTearDown(scope.dispose);
    await scope.read(communityProvider.future);
  });

  test(
    'Two views share work, an unrelated refresh does not retranslate, and removal cancels',
    () async {
      final a = scope.listen(selected, (_, _) {});
      final b = scope.listen(selected, (_, _) {});
      await scope.pump();
      await scope.read(communityProvider.notifier).refresh();
      await scope.pump();
      expect(devices.single.calls, [board.body]);
      a.close();
      await scope.pump();
      expect(devices.single.closed, 0);
      board.visible = false;
      await scope.read(communityProvider.notifier).refresh();
      await scope.pump();
      expect(devices.single.closed, 1);
      expect(await scope.read(selected.future), isNull);
      devices.single.pending.complete('late');
      await scope.pump();
      expect(b.read().asData?.value, isNull);
    },
  );

  test(
    'An edit invalidates late results, and known phrases stay local',
    () async {
      final current = scope.listen(selected, (_, _) {});
      await scope.pump();
      final earlier = devices.single;
      board.body = 'مرحبا';
      await scope.read(communityProvider.notifier).refresh();
      await scope.pump();
      expect((await scope.read(selected.future))?.text, 'Hello');
      earlier.pending.complete('stale translation');
      await scope.pump();
      expect(current.read().requireValue?.text, 'Hello');
      expect(devices.last.calls, isEmpty);
      expect(earlier.closed, 1);
      expect(
        scope.read(communityProvider).requireValue.entries['post']!.body,
        'مرحبا',
      );
    },
  );
  test('The last reader leaving releases an unfinished model', () async {
    final listener = scope.listen(selected, (_, _) {});
    await scope.pump();
    listener.close();
    await scope.pump();
    expect(devices.single.closed, 1);
    devices.single.pending.complete('unused');
    await scope.pump();
    expect(scope.exists(selected), isFalse);
  });
}
