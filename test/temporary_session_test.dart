import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/home.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/privacy/demo_boundary.dart';
import 'package:ghareeb/privacy/trial_store.dart';
import 'package:ghareeb/field/sheet.dart';
import 'package:ghareeb/field/state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widget_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  test(
    'Trial lists are not shared and a late write cannot re-open a trial',
    () async {
      final a = TrialStore();
      final b = TrialStore();
      final ids = ['one'];
      await a.setStringList('ids', ids);
      ids.add('two');
      a.getStringList('ids')!.add('three');
      expect(a.getStringList('ids'), ['one']);
      expect(b.getKeys(), isEmpty);
      a.retire();
      expect(await a.setString('any', 'late'), isFalse);
      expect(a.getKeys(), isEmpty);
    },
  );

  Future<void> join(WidgetTester t) async {
    await t.enterText(key('birth'), '15041995');
    await press(t, key('enter'));
    expect(find.byType(Home), findsOneWidget);
    expect(key('temporary-badge'), findsOneWidget);
  }

  Future<void> end(WidgetTester t) async {
    await press(t, key('temporary-badge'));
    await press(t, key('confirm-session-change'));
  }

  ProviderContainer container(WidgetTester t) =>
      ProviderScope.containerOf(t.element(find.byType(Home)), listen: false);

  testWidgets('Starting a trial warns before clearing facilitator results', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    await t.pumpWidget(DemoBoundary(store: store));
    await t.pumpAndSettle();
    await t.enterText(key('birth'), '15041995');
    await press(t, key('enter'));
    final sheet = const FieldSheet.empty().mark(
      0,
      FieldTask.values.first,
      Rating.stuck,
    );
    container(t).read(fieldProvider.notifier).replace(sheet);
    await press(t, find.text('شخصيتي'));
    await press(t, key('change-session'));
    expect(find.textContaining('هيمسح نتائج سجل الميسّر'), findsOneWidget);
    await press(t, find.text('إلغاء'));
    expect(container(t).read(fieldProvider).code, sheet.code);
    await press(t, key('change-session'));
    await press(t, key('confirm-session-change'));
    await join(t);
    expect(container(t).read(fieldProvider).isEmpty, isTrue);
    await end(t);
    expect(container(t).read(fieldProvider).isEmpty, isTrue);
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets(
      'Temporary data isolated from owner on entry and exit at $width',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width, 880);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({
          'ghareeb.saved.me': ['t1'],
          'ghareeb.notebook.v1.me': 'private',
        });
        final store = await SharedPreferences.getInstance();
        final repo = DemoRepository(store);
        await repo.mutate('gh_join', {
          'p_birth': '1990-01-01',
          'p_alias': aliases[2],
          'p_avatar': 2,
        });
        final initial = {
          for (final key in store.getKeys()) key: store.get(key),
        };
        await t.pumpWidget(DemoBoundary(store: store));
        await t.pumpAndSettle();
        await press(t, find.text('شخصيتي'));
        final list = find
            .descendant(
              of: key('profile-list'),
              matching: find.byType(Scrollable),
            )
            .first;
        await t.scrollUntilVisible(
          key('change-session'),
          240,
          scrollable: list,
        );
        await press(t, key('change-session'));
        await press(t, key('confirm-session-change'));
        await join(t);
        final guest = container(t);
        final memory = guest.read(localStoreProvider);
        expect(memory, isA<TrialStore>());
        expect(memory.get('ghareeb.notebook.v1.me'), isNull);
        expect(guest.read(savedProvider), isEmpty);
        await guest.read(savedProvider.notifier).toggle('t2');
        await guest
            .read(communityProvider.notifier)
            .publish('work', 'ask', 'سؤال ضيف مؤقت');
        await t.pumpAndSettle();
        await press(t, find.text('شخصيتي'));
        expect(key('profile-notes'), findsNothing);
        expect(key('profile-look'), findsNothing);
        await press(t, key('temporary-badge'));
        await press(t, find.text('إلغاء'));
        expect(memory.getKeys(), isNotEmpty);
        await end(t);
        expect(memory.getKeys(), isEmpty);
        expect(container(t).read(localStoreProvider), same(store));
        expect(container(t).read(savedProvider), {'t1'});
        expect(container(t).read(communityProvider).requireValue.me!.avatar, 2);
        expect(find.text('سؤال ضيف مؤقت'), findsNothing);
        await store.reload();
        expect({
          for (final key in store.getKeys()) key: store.get(key),
        }, initial);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Trial-only launch cannot resume a previous participant or stored member',
    (t) async {
      await t.pumpWidget(const DemoBoundary.trial());
      await t.pumpAndSettle();
      for (var n = 0; n < 2; n++) {
        expect(key('birth'), findsOneWidget);
        expect(key('change-session'), findsNothing);
        await join(t);
        expect(container(t).read(savedProvider), isEmpty);
        await container(t).read(savedProvider.notifier).toggle('t1');
        await end(t);
      }
      expect(key('birth'), findsOneWidget);
    },
  );
}
