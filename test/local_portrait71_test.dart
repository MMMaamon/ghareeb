import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

Future<void> _tap(WidgetTester t, String id) async {
  final target = key(id);
  expect(target, findsOneWidget, reason: id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .4);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _mount(WidgetTester t, LocalWorld world) async {
  SharedPreferences.setMockInitialValues({});
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(temporary: true, world: world),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

Future<void> _profileOf(WidgetTester t, String question) async {
  if (key('opinion-home').evaluate().isEmpty) {
    await t.scrollUntilVisible(
      key('opinion-home'),
      140,
      scrollable: find
          .descendant(
            of: find.byType(RefreshIndicator),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first,
      maxScrolls: 18,
    );
    await t.pumpAndSettle();
  }
  await _tap(t, 'opinion-home');
  await _tap(t, 'opinion-open-$question');
  await _tap(t, 'opinion-profile-$question');
}

void main() {
  setUpAll(loadReviewFonts);
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Compare confirmed followups from two speakers, then change format $variant',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        t.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
        final w = LocalWorld.seeded();
        await _mount(t, w);
        final scope = ProviderScope.containerOf(
          t.element(key('live-home')),
          listen: false,
        );
        final board = scope.read(liveProvider).board!;
        final entries = board.entries;
        final rows = entries.values
            .where(
              (e) =>
                  e.authorId == w.viewer &&
                  w.posts[e.id]?['intent'] == 'echoCheck',
            )
            .toList();
        expect(rows.length, 2);
        final prompts = rows
            .map((e) => entries[e.replyTo ?? e.parent]!)
            .toList();
        final speakers = prompts
            .map((e) => board.members[e.authorId]!)
            .toList();
        expect(speakers.first.id, isNot(speakers.last.id));
        expect(rows.first.parent, isNot(rows.last.parent));
        await _tap(t, 'nav-portrait67');
        expect(key('portrait-compare71'), findsOneWidget);
        if (size.width < 360) {
          await Scrollable.ensureVisible(
            t.element(key('portrait-compare71')),
            alignment: .45,
          );
          await t.pumpAndSettle();
        }
        await saveReview(t, 'local-people71-$variant');
        await _tap(t, 'portrait-compare71');
        expect(find.text('فهمتك صح؟'), findsOneWidget);
        for (var i = 0; i < 2; i++) {
          final row = rows[i];
          final prompt = prompts[i];
          final answer = entries.values.singleWhere(
            (e) => e.replyTo == row.id && e.authorId == speakers[i].id,
          );
          final panel = key('compare71-row-${row.id}');
          expect(panel, findsOneWidget);
          for (final turn in [prompt, row, answer]) {
            expect(
              find.descendant(of: panel, matching: find.text(turn.body)),
              findsOneWidget,
            );
          }
          expect(find.textContaining(speakers[i].name), findsNothing);
        }
        await saveReview(t, 'local-compare71-$variant');
        await _tap(t, 'compare71-mask');
        for (final member in speakers) {
          expect(find.textContaining(member.name), findsWidgets);
        }
        await _tap(t, 'compare71-next');
        for (final member in speakers) {
          expect(find.textContaining(member.name), findsNothing);
        }
        final voices = entries.values
            .where((e) => e.authorId == w.viewer && e.isVoice)
            .toList();
        expect(voices.length, 2);
        for (final e in voices) {
          expect(key('compare71-reply-${e.id}'), findsOneWidget);
        }
        await saveReview(t, 'local-another71-$variant');
        await _tap(t, 'compare71-next');
        final exact = rows.first;
        await _tap(t, 'compare71-reply-${exact.id}');
        expect(key('live-thread-entry-${exact.id}'), findsOneWidget);
        await _tap(t, 'live-thread-back');
        expect(key('compare71'), findsOneWidget);
        final id = speakers.first.id;
        for (final value in [true, false]) {
          await scope.read(liveProvider.notifier).send('block', {
            'member': id,
            'enabled': value,
          });
          await t.pumpAndSettle();
          expect(key('compare71-unavailable'), findsOneWidget);
          expect(find.text(exact.body), findsNothing);
        }
        await _finish(t);
      },
    );
  }
  testWidgets(
    'A profile reveal does not reveal either speaker or imply a response',
    (t) async {
      final w = LocalWorld.seeded();
      final booking = w.posts.values.singleWhere(
        (e) => (e['body'] as String).contains('أعزمه إزاي'),
      );
      await _mount(t, w);
      final scope = ProviderScope.containerOf(
        t.element(key('live-home')),
        listen: false,
      );
      final board = scope.read(liveProvider).board!;
      final member = board.members[booking['author_id']]!;
      final replies = board.entries.values
          .where(
            (e) =>
                e.authorId == member.id &&
                w.posts[e.id]?['intent'] == 'rethink',
          )
          .toList();
      expect(replies.length, 2);
      await _profileOf(t, booking['id'] as String);
      await _tap(t, 'live-profile-reveal');
      expect(find.textContaining(member.name), findsWidgets);
      await _tap(t, 'portrait-compare71');
      expect(find.text('راجعت رأيي'), findsOneWidget);
      expect(find.textContaining(member.name), findsNothing);
      for (final row in replies) {
        final prompt = board.entries[row.replyTo]!;
        expect(key('compare71-quote-${prompt.id}'), findsOneWidget);
        expect(key('compare71-reply-${row.id}'), findsOneWidget);
        expect(
          find.textContaining(board.members[prompt.authorId]!.name),
          findsNothing,
        );
      }
      expect(find.textContaining('ورجع ردّ'), findsNothing);
      await _tap(t, 'compare71-mask');
      expect(find.textContaining(member.name), findsWidgets);
      await _tap(t, 'compare71-back');
      expect(key('live-profile-name'), findsOneWidget);
      await _finish(t);
    },
  );
  testWidgets('Another writer responding to a check cannot supply the return', (
    t,
  ) async {
    final w = LocalWorld.seeded();
    final unrelated = w.posts.values.singleWhere(
      (e) => e['intent'] == 'echoConfirm',
    );
    final outsider = w.posts.values.singleWhere(
      (e) => e['intent'] == 'support',
    )['author_id'];
    unrelated['author_id'] = outsider;
    unrelated['intent'] = 'relate';
    await _mount(t, w);
    await _tap(t, 'nav-portrait67');
    await _tap(t, 'portrait-compare71');
    expect(key('compare71-reply-${unrelated["reply_to"]}'), findsOneWidget);
    expect(find.text(unrelated['body'] as String), findsNothing);
    await _finish(t);
  });
  for (final samePeer in [true, false]) {
    testWidgets(
      'Comparison requires different people and roots, same peer $samePeer',
      (t) async {
        final w = LocalWorld.seeded();
        final checks = w.posts.values
            .where(
              (e) => e['intent'] == 'echoCheck' && e['author_id'] == w.viewer,
            )
            .toList();
        final nested = checks.singleWhere((e) => e['reply_to'] != null);
        final other = checks.singleWhere((e) => e['reply_to'] == null);
        final source = w.posts[nested['reply_to']]!;
        if (samePeer) {
          w.posts[other['parent_id']]!['author_id'] = source['author_id'];
        } else {
          other['parent_id'] = nested['parent_id'];
          other['reply_to'] = source['reply_to'];
          other['topic'] = nested['topic'];
        }
        final keep = <String>{};
        void visit(Object? id) {
          if (id is! String || !keep.add(id)) return;
          final entry = w.posts[id]!;
          for (final link in ['parent_id', 'reply_to', 'quote_id']) {
            visit(entry[link]);
          }
        }

        for (final e in checks) {
          visit(e['id']);
        }
        w.posts.removeWhere((id, _) => !keep.contains(id));
        await _mount(t, w);
        await _tap(t, 'nav-portrait67');
        expect(key('portrait-compare71'), findsNothing);
        expect(key('spotlight-tab-0'), findsOneWidget);
        await _finish(t);
      },
    );
  }
}
