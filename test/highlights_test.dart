import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/highlights.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

class _Session implements CommunityRepository {
  _Session(this.db);
  final DemoRepository db;
  bool expired = false;
  bool empty = false;

  @override
  bool get demo => true;

  @override
  Future<Json> load() async {
    final board = await db.load();
    // Even stale posts in a signed-out response must never fill the strip.
    if (expired) board['me'] = null;
    if (empty) board['posts'] = <Json>[];
    return board;
  }

  @override
  Future<void> mutate(String name, Json params) => db.mutate(name, params);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  late _Session session;
  late ProviderContainer scope;

  Future<void> mount(
    WidgetTester t, {
    bool compact = false,
    List<Widget> leading = const [],
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = compact
        ? const Size(320, 640)
        : const Size(1280, 900);
    t.platformDispatcher.textScaleFactorTestValue = compact ? 1.35 : 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    session = _Session(DemoRepository(prefs));
    await session.mutate('gh_join', {
      'p_birth': '1996-04-05',
      'p_avatar': 2,
      'p_alias': aliases[2],
    });
    await session.mutate('gh_publish', {
      'p_topic': 'work',
      'p_kind': 'story',
      'p_body': 'مشاركتي الشخصية في أول يوم شغل',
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
          theme: ghareebTheme(compact),
          home: Scaffold(
            body: Column(children: [CommunityHighlights(leading: leading)]),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    scope = ProviderScope.containerOf(
      t.element(find.byType(CommunityHighlights)),
      listen: false,
    );
  }

  Finder title(String id) {
    final entry = scope.read(communityProvider).requireValue.entries[id]!;
    return find.textContaining(
      entry.body.split('\n').first,
      findRichText: true,
    );
  }

  testWidgets(
    'A shortcut shares the portrait footprint and stays when no posts are visible',
    (t) async {
      const shortcut = SizedBox.expand(key: ValueKey('shortcut'));
      await mount(t, compact: true, leading: const [shortcut]);
      final tile = key('shortcut');
      final fox = key('highlight-m1');
      final cat = key('highlight-m2');
      final size = t.getSize(tile);
      expect(t.getSize(fox), size);
      expect(size.height, greaterThan(size.width));
      expect(t.getRect(tile).left, greaterThan(t.getRect(fox).right));
      expect(t.getRect(fox).left, greaterThan(t.getRect(cat).right));
      expect(t.getRect(cat).left, greaterThanOrEqualTo(0));
      session.empty = true;
      await scope.read(communityProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(tile, findsOneWidget);
      expect(fox, findsNothing);
      expect(cat, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'One highlight per other author, latest root first, opens the matching thread',
    (t) async {
      await mount(t);
      expect(key('highlight-me'), findsNothing);
      expect(key('highlight-m4'), findsOneWidget);
      expect(
        t.getCenter(key('highlight-m1')).dx,
        greaterThan(t.getCenter(key('highlight-m2')).dx),
      );
      await press(t, key('highlight-m4'));
      expect(key('highlights-viewer'), findsOneWidget);
      // This author also wrote an older root and several replies.
      expect(title('t2'), findsWidgets);
      expect(title('t8'), findsNothing);
      await press(t, key('highlight-thread'));
      expect(t.widget<ThreadPage>(find.byType(ThreadPage)).id, 't2');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('highlights-viewer'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'RTL swipes, keyboard, manual controls and close at large text size',
    (t) async {
      await mount(t, compact: true);
      expect(
        t.getSize(key('highlight-m1')).shortestSide,
        greaterThanOrEqualTo(48),
      );
      await press(t, key('highlight-m1'));
      expect(
        Directionality.of(t.element(key('highlights-viewer'))),
        TextDirection.rtl,
      );
      expect(title('t0'), findsWidgets);
      await press(t, key('highlight-next'));
      expect(title('t1'), findsWidgets);
      await press(t, key('highlight-previous'));
      expect(title('t0'), findsWidgets);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pumpAndSettle();
      expect(title('t1'), findsWidgets);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pumpAndSettle();
      expect(title('t0'), findsWidgets);
      await t.fling(key('highlights-viewer'), const Offset(130, 0), 650);
      await t.pumpAndSettle();
      expect(title('t1'), findsWidgets);
      await press(t, key('highlight-close'));
      expect(key('highlights-viewer'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Overflow arrow reaches the last character and returns to the first',
    (t) async {
      await mount(t);
      t.view.physicalSize = const Size(500, 780);
      await t.pumpAndSettle();
      final last = key('highlight-m3').hitTestable();
      final first = key('highlight-m1').hitTestable();
      expect(first, findsOneWidget);
      expect(last, findsNothing);
      await press(t, key('highlight-page'));
      expect(last, findsOneWidget);
      await press(t, key('highlight-page'));
      expect(first, findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Reader saves the current post and navigates by RTL edges without a timer',
    (t) async {
      await mount(t, compact: true);
      await press(t, key('highlight-m1'));
      final bookmark = key('highlight-bookmark');
      expect(t.getSize(bookmark).shortestSide, greaterThanOrEqualTo(48));
      await press(t, bookmark);
      expect(scope.read(savedProvider), {'t0'});
      expect(t.widget<IconButton>(bookmark).isSelected, isTrue);
      final stage = t.getRect(key('highlight-body'));
      await t.tapAt(stage.centerLeft + const Offset(14, 0));
      await t.pumpAndSettle();
      expect(title('t1'), findsWidgets);
      expect(t.widget<IconButton>(bookmark).isSelected, isFalse);
      await t.tapAt(stage.center);
      await t.pump(const Duration(seconds: 20));
      expect(title('t1'), findsWidgets);
      await press(t, bookmark);
      await t.tapAt(stage.centerRight - const Offset(14, 0));
      await t.pumpAndSettle();
      expect(title('t0'), findsWidgets);
      await press(t, bookmark);
      expect(scope.read(savedProvider), {'t1'});
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('A stale bookmark control cannot save a blocked author', (
    t,
  ) async {
    await mount(t);
    await press(t, key('highlight-m1'));
    final save = t.widget<IconButton>(key('highlight-bookmark')).onPressed!;
    await scope.read(communityProvider.notifier).block('m1', true);
    await t.pumpAndSettle();
    expect(key('highlight-bookmark'), findsNothing);
    save();
    await t.pumpAndSettle();
    expect(scope.read(savedProvider), isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('Blocking while open removes the post and the highlight', (
    t,
  ) async {
    await mount(t);
    final original = title('t0');
    await press(t, key('highlight-m1'));
    expect(original, findsWidgets);
    await scope.read(communityProvider.notifier).block('m1', true);
    await t.pumpAndSettle();
    expect(original, findsNothing);
    expect(key('highlight-m1'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'An expired session cannot show stale posts or enter their thread',
    (t) async {
      await mount(t);
      final original = title('t0');
      await press(t, key('highlight-m1'));
      expect(original, findsWidgets);
      session.expired = true;
      await scope.read(communityProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(original, findsNothing);
      expect(key('highlight-thread'), findsNothing);
      expect(key('highlight-m1'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
