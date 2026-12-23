import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/author.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

// Switch the viewer while retaining matching public post IDs. Simply checking
// that a given entry still exists would let an old route follow the new owner.
class _BoardSession implements CommunityRepository {
  _BoardSession(this.db);
  final DemoRepository db;
  bool changedOwner = false;
  bool recommended = false;
  @override
  bool demo = true;

  @override
  Future<Json> load() async {
    final data = await db.load();
    if (changedOwner) {
      data['me'] = {...data['me'] as Json, 'id': 'replacement'};
    }
    data['discoverable'] = recommended;
    // A stale recommendation may still be in the response after opt-out.
    data['suggestions'] = [
      {
        'member_id': 'm1',
        'title': 'اختيار خاص',
        'shared_choice': 'تفاصيل المقارنة',
        'also_agreed': 'موقف آخر',
      },
    ];
    return data;
  }

  @override
  Future<void> mutate(String name, Json params) => db.mutate(name, params);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  testWidgets(
    'A byline opens a readable RTL page with separate posts and replies',
    (t) async {
      await launch(t, 320, scale: 1.35);
      await press(t, key('author-name-t0'));
      expect(
        Directionality.of(t.element(key('author-page'))),
        TextDirection.rtl,
      );
      await press(t, key('author-posts'));
      expect(key('author-entry-t0'), findsOneWidget);
      expect(key('author-entry-t1'), findsNothing);
      expect(key('author-entry-t0-r2'), findsNothing);
      await press(t, key('author-replies'));
      expect(key('author-entry-t0-r2'), findsOneWidget);
      expect(key('author-entry-t0-r1'), findsNothing);
      expect(key('author-entry-t0'), findsNothing);
      await press(t, key('author-all'));
      expect(key('author-entry-t0'), findsOneWidget);
      expect(key('author-entry-t0-r2'), findsOneWidget);
      await press(t, key('author-close'));
      expect(key('author-page'), findsNothing);
      expect(find.byType(ThreadPage), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Selecting a reply from the feed author opens that reply in context',
    (t) async {
      await launch(t, 1280);
      await press(t, key('author-name-t0'));
      await press(t, key('author-replies'));
      await press(t, key('author-entry-t0-r2'));
      expect(key('author-page'), findsNothing);
      final thread = t.widget<ThreadPage>(find.byType(ThreadPage));
      expect(thread.id, 't0');
      expect(thread.focusReplyId, 't0-r2');
      expect(
        t
            .widgetList<EntryCard>(find.byType(EntryCard))
            .where((card) => card.highlighted)
            .single
            .post
            .id,
        't0-r2',
      );
      await press(t, key('post-author-t0-r1'));
      await press(t, key('author-replies'));
      expect(key('author-entry-t0-r1'), findsOneWidget);
      expect(key('author-entry-t0-r2'), findsNothing);
      await press(t, key('author-close'));
      expect(t.widget<ThreadPage>(find.byType(ThreadPage)), same(thread));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'A reply byline can refocus the same thread without stacking copies',
    (t) async {
      await launch(t, 1280);
      await press(t, key('discussion-link-t0'));
      final previous = t.state(find.byType(ThreadPage));
      await press(t, key('author-name-t0-r1'));
      await press(t, key('author-replies'));
      await press(t, key('author-entry-t0-r1'));
      expect(t.state(find.byType(ThreadPage)), same(previous));
      expect(
        t
            .widgetList<EntryCard>(find.byType(EntryCard))
            .where((card) => card.highlighted)
            .single
            .post
            .id,
        't0-r1',
      );
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(ThreadPage), findsNothing);
      expect(key('author-page'), findsNothing);
      expect(key('discussion-link-t0'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Highlight portraits link to the featured author', (t) async {
    await launch(t, 1280);
    await press(t, key('highlight-m1'));
    expect(key('highlights-viewer'), findsOneWidget);
    await press(t, key('highlight-author'));
    expect(key('author-page'), findsOneWidget);
    await press(t, key('author-posts'));
    await press(t, key('author-entry-t0'));
    expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't0');
    expect(t.takeException(), isNull);
  });

  late _BoardSession session;
  late ProviderContainer scope;

  Future<void> mount(WidgetTester t, {bool demo = true}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    session = _BoardSession(DemoRepository(prefs))..demo = demo;
    await session.mutate('gh_join', {
      'p_birth': '1996-04-05',
      'p_avatar': 2,
      'p_alias': aliases[2],
    });
    await session.mutate('gh_publish', {
      'p_topic': 'life',
      'p_kind': 'story',
      'p_body': 'حكايتي الشخصية مع أول يوم سفر',
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(session),
          localStoreProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ghareebTheme(false),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                final me = ref.watch(communityProvider).asData?.value.me;
                if (me == null) return const SizedBox.shrink();
                return Column(
                  children: [
                    for (final id in ['m1', 'm5', me.id, 'missing'])
                      TextButton(
                        key: ValueKey('open-$id'),
                        onPressed: () => showAuthor(context, id),
                        child: Text(id),
                      ),
                    TextButton(
                      key: const ValueKey('suggested'),
                      onPressed: () =>
                          showAuthor(context, 'm1', fromDiscovery: true),
                      child: const Text('شبهك'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    scope = ProviderScope.containerOf(t.element(key('open-m1')), listen: false);
  }

  Future<void> refresh(WidgetTester t) async {
    await scope.read(communityProvider.notifier).refresh();
    await t.pumpAndSettle();
  }

  testWidgets(
    'Self, missing character and unapproved discovery links cannot open an author page',
    (t) async {
      await mount(t);
      final me = scope.read(communityProvider).requireValue.me!.id;
      for (final button in ['open-$me', 'open-missing', 'suggested']) {
        await press(t, key(button));
        expect(key('author-page'), findsNothing);
        expect(key('author-unavailable'), findsNothing);
      }
      await press(t, key('open-m1'));
      expect(key('author-entry-t0'), findsOneWidget);
      expect(find.textContaining('تفاصيل المقارنة'), findsNothing);
      expect(find.textContaining('حكايتي الشخصية'), findsNothing);
    },
  );

  testWidgets('A connected board cannot open the local character browser', (
    t,
  ) async {
    await mount(t, demo: false);
    await press(t, key('open-m1'));
    expect(key('author-page'), findsNothing);
    expect(key('author-entry-t0'), findsNothing);
  });

  testWidgets(
    'Blocking a thread owner removes replies from other authors in that thread',
    (t) async {
      await mount(t);
      await press(t, key('open-m5'));
      await press(t, key('author-replies'));
      expect(key('author-entry-t0-r1'), findsOneWidget);
      final command = scope.read(communityProvider.notifier);
      await command.block('m1', true);
      await t.pumpAndSettle();
      expect(key('author-entry-t0-r1'), findsNothing);
      await press(t, key('author-posts'));
      expect(key('author-entry-t3'), findsOneWidget);
      await command.block('m5', true);
      await t.pumpAndSettle();
      expect(key('author-entry-t3'), findsNothing);
      expect(key('author-unavailable'), findsOneWidget);
      await command.block('m5', false);
      await t.pumpAndSettle();
      expect(key('author-unavailable'), findsOneWidget);
      expect(key('author-entry-t3'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('block and unblock in one frame do not revive an author route', (
    t,
  ) async {
    await mount(t);
    await press(t, key('open-m1'));
    final controller = scope.read(communityProvider.notifier);
    await controller.block('m1', true);
    await controller.block('m1', false);
    await t.pumpAndSettle();
    expect(scope.read(communityProvider).requireValue.members, contains('m1'));
    expect(key('author-unavailable'), findsOneWidget);
    expect(key('author-entry-t0'), findsNothing);
  });

  testWidgets(
    'A viewer change permanently revokes an already-open author route',
    (t) async {
      await mount(t);
      await press(t, key('open-m1'));
      expect(key('author-entry-t0'), findsOneWidget);
      for (final switched in [true, false]) {
        session.changedOwner = switched;
        await refresh(t);
        expect(
          scope.read(communityProvider).requireValue.entries.containsKey('t0'),
          isTrue,
        );
        expect(key('author-unavailable'), findsOneWidget);
        expect(key('author-entry-t0'), findsNothing);
      }
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Discovery opt-out closes access through the recommendation even with posts still visible',
    (t) async {
      await mount(t);
      session.recommended = true;
      await refresh(t);
      await press(t, key('suggested'));
      expect(key('author-entry-t0'), findsOneWidget);
      session.recommended = false;
      await refresh(t);
      expect(
        scope.read(communityProvider).requireValue.entries.containsKey('t0'),
        isTrue,
      );
      expect(key('author-unavailable'), findsOneWidget);
      expect(key('author-entry-t0'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
