import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/community/withdraw_entry.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'demo_migration_test.dart' show legacyBoard, v1, v2;
import 'demo_test.dart' show fails;
import 'widget_helpers.dart';

Future<String> _publish(
  DemoRepository db,
  String body, {
  String? parent,
  String? quote,
}) async {
  await db.mutate('gh_publish', {
    'p_topic': 'work',
    'p_body': body,
    'p_kind': parent == null ? 'ask' : 'reply',
    'p_parent': parent,
    'p_reply_to': quote,
  });
  return Community.fromJson(
    await db.load(),
  ).entries.values.singleWhere((entry) => entry.body == body).id;
}

Future<void> _withdraw(DemoRepository db, String id) =>
    db.mutate('gh_withdraw_local', {'p_post': id});

class _Connected implements CommunityRepository {
  _Connected(this.board);
  final Json board;
  int writes = 0;
  @override
  bool get demo => false;
  @override
  Future<Json> load() async => board;
  @override
  Future<void> mutate(String name, Json params) async {
    writes++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late DemoRepository db;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = DemoRepository(prefs);
    await db.mutate('gh_join', {
      'p_avatar': 0,
      'p_alias': aliases.first,
      'p_birth': '1991-01-01',
    });
  });

  test(
    'Withdraw only own entry, retain siblings but remove dynamic quotation',
    () async {
      final first = await _publish(db, 'سؤال أول', parent: 't0');
      final second = await _publish(db, 'رأي تاني', parent: 't0', quote: first);
      await expectLater(_withdraw(db, 't0'), fails('gh_forbidden'));
      await expectLater(_withdraw(db, 't0-r0'), fails('gh_forbidden'));
      await _withdraw(db, first);
      await expectLater(_withdraw(db, first), fails('gh_missing'));
      final after = Community.fromJson(await DemoRepository(prefs).load());
      expect(after.entries[first], isNull);
      expect(after.entries[second]?.body, 'رأي تاني');
      expect(after.entries[second]?.replyTo, isNull);
      expect(prefs.getString(v2), isNot(contains('سؤال أول')));
      expect(prefs.getString('$v2.previous'), isNot(contains('سؤال أول')));
      await expectLater(
        _publish(db, 'جديد', parent: 't0', quote: first),
        fails('gh_missing'),
      );
    },
  );

  test(
    'Withdraw roots without reviving saved IDs, disturbing other data or bypassing quota',
    () async {
      final root = await _publish(db, 'منشور قديم');
      final reply = await _publish(db, 'ردي الأول', parent: root);
      final marks = ['t0', root];
      await prefs.setStringList('ghareeb.saved.me', marks);
      await prefs.setString('ghareeb.drafts.v1.me', '[]');
      await db.mutate('gh_set_impact', {
        'p_target': 'post:t0',
        'p_kind': 'support',
      });
      await _withdraw(db, root);
      final after = Community.fromJson(await db.load());
      expect(after.entries[root], isNull);
      expect(after.entries[reply], isNull);
      expect(after.myImpacts['post:t0'], isNotNull);
      expect(prefs.getStringList('ghareeb.saved.me'), marks);
      expect(prefs.getString('ghareeb.drafts.v1.me'), '[]');
      final next = await _publish(db, 'منشور جديد');
      final last = await _publish(db, 'منشور أخير');
      expect({root, reply, next, last}, hasLength(4));
      await expectLater(_publish(db, 'منشور رابع'), fails('gh_limit'));
      expect((await db.deviceData()).posts, 2);
      expect((await db.deviceData()).replies, 0);
    },
  );

  test(
    'Explicit withdrawal updates an old recovery copy only for the chosen item',
    () async {
      SharedPreferences.setMockInitialValues({v1: legacyBoard()});
      final store = await SharedPreferences.getInstance();
      final legacy = DemoRepository(store);
      await legacy.load();
      await _withdraw(legacy, 'local-1');
      for (final key in [v1, v2, '$v2.previous']) {
        final raw = store.getString(key)!;
        expect(raw, isNot(contains('ردي القديم')));
        expect(raw, contains('منشوري القديم'));
        expect((jsonDecode(raw) as Json)['posts'], isNotEmpty);
      }
      await store.setString(v2, 'broken');
      await legacy.restorePrevious();
      final restored = Community.fromJson(await legacy.load());
      expect(restored.entries['local-1'], isNull);
      expect(restored.entries['local-3'], isNotNull);
    },
  );

  test('No withdrawal request leaves a connected provider', () async {
    final root = await _publish(db, 'تجربة');
    final repo = _Connected(await db.load());
    final scope = ProviderContainer(
      overrides: [repositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(scope.dispose);
    final board = await scope.read(communityProvider.future);
    await expectLater(
      scope.read(communityProvider.notifier).withdraw(board.entries[root]!),
      fails('gh_forbidden'),
    );
    expect(repo.writes, 0);
  });

  testWidgets('Owner can cancel, then explicitly withdraw a post', (t) async {
    final local = await launch(t, 390);
    final origin = t.element(find.byType(Scaffold).first);
    final container = ProviderScope.containerOf(origin);
    final id = await _publish(local, 'سؤال عابر');
    await container.read(communityProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(find.byType(WithdrawEntryButton), findsWidgets);
    await press(t, key('withdraw-$id'));
    await press(t, find.text('إلغاء'));
    expect(key('withdraw-$id'), findsOneWidget);
    await press(t, key('withdraw-$id'));
    await press(t, key('confirm-withdraw'));
    expect(key('withdraw-$id'), findsNothing);
    expect(Community.fromJson(await local.load()).entries[id], isNull);
    expect(t.takeException(), isNull);
  });
}
