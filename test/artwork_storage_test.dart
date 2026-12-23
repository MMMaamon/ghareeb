import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/post_intent.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _boardKey = 'ghareeb.demo.v2';
const _draftKey = 'ghareeb.drafts.v1.me';
const Draft _root = (
  body: 'أول يوم ليا في الشغل',
  topic: 'work',
  kind: 'story',
);
const Draft _reply = (
  body: 'أنا جرّبت نفس الفكرة',
  topic: 'work',
  kind: 'reply',
);

class _Connected implements CommunityRepository {
  final writes = <Json>[];

  @override
  bool get demo => false;

  @override
  Future<Json> load() async => {
    'me': {
      'id': 'me',
      'name': 'شخصية',
      'avatar': 1,
      'points': 0,
      'created_at': '2026-12-01T10:00:00Z',
    },
  };

  @override
  Future<void> mutate(String name, Json params) async {
    expect(name, 'gh_publish');
    writes.add(params);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final rejected = throwsA(
    isA<CommunityError>().having((e) => e.code, 'code', 'gh_invalid'),
  );
  late SharedPreferences prefs;
  late DemoRepository demo;

  DemoRepository reopen() =>
      DemoRepository(prefs, clock: () => DateTime.utc(2026, 12, 17, 12));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    demo = reopen();
    await demo.mutate('gh_join', {
      'p_alias': aliases[1],
      'p_avatar': 1,
      'p_birth': '1990-04-12',
    });
  });

  Future<ProviderContainer> session(CommunityRepository repo) async {
    final scope = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        localStoreProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(scope.dispose);
    await scope.read(communityProvider.future);
    return scope;
  }

  List<Json> savedPosts() {
    final board = jsonDecode(prefs.getString(_boardKey)!) as Json;
    return (board['posts'] as List<dynamic>).cast<Json>();
  }

  test('Only a literal true on a root enables artwork for decoded entries', () {
    final root = savedPosts().firstWhere((p) => p['id'] == 't0');
    final reply = savedPosts().firstWhere((p) => p['parent_id'] == 't0');
    expect(Entry.fromJson({...root, 'illustrated': true}).illustrated, isTrue);
    expect(
      Entry.fromJson({...reply, 'illustrated': true}).illustrated,
      isFalse,
    );
    for (final bad in <Object?>[null, false, 0, 1, 'true', <String>[]]) {
      expect(
        Entry.fromJson({...root, 'illustrated': bad}).illustrated,
        isFalse,
      );
    }
  });

  test(
    'Legacy fixture artwork is presentation only and obeys blocking',
    () async {
      final before = prefs.getString(_boardKey);
      final visible = Community.fromJson(await demo.load());
      final art = visible.entries['t0']!;
      expect(art.illustrated, isTrue);
      expect(
        visible.replies['t0']!.every((reply) => !reply.illustrated),
        isTrue,
      );
      expect(prefs.getString(_boardKey), before);
      await demo.mutate('gh_block', {
        'p_member': art.authorId,
        'p_blocked': true,
      });
      final blocked = Community.fromJson(await reopen().load());
      expect(blocked.entries.containsKey(art.id), isFalse);
      expect(blocked.replies.containsKey(art.id), isFalse);
      expect(
        savedPosts()
            .firstWhere((p) => p['id'] == art.id)
            .containsKey('illustrated'),
        isFalse,
      );
    },
  );

  test(
    'Artwork survives a local restart without reaching plain posts or replies',
    () async {
      final scope = await session(demo);
      final controller = scope.read(communityProvider.notifier);
      await controller.publish(
        _root.topic,
        _root.kind,
        _root.body,
        illustrated: true,
      );
      await controller.publish('life', 'ask', 'إيه أخباركم النهارده؟');
      await controller.publish('work', 'reply', _reply.body, parent: 't0');
      await prefs.reload();
      final board = Community.fromJson(await reopen().load());
      final own = board.entries.values.where((e) => e.authorId == board.me!.id);
      expect(own, hasLength(3));
      expect(own.where((e) => e.illustrated).single.body, _root.body);
      final stored = savedPosts().where((p) => p.containsKey('illustrated'));
      expect(stored.single['body'], _root.body);
      expect(stored.single['illustrated'], isTrue);
    },
  );

  test(
    'Invalid artwork arguments cannot commit even through direct demo mutations',
    () async {
      final before = prefs.getString(_boardKey);
      for (final args in <Json>[
        {'p_illustrated': 'true'},
        {'p_illustrated': 1},
        {'p_illustrated': true, 'p_kind': 'reply', 'p_parent': 't0'},
        {'p_illustrated': true, 'p_parent': 't0'},
      ]) {
        await expectLater(
          demo.mutate('gh_publish', {
            'p_body': _root.body,
            'p_kind': _root.kind,
            'p_topic': _root.topic,
            ...args,
          }),
          rejected,
        );
      }
      final scope = await session(demo);
      await expectLater(
        scope
            .read(communityProvider.notifier)
            .publish(
              'work',
              'reply',
              _reply.body,
              parent: 't0',
              illustrated: true,
            ),
        rejected,
      );
      expect(prefs.getString(_boardKey), before);
    },
  );

  test(
    'Malformed and misplaced stored flags cannot enable draft artwork',
    () async {
      await prefs.setString(
        _draftKey,
        jsonEncode([
          {
            'body': _root.body,
            'topic': _root.topic,
            'kind': _root.kind,
            'parent': null,
            'illustrated': 'true',
          },
          {
            'body': _reply.body,
            'topic': _reply.topic,
            'kind': _reply.kind,
            'parent': 't0',
            'illustrated': true,
          },
        ]),
      );
      final scope = await session(demo);
      expect(scope.read(draftsProvider), {null: _root, 't0': _reply});
      final drafts = scope.read(draftsProvider.notifier);
      expect(drafts.rootIllustrated, isFalse);
      await drafts.save('t1', _reply);
      expect(prefs.getString(_draftKey), isNot(contains('illustrated')));
      expect(drafts.rootIllustrated, isFalse);
    },
  );

  test(
    'Editing other replies preserves the root artwork and its independent intent',
    () async {
      final scope = await session(demo);
      final drafts = scope.read(draftsProvider.notifier);
      final intent = scope.read(communityProvider).requireValue.postIntents
          ? PostIntent.listen
          : null;
      await drafts.save(null, _root, illustrated: true, intent: intent);
      await drafts.save('t0', _reply);
      await drafts.save('t1', _reply);
      await drafts.remove('t0');
      await expectLater(drafts.save('t1', _reply, illustrated: true), rejected);
      await prefs.reload();
      final rows = (jsonDecode(prefs.getString(_draftKey)!) as List<dynamic>)
          .cast<Json>();
      expect(
        rows.where((r) => r.containsKey('illustrated')).single['parent'],
        isNull,
      );
      final restored = await session(reopen());
      expect(restored.read(draftsProvider), {null: _root, 't1': _reply});
      final loaded = restored.read(draftsProvider.notifier);
      expect(loaded.rootIllustrated, isTrue);
      expect(loaded.rootIntent, intent);
      await loaded.save(null, _root);
      expect(loaded.rootIllustrated, isFalse);
      await loaded.save(null, _root, illustrated: true);
      await loaded.remove(null);
      expect(loaded.rootIllustrated, isFalse);
      expect(restored.read(draftsProvider), {'t1': _reply});
      expect(prefs.getString(_draftKey), isNot(contains('illustrated')));
      await loaded.save(null, _root, illustrated: true);
      await loaded.clear();
      expect(loaded.rootIllustrated, isFalse);
      expect(prefs.containsKey(_draftKey), isFalse);
    },
  );

  test(
    'Connected accounts ignore stale artwork and never transmit the demo flag',
    () async {
      final local = await session(demo);
      await local
          .read(draftsProvider.notifier)
          .save(null, _root, illustrated: true);
      final connected = _Connected();
      final scope = await session(connected);
      final drafts = scope.read(draftsProvider.notifier);
      expect(drafts.rootIllustrated, isFalse);
      await expectLater(drafts.save(null, _root, illustrated: true), rejected);
      final controller = scope.read(communityProvider.notifier);
      await expectLater(
        controller.publish('work', 'story', _root.body, illustrated: true),
        rejected,
      );
      expect(connected.writes, isEmpty);
      await controller.publish('work', 'story', _root.body);
      expect(connected.writes.single.containsKey('p_illustrated'), isFalse);
      expect(connected.writes.single['p_body'], _root.body);
    },
  );
}
