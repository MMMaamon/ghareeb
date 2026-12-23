import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/impact/impact_picker.dart';
import 'package:ghareeb/impact/impact_summary.dart';
import 'package:ghareeb/scenarios/visibility.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'widget_helpers.dart';

final class _Store implements CommunityRepository {
  _Store({this.demo = true, this.summary = const []});

  @override
  final bool demo;
  final List<String> summary;
  final choices = <String, String>{};
  bool fail = false;

  @override
  Future<Json> load() async {
    Json member(String id) => {
      'id': id,
      'name': id,
      'avatar': 0,
      'points': 0,
      'created_at': '2026-12-17T00:00:00Z',
    };
    return {
      'me': member('me'),
      'members': [member('someone')],
      'posts': [
        for (final id in ['me', 'someone'])
          {
            'id': id,
            'author_id': id,
            'topic': 'life',
            'kind': 'story',
            'body': 'حكاية',
            'created_at': '2026-12-17T00:00:00Z',
            'helpful': 0,
            'voted': false,
          },
      ],
      'my_impacts': choices,
      'impact_summary': summary,
      'scenario': visibleScenario('2026-12-17', null, {}).toJson(),
    };
  }

  @override
  Future<void> mutate(String name, Json params) async {
    expect(name, 'gh_set_impact');
    if (fail) throw const CommunityError('gh_store');
    final key = params['p_target'] as String;
    final kind = params['p_kind'] as String?;
    if (kind == null) {
      choices.remove(key);
    } else {
      choices[key] = kind;
    }
  }
}

Future<void> _mount(WidgetTester t, _Store store) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(320, 680);
  t.platformDispatcher.textScaleFactorTestValue = 1.35;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(
    ProviderScope(
      overrides: [repositoryProvider.overrideWithValue(store)],
      child: MaterialApp(
        theme: ghareebTheme(false),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: const [
              ImpactPicker(target: ContentRef.post('me')),
              ImpactPicker(target: ContentRef.post('someone')),
              ImpactPicker(target: ContentRef.post('unavailable')),
              ImpactSummary(),
            ],
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  final open = key('impact-post:someone');

  testWidgets(
    'RTL sheet is labelled, dismissible, editable and reversible at 135%',
    (t) async {
      final store = _Store();
      await _mount(t, store);
      expect(find.text('كلامك أثّر فيّ'), findsOneWidget);
      expect(key('impact-post:me'), findsNothing);
      expect(key('impact-post:unavailable'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('كلامك أثّر فيّ')), findsOneWidget);
      await press(t, open);
      for (final kind in ImpactKind.values) {
        expect(find.bySemanticsLabel(RegExp(kind.label)), findsOneWidget);
      }
      await press(t, key('impact-choice-understood'));
      expect(store.choices, {'post:someone': 'understood'});
      expect(find.text('حسّيت إنك فاهمني'), findsOneWidget);
      await press(t, open);
      await press(t, find.byTooltip('إغلاق'));
      expect(store.choices, {'post:someone': 'understood'});
      await press(t, open);
      await press(t, key('impact-choice-relief'));
      expect(store.choices, {'post:someone': 'relief'});
      expect(find.text('ريّحتني'), findsOneWidget);
      await press(t, open);
      await press(t, key('impact-remove'));
      expect(store.choices, isEmpty);
      expect(find.text('كلامك أثّر فيّ'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('failed replacement leaves the persisted label visible', (
    t,
  ) async {
    final store = _Store()..fail = true;
    store.choices['post:someone'] = 'support';
    await _mount(t, store);
    await press(t, open);
    await press(t, key('impact-choice-laughter'));
    expect(find.textContaining('تعذّر الحفظ'), findsOneWidget);
    expect(find.text('وقفت جنبي'), findsOneWidget);
    expect(store.choices, {'post:someone': 'support'});
  });

  testWidgets('example remains separate from an empty private summary', (
    t,
  ) async {
    final store = _Store();
    await _mount(t, store);
    expect(find.text('لسه بنستنى تجارب أكتر'), findsOneWidget);
    expect(find.textContaining('ناس حسّوا إنك فهمتهم'), findsNothing);
    await press(t, find.text('مثال تجريبي'));
    expect(find.textContaining('ناس حسّوا إنك فهمتهم'), findsOneWidget);
    await press(t, find.text('إغلاق'));
    expect(find.textContaining('ناس حسّوا إنك فهمتهم'), findsNothing);
    expect(store.choices, isEmpty);
    expect(store.summary, isEmpty);
  });

  testWidgets(
    'connected mode shows meanings without example or device-only claims',
    (t) async {
      await _mount(t, _Store(demo: false, summary: ['understood', 'relief']));
      expect(find.text('ناس حسّوا إنك فهمتهم'), findsOneWidget);
      expect(find.text('كلامك ريّح ناس'), findsOneWidget);
      expect(find.text('مثال تجريبي'), findsNothing);
      await press(t, open);
      expect(find.textContaining('على جهازك بس'), findsNothing);
      await press(t, key('impact-choice-support'));
      expect(find.text('وقفت جنبي'), findsOneWidget);
    },
  );
}
