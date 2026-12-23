import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/compose.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';

import 'widget_helpers.dart';

class _Connected extends Fake implements CommunityRepository {
  _Connected(this.snapshot);
  final Json snapshot;
  @override
  bool get demo => false;
  @override
  Future<Json> load() async => snapshot;
}

void main() {
  setUpAll(loadFonts);
  final editor = key('anonymous-reply-editor');
  final field = key('post-body');
  final publish = key('publish');
  final toggle = key('reply-context-toggle');
  final quote = key('reply-context-text');
  final check = key('reply-context-check');
  Finder inside(Finder child) => find.descendant(of: editor, matching: child);

  ProviderContainer session(WidgetTester t) =>
      ProviderScope.containerOf(t.element(key('create')), listen: false);

  Future<bool> open(WidgetTester t, Community board, {bool anonymous = true}) =>
      compose(
        t.element(key('create')),
        parent: board.entries['t0']!,
        replyTo: 't0-r1',
        anonymousContext: anonymous,
      );

  void expectUnlabelled(Community board) {
    expect(editor, findsOneWidget);
    expect(inside(find.byType(PersonaAvatar)), findsNothing);
    for (final person in board.members.values) {
      expect(inside(find.textContaining(person.name)), findsNothing);
      expect(
        inside(find.bySemanticsLabel(RegExp(RegExp.escape(person.name)))),
        findsNothing,
      );
    }
  }

  testWidgets(
    'Both bylines stay hidden at 200% while a directed reply is published normally',
    (t) async {
      await launch(t, 320, scale: 2);
      final scope = session(t);
      final board = scope.read(communityProvider).requireValue;
      final target = board.entries['t0-r1']!;
      const saved = (body: 'فكرة للنقاش كله', topic: 'work', kind: 'reply');
      await scope.read(draftsProvider.notifier).save('t0', saved);
      await t.pumpAndSettle();
      final result = open(t, board);
      await t.pumpAndSettle();
      expectUnlabelled(board);
      expect(inside(find.text('ردّك هيظهر في النقاش بلقبك.')), findsOneWidget);
      expect(inside(find.text(target.body)), findsOneWidget);
      expect(t.widget<TextField>(field).controller!.text, isEmpty);
      expect(key('save-draft'), findsNothing);

      await press(t, toggle);
      expect(t.widget<Text>(quote).data, target.body);
      expect(inside(find.text(board.entries['t0']!.body)), findsOneWidget);
      const message = 'فكرة تغيير العرض مناسبة لوقتي، شكرًا.';
      await t.enterText(field, message);
      await t.pumpAndSettle();
      expectUnlabelled(board);
      expect(inside(check), findsOneWidget);
      await press(t, publish);
      expect(await result, isTrue);
      final sent = scope
          .read(communityProvider)
          .requireValue
          .replies['t0']!
          .last;
      expect(sent.authorId, board.me!.id);
      expect(sent.replyTo, target.id);
      expect(sent.body, message);
      expect(scope.read(draftsProvider)['t0'], saved);
      expect(editor, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Blocking revokes the expanded source and prevents a stale submit',
    (t) async {
      await launch(t, 390);
      final scope = session(t);
      final board = scope.read(communityProvider).requireValue;
      final target = board.entries['t0-r1']!;
      unawaited(open(t, board));
      await t.pumpAndSettle();
      await press(t, toggle);
      await t.enterText(field, 'هجرّب بكرة.');
      await t.pumpAndSettle();
      final stale = t.widget<FilledButton>(publish).onPressed!;
      await scope.read(communityProvider.notifier).block(target.authorId, true);
      await t.pumpAndSettle();
      expectUnlabelled(board);
      expect(inside(find.text(target.body)), findsNothing);
      expect(inside(find.text(board.entries['t0']!.body)), findsNothing);
      expect(check, findsNothing);
      expect(toggle, findsNothing);
      expect(t.widget<FilledButton>(publish).onPressed, isNull);
      stale();
      await t.pumpAndSettle();
      expect(
        scope
            .read(communityProvider)
            .requireValue
            .entries
            .values
            .any((e) => e.body == 'هجرّب بكرة.'),
        isFalse,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Closing an unlabelled editor has no effect on ordinary bylines',
    (t) async {
      await launch(t, 390);
      final board = session(t).read(communityProvider).requireValue;
      final first = open(t, board);
      await t.pumpAndSettle();
      await press(t, inside(find.byTooltip('إغلاق')));
      expect(await first, isFalse);
      unawaited(open(t, board, anonymous: false));
      await t.pumpAndSettle();
      expect(editor, findsNothing);
      final dialog = find.byType(Dialog);
      expect(
        find.descendant(of: dialog, matching: find.byType(PersonaAvatar)),
        findsOneWidget,
      );
      for (final member in [board.me!, board.members['m5']!]) {
        expect(
          find.descendant(of: dialog, matching: find.text(member.name)),
          findsOneWidget,
        );
      }
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Malformed or cross-thread requests do not open any editor', (
    t,
  ) async {
    await launch(t, 390);
    final board = session(t).read(communityProvider).requireValue;
    for (final (root, target) in <(String?, String?)>[
      (null, null),
      (null, 't0-r1'),
      ('t0', null),
      ('t0', 't1-r0'),
      ('t0', 'gone'),
    ]) {
      final result = compose(
        t.element(key('create')),
        parent: board.entries[root],
        replyTo: target,
        anonymousContext: true,
      );
      await t.pumpAndSettle();
      expect(field, findsNothing);
      expect(await result, isFalse);
    }
  });

  testWidgets('A connected board cannot silently open a labelled fallback', (
    t,
  ) async {
    final db = await launch(t, 390);
    final repository = _Connected(await db.load());
    final scope = ProviderContainer(
      overrides: [repositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(scope.dispose);
    final board = await scope.read(communityProvider.future);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: const MaterialApp(home: Scaffold()),
      ),
    );
    await t.pumpAndSettle();
    final result = compose(
      t.element(find.byType(Scaffold)),
      parent: board.entries['t0']!,
      replyTo: 't0-r1',
      anonymousContext: true,
    );
    await t.pumpAndSettle();
    expect(field, findsNothing);
    expect(await result, isFalse);
    expect(t.takeException(), isNull);
  });
}
