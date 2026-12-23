import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/search.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/post_intent.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'demo_test.dart' show fails;
import 'widget_helpers.dart';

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
  const post = {
    'p_kind': 'story',
    'p_topic': 'mind',
    'p_body': 'كتبت أول قصة قصيرة في حياتي.',
  };

  test(
    'Unknown labels, labels on replies and contact text do not publish',
    () async {
      final before = (await demo.load())['posts'] as List<dynamic>;
      await expectLater(
        demo.mutate('gh_publish', {...post, 'p_intent': 'x'}),
        fails('gh_invalid'),
      );
      await expectLater(
        demo.mutate('gh_publish', {
          ...post,
          'p_kind': 'reply',
          'p_parent': 't0',
          'p_intent': 'advice',
        }),
        fails('gh_invalid'),
      );
      await expectLater(
        demo.mutate('gh_publish', {
          ...post,
          'p_body': 'كلموني 01012345678',
          'p_intent': 'listen',
        }),
        fails('gh_contact'),
      );
      expect((await demo.load())['posts'], hasLength(before.length));
    },
  );

  test('A remote mutation keeps its four existing RPC parameters', () async {
    final remote = _Remote();
    final scope = ProviderContainer(
      overrides: [repositoryProvider.overrideWithValue(remote)],
    );
    addTearDown(scope.dispose);
    await scope.read(communityProvider.future);
    await scope
        .read(communityProvider.notifier)
        .publish('mind', 'story', post['p_body']!, intent: PostIntent.listen);
    expect(remote.sent, {...post, 'p_parent': null});
  });

  if (!postIntentsEnabled) {
    test(
      'An opt-out build hides tags and rejects attempts to attach one',
      () async {
        await expectLater(
          demo.mutate('gh_publish', {...post, 'p_intent': 'advice'}),
          fails('gh_invalid'),
        );
        final board = Community.fromJson(await demo.load());
        expect(board.postIntents, isFalse);
        expect(
          board.entries.values.every((entry) => entry.intent == null),
          isTrue,
        );
      },
    );
    return;
  }
  test(
    'Label search respects author blocks and stays separate from text',
    () async {
      await demo.mutate('gh_publish', {...post, 'p_intent': 'listen'});
      await store.reload();
      final raw = await DemoRepository(store).load();
      final board = Community.fromJson(raw);
      final own = board.threads.first;
      expect(own.kind, 'story');
      expect(own.intent, PostIntent.listen);
      expect(own.body, post['p_body']);
      expect(
        DiscussionSearch(board).find(query: 'تسمعني قصه').single.post.id,
        own.id,
      );
      expect(
        DiscussionSearch(board).find(query: 'إيه اقتراحكم؟').single.post.id,
        't0',
      );
      await demo.mutate('gh_block', {'p_member': 'm1', 'p_blocked': true});
      expect(
        DiscussionSearch(
          Community.fromJson(await demo.load()),
        ).find(query: 'إيه اقتراحكم؟'),
        isEmpty,
      );
      final disabled = Community.fromJson({...raw, 'post_intents': false});
      expect(DiscussionSearch(disabled).find(query: 'تسمعني قصه'), isEmpty);
      expect(disabled.entries[own.id]?.body, own.body);
    },
  );
  test(
    'A root label survives edits to reply drafts and can be removed',
    () async {
      Future<Drafts> reload() async {
        final scope = ProviderContainer(
          overrides: [
            repositoryProvider.overrideWithValue(demo),
            localStoreProvider.overrideWithValue(store),
          ],
        );
        addTearDown(scope.dispose);
        await scope.read(communityProvider.future);
        return scope.read(draftsProvider.notifier);
      }

      final drafts = await reload();
      const draft = (body: 'تجربتي في التعلّم', topic: 'work', kind: 'story');
      const reply = (body: 'فكرة لطيفة', topic: 'work', kind: 'reply');
      await drafts.save(null, draft, intent: PostIntent.kindness);
      await drafts.save('t0', reply);
      await drafts.remove('t0');
      expect((await reload()).rootIntent, PostIntent.kindness);
      await expectLater(
        drafts.save('t0', reply, intent: PostIntent.advice),
        fails('gh_invalid'),
      );
      await drafts.save(null, draft);
      expect((await reload()).rootIntent, isNull);
    },
  );

  setUpAll(loadFonts);
  testWidgets(
    'Optional label persists with the draft and guides a reply on mobile',
    (t) async {
      final db = await launch(t, 320, scale: 1.25);
      await press(t, key('create'));
      await press(t, key('pick-intent'));
      await press(t, key('intent-listen'));
      const text = 'أول يوم ليا في الشغل';
      await t.enterText(key('post-body'), text);
      await press(t, key('save-draft'));
      await press(t, key('create'));
      expect(
        find.descendant(
          of: key('pick-intent'),
          matching: find.text(PostIntent.listen.label),
        ),
        findsOneWidget,
      );
      await press(t, key('pick-intent'));
      await press(t, key('intent-none'));
      expect(find.text('تعديلات غير محفوظة'), findsOneWidget);
      await press(t, key('pick-intent'));
      await press(t, key('intent-advice'));
      await press(t, key('publish'));
      final own = Community.fromJson(await db.load()).threads.first;
      expect(own.intent, PostIntent.advice);
      await press(t, find.text(text));
      await press(t, key('reply'));
      expect(key('pick-intent'), findsNothing);
      expect(find.text(PostIntent.advice.replyHint), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text(PostIntent.advice.label),
        ),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    },
  );
}
