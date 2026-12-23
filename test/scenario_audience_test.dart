import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/scenarios/scenario.dart';
import 'package:ghareeb/scenarios/scenario_editor.dart';

import 'widget_helpers.dart';

/// Behaves like the connected UI without contacting a service. Inspect what
/// crosses the repository boundary, not just what is visible on screen.
class _ConnectedFixture implements CommunityRepository {
  _ConnectedFixture(this.source);
  final DemoRepository source;
  final answers = <Json>[];

  @override
  bool get demo => false;

  @override
  Future<Json> load() => source.load();

  @override
  Future<void> mutate(String name, Json params) async {
    if (name == 'gh_answer_scenario') answers.add(Json.of(params));
    await source.mutate(name, params);
  }
}

class _LocalFixture extends _ConnectedFixture {
  _LocalFixture(super.source);

  bool rootsOnly = false, locked = false;
  @override
  bool get demo => true;

  @override
  Future<Json> load() async {
    final data = await super.load();
    if (rootsOnly) {
      data['posts'] = (data['posts'] as List)
          .cast<Json>()
          .where((row) => row['parent_id'] == null)
          .toList();
    }
    if (locked) {
      data['scenario'] = {
        ...(data['scenario'] as Json),
        'mine': null,
        'others': <Json>[],
      };
    }
    return data;
  }
}

Future<_ConnectedFixture> _connected(WidgetTester t) async {
  final db = await launch(t, 320, scale: 1.35);
  final fixture = _ConnectedFixture(db);
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        repositoryProvider.overrideWithValue(fixture),
        localStoreProvider.overrideWithValue(db.prefs),
      ],
      child: const GhareebApp(),
    ),
  );
  await t.pumpAndSettle();
  return fixture;
}

void _checkAnonymous(WidgetTester t, ScenarioAnswer answer, String name) {
  final row = key(answer.id);
  expect(row, findsOneWidget);
  expect(find.descendant(of: row, matching: find.text(name)), findsNothing);
  expect(
    find.descendant(of: row, matching: find.byType(PersonaAvatar)),
    findsNothing,
  );
  expect(
    find.descendant(
      of: row,
      matching: find.bySemanticsLabel(RegExp(RegExp.escape(name))),
    ),
    findsNothing,
  );
  final menu = t.widget<PopupMenuButton<String>>(
    key('scenario-menu-${answer.id}'),
  );
  expect(menu.tooltip, isNot(contains(name)));
}

void main() {
  setUpAll(loadFonts);
  const privateText = 'كتابة خاصة للتفكير';

  testWidgets('Private draft is excluded from review and never sent', (
    t,
  ) async {
    final fixture = await _connected(t);
    await press(t, key('scenario-open'));
    await press(t, key('scenario-option-other'));
    await t.enterText(key('scenario-note'), privateText);
    await t.pumpAndSettle();
    expect(find.textContaining('حتى لو قافل'), findsOneWidget);
    expect(
      t.widget<CheckboxListTile>(key('scenario-share-note')).value,
      isFalse,
    );
    await press(t, key('scenario-preview'));
    expect(find.textContaining('حتى لو قافل'), findsOneWidget);
    expect(find.text(privateText), findsNothing);
    expect(find.textContaining('ومسح السبب'), findsOneWidget);
    await press(t, key('scenario-edit'));
    expect(
      t.widget<TextField>(key('scenario-note')).controller!.text,
      privateText,
    );
    await press(t, key('scenario-preview'));
    await press(t, key('scenario-confirm'));
    expect(fixture.answers.single['p_note'], '');
    expect(fixture.answers.toString(), isNot(contains(privateText)));
    final board = Community.fromJson(await fixture.load());
    final sample = board.scenario!.others.first;
    final scope = ProviderScope.containerOf(
      t.element(key(sample.id)),
      listen: false,
    );
    expect(scope.read(scenarioDraftProvider), isNull);
    final name = board.members[sample.authorId]!.name;
    _checkAnonymous(t, sample, name);
    expect(key('scenario-author-${sample.id}'), findsNothing);
    final reveal = key('scenario-reveal-${sample.id}');
    await press(t, reveal);
    expect(
      find.descendant(of: reveal, matching: find.text(name)),
      findsOneWidget,
    );
    await press(t, reveal);
    _checkAnonymous(t, sample, name);
    expect(t.takeException(), isNull);
  });

  testWidgets('Draft text can resume, sharing consent cannot', (t) async {
    final fixture = await _connected(t);
    await press(t, key('scenario-open'));
    await press(t, key('scenario-option-other'));
    await t.enterText(key('scenario-note'), privateText);
    await t.pumpAndSettle();
    final share = key('scenario-share-note');
    await press(t, share);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await press(t, key('scenario-open'));
    expect(t.widget<CheckboxListTile>(share).value, isFalse);
    expect(
      t.widget<TextField>(key('scenario-note')).controller!.text,
      privateText,
    );
    await press(t, share);
    await press(t, key('scenario-preview'));
    expect(find.textContaining('السبب هيظهر'), findsOneWidget);
    expect(find.text(privateText), findsOneWidget);
    expect(fixture.answers, isEmpty);
    await press(t, key('scenario-confirm'));
    expect(fixture.answers.single['p_note'], privateText);
    expect(t.takeException(), isNull);
  });

  testWidgets('Read related posts in one tap and return to the same reply', (
    t,
  ) async {
    final db = await launch(t, 390);
    final day = Community.fromJson(await db.load()).scenario!;
    await press(t, key('scenario-open'));
    expect(find.textContaining('الردود أمثلة خيالية'), findsOneWidget);
    await press(t, key('scenario-option-${day.scenario.options.keys.first}'));
    await t.enterText(key('scenario-note'), privateText);
    await t.pumpAndSettle();
    await press(t, key('scenario-preview'));
    expect(find.textContaining('الردود أمثلة خيالية'), findsOneWidget);
    await press(t, key('scenario-confirm'));
    final board = Community.fromJson(await db.load());
    expect(board.scenario!.mine!.note, isEmpty);
    final answers = board.scenario!.others;
    final sample = answers.first;
    final name = board.members[sample.authorId]!.name;
    _checkAnonymous(t, sample, name);
    expect(
      t.getTopLeft(key('challenge-${day.dayId}')).dy,
      greaterThan(t.getTopLeft(key(answers.last.id)).dy),
    );
    final more = key('scenario-author-${sample.id}');
    await press(t, more);
    expect(key('encounter-reader'), findsOneWidget);
    expect(find.text(name), findsNothing);
    expect(find.byType(PersonaAvatar), findsNothing);
    await press(t, key('encounter-reveal'));
    expect(key('author-page'), findsOneWidget);
    expect(find.text(name), findsWidgets);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text(name), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(key('author-page'), findsNothing);
    expect(more.hitTestable(), findsOneWidget);
    _checkAnonymous(t, sample, name);
    expect(t.takeException(), isNull);
  });
  testWidgets('Unlocking a profile is explicit even when only posts remain', (
    t,
  ) async {
    final db = await launch(t, 390);
    final fixture = _LocalFixture(db);
    await t.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          repositoryProvider.overrideWithValue(fixture),
          localStoreProvider.overrideWithValue(db.prefs),
        ],
        child: const GhareebApp(),
      ),
    );
    await t.pumpAndSettle();
    final container = ProviderScope.containerOf(
      t.element(key('create')),
      listen: false,
    );
    final controller = container.read(communityProvider.notifier);
    final day = container.read(communityProvider).requireValue.scenario!;
    await press(t, key('scenario-open'));
    await press(t, key('scenario-option-${day.scenario.options.keys.first}'));
    await press(t, key('scenario-preview'));
    await press(t, key('scenario-confirm'));
    final board = container.read(communityProvider).requireValue;
    final sample = board.scenario!.others.first;
    final more = key('scenario-author-${sample.id}');
    final name = board.members[sample.authorId]!.name;
    await press(t, more);
    expect(key('encounter-choice'), findsOneWidget);
    fixture.locked = true;
    await controller.refresh();
    await t.pumpAndSettle();
    expect(key('encounter-choice'), findsNothing);
    expect(key('encounter-unavailable'), findsOneWidget);
    fixture.locked = false;
    fixture.rootsOnly = true;
    await controller.refresh();
    await t.pumpAndSettle();
    expect(key('encounter-unavailable'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    _checkAnonymous(t, sample, name);
    expect(
      find.descendant(of: more, matching: find.text('اعرض اللقب والمشاركات')),
      findsOneWidget,
    );
    await press(t, more);
    expect(key('author-page'), findsOneWidget);
    expect(find.text(name), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
