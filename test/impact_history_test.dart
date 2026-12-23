import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/impact/history.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

class _Board implements CommunityRepository {
  @override
  bool demo = true;
  String? owner = 'self';
  bool locked = false;
  String day = dayIdFor(DateTime.now());
  Set<String> blocked = {};
  final choices = <String, String>{
    'post:p': 'relief',
    'reply:r': 'perspective',
    'post:mine': 'laughter',
    'reply:lost': 'understood',
    'reply:noparent': 'laughter',
    'post:r': 'support',
    'post:blocked': 'laughter',
    'reply:blocked-parent': 'relief',
    'post:missing': 'laughter',
  };

  @override
  Future<Json> load() async {
    Json person(String id) => {
      'id': id,
      'name': id == 'root' ? 'بطريق مسافر' : 'ثعلب فضولي',
      'avatar': 2,
      'points': 444,
      'created_at': '2026-10-01T00:00:00Z',
    };
    Json item(String id, String author, String body, [String? parent]) => {
      'id': id,
      'author_id': author,
      'topic': 'work',
      'kind': 'story',
      'body': body,
      'created_at': parent == null
          ? '2026-11-01T01:00:00Z'
          : '2026-11-02T02:00:00Z',
      'parent_id': parent,
      'helpful': 123,
      'voted': false,
    };
    return {
      'me': owner == null ? null : person(owner!),
      'members': [person('root'), person('friend'), person('banned')],
      'blocked': [person('banned'), for (final id in blocked) person(id)],
      'posts': [
        item('p', 'root', 'منشور ظاهر'),
        item('r', 'friend', 'رد ظاهر', 'p'),
        item('mine', 'self', 'كلامي'),
        item('blocked', 'banned', 'كلام محظور'),
        item('blocked-parent', 'friend', 'تحت محظور', 'blocked'),
        item('noparent', 'friend', 'يتيم', 'missing'),
        item('unmarked', 'friend', 'من غير تقدير'),
      ],
      'my_impacts': Json.from(choices),
      'scenario': {
        'day_id': day,
        'scenario': scenarios.first.toJson(),
        if (!locked)
          'mine': {
            'day_id': day,
            'author_id': owner,
            'option_id': 'change',
            'note': 'سر شخصي',
          },
        'others': [
          {
            'day_id': day,
            'author_id': 'friend',
            'option_id': 'ask',
            'note': 'تعليل خاص',
          },
          {'day_id': day, 'author_id': 'banned', 'option_id': 'pair'},
        ],
      },
    };
  }

  @override
  Future<void> mutate(String name, Json params) async {
    expect(name, 'gh_set_impact');
    final target = params['p_target'] as String;
    final kind = params['p_kind'] as String?;
    if (kind == null) {
      choices.remove(target);
    } else {
      choices[target] = kind;
    }
  }
}

Future<CommunityController> _mount(
  WidgetTester t,
  _Board board, {
  bool dark = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(320, 840);
  t.platformDispatcher.textScaleFactorTestValue = 1.35;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final store = await SharedPreferences.getInstance();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(board),
        localStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp(
        theme: ghareebTheme(dark),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Scaffold(body: Center(child: ImpactHistoryButton())),
      ),
    ),
  );
  await t.pumpAndSettle();
  final controller = ProviderScope.containerOf(
    t.element(find.byType(ImpactHistoryButton)),
    listen: false,
  ).read(communityProvider.notifier);
  if (board.owner != null && board.demo) {
    await press(t, key('impact-history-open'));
  }
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  testWidgets(
    'history uses only visible content with matching target type and never my own words',
    (t) async {
      final board = _Board();
      final controller = await _mount(t, board, dark: true);
      expect(find.text('منشور ظاهر'), findsOneWidget);
      expect(find.text('رد ظاهر'), findsOneWidget);
      expect(
        t.getTopLeft(find.text('رد ظاهر')).dy,
        lessThan(t.getTopLeft(find.text('منشور ظاهر')).dy),
      );
      for (final text in [
        'من غير تقدير',
        'كلامي',
        'كلام محظور',
        'تحت محظور',
        'يتيم',
        '444',
        '123',
        'friend',
        'root',
      ]) {
        expect(find.text(text), findsNothing);
      }
      board.blocked = {'root'};
      await controller.refresh();
      await t.pumpAndSettle();
      expect(find.text('رد ظاهر'), findsNothing);
      expect(find.text('منشور ظاهر'), findsNothing);
      expect(key('impact-history-empty'), findsOneWidget);
      await press(t, key('impact-history-back'));
      expect(key('impact-history-open'), findsOneWidget);
    },
  );

  testWidgets(
    'only unlocked and current daily choices are shown, without personal notes',
    (t) async {
      final board = _Board();
      board.choices
        ..clear()
        ..addAll({
          'scenario:${board.day}:friend': 'laughter',
          'scenario:${board.day}:banned': 'relief',
        });
      final controller = await _mount(t, board);
      expect(find.text(scenarios.first.options['ask']!), findsOneWidget);
      expect(find.text(scenarios.first.options['pair']!), findsNothing);
      expect(find.text('سر شخصي'), findsNothing);
      expect(find.text('تعليل خاص'), findsNothing);
      board.locked = true;
      await controller.refresh();
      await t.pumpAndSettle();
      expect(key('impact-history-empty'), findsOneWidget);
      board.locked = false;
      board.day = '2025-01-03';
      board.choices['scenario:${board.day}:friend'] = 'support';
      await controller.refresh();
      await t.pumpAndSettle();
      expect(key('impact-history-empty'), findsOneWidget);
    },
  );

  testWidgets(
    'filter and edit use the existing picker, then removal updates the list',
    (t) async {
      final board = _Board();
      await _mount(t, board);
      await press(t, key('impact-history-filter'));
      await press(t, key('impact-history-kind-perspective'));
      expect(find.text('رد ظاهر'), findsOneWidget);
      expect(find.text('منشور ظاهر'), findsNothing);
      await press(t, key('impact-reply:r'));
      await press(t, key('impact-choice-understood'));
      expect(board.choices['reply:r'], 'understood');
      expect(key('impact-history-reset'), findsOneWidget);
      await press(t, key('impact-history-reset'));
      expect(find.text('منشور ظاهر'), findsOneWidget);
      await press(t, key('impact-reply:r'));
      await press(t, key('impact-remove'));
      expect(board.choices.containsKey('reply:r'), isFalse);
      expect(find.text('رد ظاهر'), findsNothing);
      expect(find.text('منشور ظاهر'), findsOneWidget);
    },
  );

  testWidgets(
    'history keeps aliases and avatars hidden until a deliberate reveal',
    (t) async {
      final board = _Board();
      final scenario = 'scenario:${board.day}:friend';
      board.choices[scenario] = 'support';
      await _mount(t, board);
      for (final target in [scenario, 'reply:r', 'post:p']) {
        final card = key('impact-history-item-$target');
        await t.ensureVisible(card);
        await t.pumpAndSettle();
        expect(find.byType(PersonaAvatar), findsNothing);
        expect(find.text('ثعلب فضولي'), findsNothing);
        expect(find.text('بطريق مسافر'), findsNothing);
        expect(
          find.descendant(
            of: key('impact-history-author-$target'),
            matching: find.text('اعرض اللقب والمشاركات'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: card,
            matching: find.text('اللقب هيظهر جوّه النقاش'),
          ),
          target == scenario ? findsNothing : findsOneWidget,
        );
      }
    },
  );

  testWidgets(
    'author view opens from history without replacing the current list',
    (t) async {
      await _mount(t, _Board());
      await press(t, key('impact-history-author-reply:r'));
      expect(key('author-page'), findsOneWidget);
      expect(find.text('سر شخصي'), findsNothing);
      await press(t, key('author-close'));
      expect(key('impact-history-page'), findsOneWidget);
      expect(find.text('رد ظاهر'), findsOneWidget);
    },
  );

  testWidgets(
    'the original discussion opens with the appreciated reply in focus',
    (t) async {
      await _mount(t, _Board());
      await press(t, key('impact-history-thread-reply:r'));
      final thread = t.widget<ThreadPage>(find.byType(ThreadPage));
      expect(thread.id, 'p');
      expect(thread.focusReplyId, 'r');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await press(t, key('impact-history-thread-post:p'));
      expect(
        t.widget<ThreadPage>(find.byType(ThreadPage)).focusReplyId,
        isNull,
      );
    },
  );

  testWidgets(
    'changing members revokes the route even if the previous profile returns',
    (t) async {
      final board = _Board();
      final controller = await _mount(t, board);
      board.owner = 'other';
      await controller.refresh();
      await t.pumpAndSettle();
      expect(find.text('انتهت الجلسة.'), findsOneWidget);
      board.owner = 'self';
      await controller.refresh();
      await t.pumpAndSettle();
      expect(find.text('رد ظاهر'), findsNothing);
      expect(key('impact-history-filter'), findsNothing);
    },
  );

  testWidgets('connected repositories have no local history shortcut', (
    t,
  ) async {
    await _mount(t, _Board()..demo = false);
    expect(key('impact-history-open'), findsNothing);
  });
  testWidgets('there is no shortcut before choosing a local identity', (
    t,
  ) async {
    await _mount(
      t,
      _Board()
        ..owner = null
        ..locked = true,
    );
    expect(key('impact-history-open'), findsNothing);
  });
}
