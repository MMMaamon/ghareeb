import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/following.dart';
import 'package:ghareeb/community/search.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/styles/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'demo_test.dart' show fails;
import 'widget_helpers.dart' show press;

const v1 = 'ghareeb.demo.v1';
const v2 = 'ghareeb.demo.v2';
const stamp = '2026-12-15T08:30:00Z';

// A fixed pre-upgrade installation. It includes both kinds of saved root,
// an old vote, a local publish and reply, a report and a hidden account.
String legacyBoard() {
  Json member(String id, int index) => {
    'id': id,
    'avatar': index,
    'name': '${aliases[index]} ${id == 'me' ? '5816' : id}',
    'points': id == 'm1' ? 5 : 0,
    'created_at': stamp,
  };
  Json post(String id, String author, String body, {String? parent}) => {
    'id': id,
    'author_id': author,
    'parent_id': parent,
    'body': body,
    'kind': parent == null ? 'ask' : 'reply',
    'created_at': stamp,
    'topic': 'work',
    'voted': id == 't0',
    'helpful': id == 't0' ? 1 : 0,
  };
  return jsonEncode({
    'me': member('me', 3),
    'members': [for (int i = 0; i < 8; i++) member('m$i', i)],
    'posts': [
      post('t0', 'm1', 'تجربة سابقة'),
      post('local-1', 'me', 'ردي القديم', parent: 't0'),
      post('t1', 'm0', 'سؤال محجوب'),
      post('local-3', 'me', 'منشوري القديم'),
    ],
    'reports': {
      't0': {'reason': 'إزعاج', 'created_at': stamp},
    },
    'blocked': ['m0'],
  });
}

class _RejectingStore extends Fake implements SharedPreferences {
  _RejectingStore({required this.claimSuccess});
  final bool claimSuccess;
  final original = legacyBoard();
  @override
  Object? get(String key) => key == v1 ? original : null;
  @override
  Future<bool> setString(String key, String value) async {
    expect(key, v2);
    return claimSuccess;
  }

  @override
  Future<void> reload() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  final original = legacyBoard();
  final date = DateTime(2026, 12, 17);
  DemoRepository repo() => DemoRepository(prefs, clock: () => date);
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      v1: original,
      'ghareeb.saved.me': <String>['t0', 't1'],
      'ghareeb.drafts.v1.me': jsonEncode([
        {
          'body': 'حكاية مؤجلة',
          'topic': 'mind',
          'kind': 'story',
          'parent': null,
        },
      ]),
      'ghareeb.topics.me': <String>['life', 'work'],
      'ghareeb.appearance': 'dark',
    });
    prefs = await SharedPreferences.getInstance();
  });

  test(
    'v1 migrates once and preserves all prior member and discussion state',
    () async {
      final database = repo();
      await Future.wait([database.load(), database.load()]);
      final migrated = prefs.getString(v2)!;
      final decoded = jsonDecode(migrated) as Json;
      for (final entry in (jsonDecode(original) as Json).entries) {
        expect(decoded[entry.key], entry.value);
      }
      expect(decoded['impacts'], isEmpty);
      expect(decoded['answers'], isEmpty);
      expect(decoded['discoverable'], isFalse);
      await prefs.reload();
      final scope = ProviderContainer(
        overrides: [
          repositoryProvider.overrideWithValue(repo()),
          localStoreProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(scope.dispose);
      final board = await scope.read(communityProvider.future);
      expect(prefs.getString(v2), migrated);
      expect(prefs.getString(v1), original);
      expect(board.me!.name, 'موج 5816');
      expect(board.replies['t0']!.single.body, 'ردي القديم');
      expect(board.entries['local-3']!.body, 'منشوري القديم');
      expect(board.entries['t0']!.voted, isTrue);
      expect(board.myImpacts, isEmpty);
      expect(board.impactSummary, isEmpty);
      expect(board.blocked.single.id, 'm0');
      expect(board.reports, isEmpty);
      expect(scope.read(appearanceProvider), ThemeMode.dark);
      expect(scope.read(draftsProvider)[null]!.body, 'حكاية مؤجلة');
      expect(scope.read(followedProvider), {'life', 'work'});
      final saved = scope.read(savedProvider);
      expect(saved, {'t0', 't1'});
      expect(DiscussionSearch(board).find(saved: saved).single.post.id, 't0');
      expect(DiscussionSearch(board).find(query: 'محجوب'), isEmpty);
      await scope.read(communityProvider.notifier).block('m0', false);
      final reopened = scope.read(communityProvider).requireValue;
      expect(DiscussionSearch(reopened).find(saved: saved), hasLength(2));
      expect(
        DiscussionSearch(reopened).find(query: 'محجوب').single.post.id,
        't1',
      );
      await expectLater(
        repo().mutate('gh_report', {'p_post': 't0', 'p_reason': 'تكرار'}),
        fails('gh_duplicate'),
      );
      expect(prefs.getString(v1), original);
    },
  );

  for (final success in [true, false]) {
    test(
      'Migration rejects a missing readback even if setString returns $success',
      () async {
        final store = _RejectingStore(claimSuccess: success);
        await expectLater(DemoRepository(store).load(), fails('gh_store'));
        expect(store.get(v1), original);
        expect(store.get(v2), isNull);
      },
    );
  }

  test(
    'Bad v2 references never silently roll back, recovery withdraws consent',
    () async {
      await repo().mutate('gh_discovery', {'p_enabled': true});
      await repo().mutate('gh_answer_scenario', {
        'p_day': '2026-12-17',
        'p_option': 'ask',
        'p_note': '',
      });
      final corrupt = jsonDecode(prefs.getString(v2)!) as Json;
      ((corrupt['posts'] as List<dynamic>).first as Json)['author_id'] =
          'unknown';
      final broken = jsonEncode(corrupt);
      await prefs.setString(v2, broken);
      await expectLater(repo().load(), fails('gh_corrupt'));
      await expectLater(
        repo().mutate('gh_discovery', {'p_enabled': false}),
        fails('gh_corrupt'),
      );
      expect(prefs.getString(v2), broken);
      await repo().restorePrevious();
      expect((await repo().load())['discoverable'], isFalse);
      expect(jsonDecode(prefs.getString('ghareeb.demo.damaged')!), broken);
      expect(prefs.getString(v1), original);
    },
  );

  testWidgets(
    'Cancel leaves damaged bytes intact. Restore needs confirmation',
    (t) async {
      await prefs.setString(v2, 'broken');
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(repo()),
            localStoreProvider.overrideWithValue(prefs),
          ],
          child: const GhareebApp(),
        ),
      );
      await t.pumpAndSettle();
      final restore = find.text('استعادة النسخة السابقة');
      await press(t, restore);
      await press(t, find.text('إلغاء'));
      expect(prefs.getString(v2), 'broken');
      await press(t, restore);
      await press(t, find.text('تأكيد الاستعادة'));
      expect(find.text('لو مكانك'), findsOneWidget);
      expect(prefs.getString(v1), original);
    },
  );
}
