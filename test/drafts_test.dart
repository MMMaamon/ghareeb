import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/compose.dart';
import 'package:ghareeb/community/draft_controls.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart' show loadFonts, key, launch, press;

class _Member extends Fake implements CommunityRepository {
  _Member(this.id);
  @override
  bool get demo => false;
  final String id;
  int published = 0;

  @override
  Future<void> mutate(String name, Json params) async {
    expect(name, 'gh_publish');
    published++;
  }

  @override
  Future<Json> load() async => {
    'me': {
      'id': id,
      'avatar': 1,
      'name': 'عضو',
      'points': 0,
      'created_at': '2026-01-01T00:00:00Z',
    },
  };
}

class _UnavailableStore extends Fake implements SharedPreferences {
  _UnavailableStore([this.raw]);
  final String? raw;
  @override
  Object? get(String key) => raw;
  @override
  Future<bool> setString(String key, String value) async => false;
  @override
  Future<bool> remove(String key) async => false;
  @override
  Future<void> reload() async {}
}

Future<ProviderContainer> _session(
  SharedPreferences prefs,
  String prefix,
  String id,
) async {
  final scope = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(_Member(id)),
      localStoreProvider.overrideWithValue(prefs),
      memberStoragePrefixProvider.overrideWithValue(prefix),
    ],
  );
  addTearDown(scope.dispose);
  await scope.read(communityProvider.future);
  return scope;
}

void main() {
  const post = (body: 'بداية حكاية', topic: 'life', kind: 'story');
  const reply = (body: 'فكرة جديدة', topic: 'work', kind: 'reply');
  test(
    'Drafts persist separately per installation, member and thread',
    () async {
      SharedPreferences.setMockInitialValues({'unrelated': 'value'});
      final prefs = await SharedPreferences.getInstance();
      final first = await _session(prefs, 'one', 'a');
      final drafts = first.read(draftsProvider.notifier);
      await drafts.save(null, post);
      await drafts.save('t0', reply);
      await drafts.save('t1', reply);
      await drafts.remove('t0');
      final other = await _session(prefs, 'one', 'b');
      final second = await _session(prefs, 'two', 'a');
      expect(other.read(draftsProvider), isEmpty);
      expect(second.read(draftsProvider), isEmpty);
      await second.read(draftsProvider.notifier).save(null, post);
      final restored = await _session(prefs, 'one', 'a');
      expect(restored.read(draftsProvider), {null: post, 't1': reply});
      await restored.read(draftsProvider.notifier).clear();
      final clean = await _session(prefs, 'one', 'a');
      expect(clean.read(draftsProvider), isEmpty);
      expect(prefs.getString('unrelated'), 'value');
      expect(prefs.getKeys(), hasLength(2));
    },
  );

  test('A rejected device write cannot mark a draft as saved', () async {
    final scope = await _session(_UnavailableStore(), 'one', 'a');
    await expectLater(
      scope.read(draftsProvider.notifier).save(null, post),
      throwsA(isA<CommunityError>().having((e) => e.code, 'code', 'gh_store')),
    );
    expect(scope.read(draftsProvider), isEmpty);
  });

  test('Malformed local data cannot become a draft', () async {
    for (final raw in [
      'invalid',
      '[{}]',
      '[{"body":"secret","topic":"life","kind":"reply","parent":null}]',
    ]) {
      final scope = await _session(_UnavailableStore(raw), 'one', 'a');
      expect(scope.read(draftsProvider), isEmpty);
    }
  });

  setUpAll(loadFonts);

  testWidgets(
    'Purge removes all drafts, including hidden discussions, on confirmation only',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final scope = await _session(prefs, 'one', 'a');
      final drafts = scope.read(draftsProvider.notifier);
      await drafts.save(null, post);
      await drafts.save('unavailable', reply);
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: scope,
          child: const MaterialApp(home: Scaffold(body: ClearDraftsButton())),
        ),
      );
      final clear = find.text('حذف مسوداتي من الجهاز (2)');
      await press(t, clear);
      await press(t, find.text('إلغاء'));
      expect(scope.read(draftsProvider), hasLength(2));
      await press(t, clear);
      await press(t, key('confirm-delete-draft'));
      expect(clear, findsNothing);
      expect(prefs.getKeys(), isEmpty);
    },
  );

  testWidgets('A failed local cleanup never resubmits a successful post', (
    t,
  ) async {
    final store = _UnavailableStore(
      '[{"body":"مسودة محلية","topic":"life","kind":"ask","parent":null}]',
    );
    final scope = await _session(store, 'one', 'a');
    final db = scope.read(repositoryProvider) as _Member;
    bool? published;
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  published = await compose(context);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await press(t, find.text('open'));
    expect(find.text('مسودة محلية'), findsOneWidget);
    await press(t, key('publish'));
    expect(find.textContaining('تعذّر حذف المسودة'), findsOneWidget);
    await press(t, find.text('تمام'));
    expect(key('publish'), findsNothing);
    expect(published, isTrue);
    expect(db.published, 1);
    expect(scope.read(draftsProvider), hasLength(1));
  });

  testWidgets('Back offers to keep editing and never saves implicitly', (
    t,
  ) async {
    await launch(t, 320, scale: 1.35);
    t.view.physicalSize = const Size(320, 568);
    await t.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final initial = prefs.getKeys();
    await press(t, key('create'));
    await t.enterText(key('post-body'), post.body);
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(prefs.getKeys(), initial);
    await press(t, find.text('كمّل الكتابة'));
    expect(find.text(post.body), findsOneWidget);
    await press(t, find.byTooltip('إغلاق'));
    await press(t, find.text('تجاهل التعديلات'));
    expect(prefs.getKeys(), initial);
    await press(t, key('create'));
    expect(find.text(post.body), findsNothing);
  });

  testWidgets(
    'Explicit save restores story, topic and text until successful publish',
    (t) async {
      final db = await launch(t, 1280);
      final before = (await db.load())['posts'] as List<dynamic>;
      final prefs = await SharedPreferences.getInstance();
      final initial = prefs.getKeys();
      await press(t, find.text('الحياة اليومية'));
      await press(t, find.text('احكي تجربة'));
      await t.enterText(key('post-body'), post.body);
      await press(t, key('save-draft'));
      expect(find.text('كمّل مسودتك'), findsOneWidget);
      expect(prefs.getKeys(), hasLength(initial.length + 1));
      expect((await db.load())['posts'], hasLength(before.length));
      await press(t, find.text('الرئيسية'));
      await press(t, key('create'));
      expect(find.text(post.body), findsOneWidget);
      expect(find.text('نشر الحكاية'), findsOneWidget);
      await t.enterText(key('post-body'), 'تواصل معي 01000000000');
      await press(t, key('publish'));
      expect(find.textContaining('احذف أرقام'), findsOneWidget);
      await press(t, find.byTooltip('إغلاق'));
      await press(t, find.text('تجاهل التعديلات'));
      await press(t, key('create'));
      expect(find.text(post.body), findsOneWidget);
      await press(t, key('publish'));
      expect(prefs.getKeys(), {...initial, 'ghareeb.demo.v2.previous'});
      expect(prefs.containsKey('ghareeb.drafts.v1.me'), isFalse);
      final rows = (await db.load())['posts'] as List<dynamic>;
      expect(rows, hasLength(before.length + 1));
      expect(rows.first, containsPair('topic', post.topic));
      expect(rows.first, containsPair('kind', post.kind));
    },
  );

  testWidgets('Saved reply is local to its discussion and can be deleted', (
    t,
  ) async {
    await launch(t, 390);
    final prefs = await SharedPreferences.getInstance();
    final initial = prefs
        .getKeys()
        .where((key) => key.contains('.drafts.'))
        .toSet();
    await press(t, find.textContaining('إزاي أغيّر مجالي'));
    await press(t, key('reply'));
    await t.enterText(key('post-body'), reply.body);
    await press(t, find.byTooltip('إغلاق'));
    await press(t, key('confirm-save-draft'));
    expect(find.text('كمّل ردّك'), findsOneWidget);
    // A just-saved draft can be reopened while the status notice is visible.
    expect(key('reply').hitTestable(), findsOneWidget);
    await press(t, find.byType(BackButton));
    await press(t, key('create'));
    expect(find.text(reply.body), findsNothing);
    await press(t, find.byTooltip('إغلاق'));
    await press(t, find.textContaining('إزاي أغيّر مجالي'));
    await press(t, key('reply'));
    expect(find.text(reply.body), findsOneWidget);
    await press(t, find.byTooltip('حذف المسودة'));
    await press(t, find.text('إلغاء'));
    expect(find.text(reply.body), findsOneWidget);
    await press(t, find.byTooltip('حذف المسودة'));
    await press(t, key('confirm-delete-draft'));
    expect(find.text(reply.body), findsNothing);
    expect(
      prefs.getKeys().where((key) => key.contains('.drafts.')).toSet(),
      initial,
    );
  });
}
