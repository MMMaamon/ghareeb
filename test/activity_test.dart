import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/activity.dart';
import 'package:ghareeb/community/activity_state.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart' show loadFonts, launch, press, key;

Json _member(String id) => {
  'id': id,
  'name': 'اسم مستعار',
  'points': 0,
  'avatar': 1,
  'created_at': '2026-01-01',
};

Json _post(String id, String author, int minute, [String? parent]) => {
  'id': id,
  'author_id': author,
  'topic': 'work',
  'kind': parent == null ? 'ask' : 'reply',
  'parent_id': parent,
  'body': 'نص المشاركة',
  'created_at': DateTime.utc(2026, 1, 1, 10, minute).toIso8601String(),
  'helpful': 0,
  'voted': false,
};

class _Board implements CommunityRepository {
  _Board(this.id);
  String id;

  @override
  bool get demo => false;

  @override
  Future<Json> load() async => {'me': _member(id)};

  @override
  Future<void> mutate(String name, Json params) async =>
      fail('Unexpected remote write');
}

void main() {
  setUpAll(loadFonts);
  test(
    'A reply to my visible comment is labeled once even in saved threads',
    () {
      final board = Community.fromJson({
        'me': _member('me'),
        'members': [_member('other')],
        'posts': [
          _post('root', 'other', 1),
          _post('first', 'me', 2, 'root'),
          {..._post('response', 'other', 3, 'root'), 'reply_to': 'first'},
        ],
      });
      final items = visibleActivity(board, {'root'});
      expect(items.single.source, ActivitySource.directed);
    },
  );
  test(
    'Activity uses visible roots, excludes self, and honors joining time',
    () {
      final board = Community.fromJson({
        'me': _member('me'),
        'members': [_member('other'), _member('hidden')],
        'blocked': [_member('hidden')],
        'posts': [
          _post('own', 'me', 1),
          _post('self', 'me', 5, 'own'),
          _post('mine-reply', 'other', 7, 'own'),
          _post('joined', 'other', 1),
          _post('after', 'other', 6, 'joined'),
          _post('before', 'other', 3, 'joined'),
          _post('join', 'me', 4, 'joined'),
          _post('same-time', 'other', 4, 'joined'),
          _post('saved', 'other', 1),
          _post('on-saved', 'other', 2, 'saved'),
          _post('noise', 'other', 8),
          _post('unrelated', 'other', 9, 'noise'),
          _post('orphaned', 'other', 9, 'missing'),
          _post('blocked-author', 'hidden', 12, 'own'),
          _post('blocked-thread', 'hidden', 1),
          _post('blocked-parent', 'other', 9, 'blocked-thread'),
        ],
      });
      final rows = visibleActivity(board, {
        'own',
        'saved',
        'missing',
        'blocked-thread',
      });
      expect(rows.map((r) => (r.reply.id, r.source)), [
        ('mine-reply', ActivitySource.owned),
        ('after', ActivitySource.joined),
        ('on-saved', ActivitySource.saved),
      ]);
      final alsoSaved = visibleActivity(board, {'joined'});
      expect(alsoSaved.map((r) => r.reply.id), [
        'mine-reply',
        'after',
        'same-time',
        'before',
      ]);
      expect(visibleActivity(Community.fromJson({}), {'own'}), isEmpty);
    },
  );

  test(
    'Read state is scoped to account and installation, serialized and bounded',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      Future<ProviderContainer> account(String prefix, String id) async {
        final container = ProviderContainer(
          overrides: [
            repositoryProvider.overrideWithValue(_Board(id)),
            memberStoragePrefixProvider.overrideWithValue(prefix),
            localStoreProvider.overrideWithValue(prefs),
          ],
        );
        addTearDown(container.dispose);
        await container.read(communityProvider.future);
        return container;
      }

      final first = await account('a', 'user');
      final notifier = first.read(readRepliesProvider.notifier);
      await Future.wait([
        notifier.mark(['r1']),
        notifier.mark(['r2']),
      ]);
      expect(first.read(readRepliesProvider), {'r1', 'r2'});
      expect(prefs.getKeys(), {'a.activity.read.user'});
      expect((await account('a', 'user')).read(readRepliesProvider), {
        'r1',
        'r2',
      });
      expect((await account('b', 'user')).read(readRepliesProvider), isEmpty);
      expect((await account('a', 'user2')).read(readRepliesProvider), isEmpty);
      await notifier.mark(List.generate(2001, (n) => 'new-$n'));
      expect(first.read(readRepliesProvider), hasLength(2000));
      expect(prefs.getStringList('a.activity.read.user')!.first, 'new-0');
      expect(first.read(readRepliesProvider), isNot(contains('r1')));
    },
  );

  testWidgets(
    'A connected inbox never exposes a demo author or a replacement account',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repository = _Board('me');
      final rows = visibleActivity(
        Community.fromJson({
          'me': _member('me'),
          'members': [_member('writer')],
          'posts': [_post('own', 'me', 0), _post('new', 'writer', 1, 'own')],
        }),
        {},
      );
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(repository),
            localStoreProvider.overrideWithValue(prefs),
            activityProvider.overrideWithValue(rows),
          ],
          child: const MaterialApp(home: Scaffold(body: ActivityButton())),
        ),
      );
      await t.pumpAndSettle();
      await press(t, find.byTooltip('النشاط'));
      expect(key('activity-new'), findsOneWidget);
      expect(key('activity-author-new'), findsNothing);
      final action = t.widget<IconButton>(key('activity-read-new')).onPressed!;
      final scope = ProviderScope.containerOf(
        t.element(key('activity-new')),
        listen: false,
      );
      repository.id = 'other';
      await scope.read(communityProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(key('activity-new'), findsNothing);
      expect(find.text('انتهت الجلسة.'), findsOneWidget);
      action();
      await t.pumpAndSettle();
      expect(scope.read(readRepliesProvider), isEmpty);
      expect(prefs.getKeys(), isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Saved replies, focused opening, unread filter and mark all', (
    t,
  ) async {
    await launch(t, 390);
    await press(t, find.byTooltip('النشاط'));
    expect(find.textContaining('احفظ نقاش'), findsOneWidget);
    await press(t, find.byType(BackButton));
    await press(t, find.byTooltip('حفظ'));
    await press(t, find.byTooltip('النشاط'));
    expect(find.text('غير المقروءة (3)'), findsOneWidget);
    await press(t, find.text('غير المقروءة (3)'));
    await press(t, key('activity-t0-r2'));
    final thread = t.widget<ThreadPage>(find.byType(ThreadPage));
    expect(thread.focusReplyId, 't0-r2');
    expect(thread.id, 't0');
    await press(t, find.byType(BackButton));
    expect(find.text('غير المقروءة (2)'), findsOneWidget);
    expect(key('activity-t0-r2'), findsNothing);
    await press(t, find.byTooltip('تحديد الكل كمقروء'));
    expect(find.text('مفيش ردود غير مقروءة.'), findsOneWidget);
    await press(t, find.text('عرض كل الردود'));
    expect(key('activity-t0-r2'), findsOneWidget);
    await press(t, find.byType(BackButton));
    await press(t, find.byTooltip('إزالة من المحفوظات'));
    await press(t, find.byTooltip('النشاط'));
    expect(key('activity-t0-r2'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Inbox groups by local date and removes empty groups on filtering',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 1350);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final data = Community.fromJson({
        'me': _member('me'),
        'members': [_member('other')],
        'posts': [
          _post('root', 'me', 0),
          for (final (i, days) in [0, 0, 1, 5, 8].indexed)
            {
              ..._post('reply-$i', 'other', i, 'root'),
              'created_at': DateTime(
                now.year,
                now.month,
                now.day - days,
              ).toUtc().toIso8601String(),
            },
        ],
      });
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(_Board('me')),
            localStoreProvider.overrideWithValue(prefs),
            activityProvider.overrideWithValue(visibleActivity(data, {})),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: (_, child) =>
                Directionality(textDirection: TextDirection.rtl, child: child!),
            home: const Scaffold(body: ActivityButton()),
          ),
        ),
      );
      await t.pumpAndSettle();
      await press(t, find.byTooltip('النشاط'));
      for (final title in ['النهارده', 'امبارح', 'آخر أسبوع', 'أقدم']) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.byIcon(Icons.chat_bubble_rounded), findsNWidgets(5));
      final scope = ProviderScope.containerOf(
        t.element(key('activity-reply-2')),
        listen: false,
      );
      await scope.read(readRepliesProvider.notifier).mark(['reply-2']);
      await t.pumpAndSettle();
      expect(find.text('غير المقروءة (4)'), findsOneWidget);
      expect(
        find.descendant(
          of: key('activity-reply-2'),
          matching: find.byIcon(Icons.circle),
        ),
        findsNothing,
      );
      await press(t, key('activity-unread'));
      expect(find.text('امبارح'), findsNothing);
      expect(find.text('النهارده'), findsOneWidget);
      expect(key('activity-reply-2'), findsNothing);
      await press(t, key('activity-all'));
      expect(key('activity-reply-2'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Activity supports larger Arabic text on small screens', (
    t,
  ) async {
    await launch(t, 320, scale: 1.35);
    await press(t, find.byTooltip('حفظ'));
    await press(t, find.byTooltip('النشاط'));
    await press(t, find.byTooltip('تحديث النشاط'));
    expect(key('activity-t0-r2'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
