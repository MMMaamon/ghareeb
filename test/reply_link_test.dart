import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'demo_test.dart' show fails, rows;

class _Remote implements CommunityRepository {
  @override
  bool get demo => false;

  Json? sent;

  @override
  Future<void> mutate(String name, Json params) async => sent = params;

  @override
  Future<Json> load() async => {};
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences store;
  late DemoRepository demo;
  const key = 'ghareeb.demo.v2';
  const text = 'هجرّب الاقتراح ده وأرجع أحكيلك.';
  const directed = {
    'p_parent': 't0',
    'p_kind': 'reply',
    'p_body': text,
    'p_topic': 'life',
    'p_reply_to': 't0-r0',
  };
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await SharedPreferences.getInstance();
    demo = DemoRepository(store);
    await demo.mutate('gh_join', {
      'p_alias': aliases.first,
      'p_avatar': 0,
      'p_birth': '1996-04-05',
    });
  });

  Future<CommunityController> controller(CommunityRepository repo) async {
    final scope = ProviderContainer(
      overrides: [repositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(scope.dispose);
    await scope.read(communityProvider.future);
    return scope.read(communityProvider.notifier);
  }

  test(
    'A direct reply stores only a sibling reference and the flat root',
    () async {
      final state = await controller(demo);
      await state.publish(
        'life',
        'reply',
        text,
        parent: 't0',
        replyTo: 't0-r2',
      );
      await store.reload();
      final raw = await DemoRepository(store).load();
      final board = Community.fromJson(raw);
      final own = board.replies['t0']!.singleWhere((e) => e.authorId == 'me');
      expect(own.replyTo, 't0-r2');
      expect(board.entries[own.replyTo]!.replyTo, 't0-r1');
      expect(own.topic, board.entries['t0']!.topic);
      expect(own.body, text);
      final saved = rows(jsonDecode(store.getString(key)!) as Json).first;
      expect(saved['reply_to'], own.replyTo);
      expect(saved['parent_id'], 't0');
      expect(jsonEncode(saved), isNot(contains(board.entries['t0-r2']!.body)));
      expect(board.replies[own.replyTo], isNull);
    },
  );

  test(
    'Blocked source leaves no link, ID or copied message in the view',
    () async {
      await demo.mutate('gh_publish', directed);
      final visible = await demo.load();
      final source = Community.fromJson(visible).entries['t0-r0']!;
      await demo.mutate('gh_block', {
        'p_member': source.authorId,
        'p_blocked': true,
      });
      final raw = await demo.load();
      final hidden = Community.fromJson(raw);
      expect(jsonEncode(raw), isNot(contains(source.id)));
      expect(jsonEncode(raw), isNot(contains(source.body)));
      expect(rows(raw).first, isNot(contains('reply_to')));
      final own = hidden.entries[rows(raw).first['id']]!;
      expect(own.body, text);
      expect(own.replyTo, isNull);
      final stale = Community.fromJson({...visible, 'blocked': raw['blocked']});
      expect(stale.entries[own.id]!.replyTo, isNull);
      await expectLater(
        demo.mutate('gh_publish', directed),
        fails('gh_missing'),
      );
      await demo.mutate('gh_block', {
        'p_member': source.authorId,
        'p_blocked': false,
      });
      expect(await demo.load(), visible);
    },
  );

  test(
    'Roots, unrelated threads and unavailable sources cannot be targeted',
    () async {
      final before = store.getString(key);
      for (final target in ['t0', 't1-r0', 'none']) {
        await expectLater(
          demo.mutate('gh_publish', {...directed, 'p_reply_to': target}),
          fails('gh_missing'),
        );
      }
      await expectLater(
        demo.mutate('gh_publish', {
          ...directed,
          'p_kind': 'story',
          'p_parent': null,
        }),
        fails('gh_invalid'),
      );
      expect(store.getString(key), before);
    },
  );

  test(
    'A malformed stored reference cannot be opened or silently rewritten',
    () async {
      final initial = store.getString(key)!;
      for (final target in ['t0-r2', 't1-r0', 't0', 'none']) {
        final data = jsonDecode(initial) as Json;
        final post = rows(data).firstWhere((row) => row['id'] == 't0-r2');
        post['reply_to'] = target;
        final changed = jsonEncode(data);
        await store.setString(key, changed);
        await expectLater(demo.load(), fails('gh_corrupt'));
        expect(store.getString(key), changed);
      }
    },
  );

  test(
    'Live directed publish is rejected before RPC, regular replies still work',
    () async {
      final remote = _Remote();
      final state = await controller(remote);
      await expectLater(
        state.publish('work', 'reply', text, parent: 't0', replyTo: 't0-r0'),
        fails('gh_forbidden'),
      );
      expect(remote.sent, isNull);
      await state.publish('work', 'reply', text, parent: 't0');
      expect(remote.sent, {
        'p_topic': 'work',
        'p_kind': 'reply',
        'p_body': text,
        'p_parent': 't0',
      });
    },
  );
}
