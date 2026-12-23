import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/impact/impact_picker.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/scenarios/scenario.dart';

import 'widget_helpers.dart';

class _Store implements CommunityRepository {
  @override
  bool get demo => true;
  String viewer = 'me', author = 'a', parent = 'p', day = '2026-12-17';
  bool blocked = false, locked = false;
  final writes = <Json>[];

  @override
  Future<Json> load() async {
    Json member(String id) => {
      'id': id,
      'name': id,
      'avatar': 0,
      'points': 0,
      'created_at': '2026-12-17T00:00:00Z',
    };
    Json post(String id, String by, [String? root]) => {
      'id': id,
      'author_id': by,
      'parent_id': root,
      'topic': 'work',
      'kind': 'story',
      'body': 'نص تجريبي',
      'helpful': 0,
      'voted': false,
      'created_at': '2026-12-17T00:00:00Z',
    };
    final prompt = scenarioForDay(day);
    ScenarioAnswer answer(String by) => ScenarioAnswer(
      dayId: day,
      authorId: by,
      scenarioId: prompt.id,
      optionId: prompt.options.keys.first,
    );
    return {
      'me': member(viewer),
      'members': [member('a'), member('b')],
      if (blocked) 'blocked': [member('a')],
      'posts': [post('p', 'a'), post('other', 'b'), post('r', author, parent)],
      'scenario': ScenarioDay(
        dayId: day,
        scenario: prompt,
        mine: locked ? null : answer(viewer),
        others: [answer(author)],
      ).toJson(),
      if (viewer != 'me') 'my_impacts': {'post:p': 'relief'},
    };
  }

  @override
  Future<void> mutate(String name, Json params) async {
    expect(name, 'gh_set_impact');
    writes.add(params);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  late _Store store;
  late ProviderContainer scope;
  Future<void> mount(WidgetTester t, ContentRef target) async {
    store = _Store();
    await t.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(store)],
        child: MaterialApp(
          home: Scaffold(
            body: Center(child: ImpactPicker(target: target)),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    scope = ProviderScope.containerOf(
      t.element(find.byType(ImpactPicker)),
      listen: false,
    );
  }

  Future<void> refresh() => scope.read(communityProvider.notifier).refresh();

  Future<void> revoked(WidgetTester t) async {
    await t.pumpAndSettle();
    expect(find.text('المشاركة لم تعد متاحة.'), findsOneWidget);
    expect(key('impact-choice-support'), findsNothing);
    expect(key('impact-remove'), findsNothing);
    await press(t, find.byTooltip('إغلاق'));
    expect(store.writes, isEmpty);
    expect(t.takeException(), isNull);
  }

  testWidgets('reused content IDs do not expose the next account’s selection', (
    t,
  ) async {
    await mount(t, const ContentRef.post('p'));
    await press(t, key('impact-post:p'));
    store.viewer = 'someone-else';
    await refresh();
    await revoked(t);
    await press(t, key('impact-post:p'));
    expect(key('impact-remove'), findsOneWidget);
    await press(t, key('impact-remove'));
    expect(store.writes.single['p_target'], 'post:p');
    expect(store.writes.single['p_kind'], isNull);
  });

  testWidgets('changing repository revokes the sheet even for identical IDs', (
    t,
  ) async {
    await mount(t, const ContentRef.post('p'));
    await press(t, key('impact-post:p'));
    final replacement = _Store();
    scope.updateOverrides([repositoryProvider.overrideWithValue(replacement)]);
    await revoked(t);
    expect(replacement.writes, isEmpty);
  });

  testWidgets(
    'a hidden parent invalidates a reply even after immediate unblock',
    (t) async {
      await mount(t, const ContentRef.reply('r'));
      store.author = 'b';
      await refresh();
      await t.pumpAndSettle();
      await press(t, key('impact-reply:r'));
      store.blocked = true;
      await refresh();
      store.blocked = false;
      await refresh();
      await revoked(t);
      await press(t, key('impact-reply:r'));
      await press(t, key('impact-choice-support'));
      expect(store.writes.single['p_target'], 'reply:r');
    },
  );

  testWidgets(
    'a reply moved under another root cannot use the original sheet',
    (t) async {
      await mount(t, const ContentRef.reply('r'));
      await press(t, key('impact-reply:r'));
      store.parent = 'other';
      await refresh();
      await revoked(t);
    },
  );

  testWidgets(
    'a queued tap cannot write to a replacement author before repaint',
    (t) async {
      await mount(t, const ContentRef.reply('r'));
      await press(t, key('impact-reply:r'));
      final choose = t
          .widget<TextButton>(key('impact-choice-support'))
          .onPressed!;
      store.author = 'b';
      await refresh();
      choose();
      await t.pumpAndSettle();
      expect(store.writes, isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  for (final relock in [true, false]) {
    testWidgets('today must remain unlocked and current, relock=$relock', (
      t,
    ) async {
      await mount(t, const ContentRef.scenario('2026-12-17:a'));
      await press(t, key('impact-scenario:2026-12-17:a'));
      if (relock) {
        store.locked = true;
      } else {
        store.day = '2026-12-18';
      }
      await refresh();
      await revoked(t);
    });
  }

  testWidgets(
    'wrong target types never open and an unrelated refresh keeps a valid sheet',
    (t) async {
      await mount(t, const ContentRef.reply('p'));
      expect(key('impact-reply:p'), findsNothing);
      await mount(t, const ContentRef.post('r'));
      expect(key('impact-post:r'), findsNothing);
      await mount(t, const ContentRef.scenario('2026-12-17:a'));
      await press(t, key('impact-scenario:2026-12-17:a'));
      await refresh();
      await press(t, key('impact-choice-perspective'));
      expect(store.writes.single, {
        'p_target': 'scenario:2026-12-17:a',
        'p_kind': 'perspective',
      });
    },
  );
}
