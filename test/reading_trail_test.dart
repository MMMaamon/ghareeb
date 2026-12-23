import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/home.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/models.dart';

import 'widget_helpers.dart';

WidgetRef _home(WidgetTester t) =>
    t.state<ConsumerState<Home>>(find.byType(Home)).ref;

Entry _entry(WidgetTester t, String id) =>
    _home(t).read(communityProvider).requireValue.entries[id]!;

ScrollController _scroll(WidgetTester t) => t
    .widget<ListView>(
      find
          .descendant(
            of: find.byType(ThreadPage),
            matching: find.byType(ListView),
          )
          .first,
    )
    .controller!;

Future<void> _close(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
  expect(find.byType(ThreadPage, skipOffstage: false), findsNothing);
}

Future<double> _read(WidgetTester t, String id, {bool reverse = false}) async {
  unawaited(ThreadPage.openEntry(t.element(key('create')), _entry(t, id)));
  await t.pumpAndSettle();
  if (reverse) {
    await press(t, find.byTooltip('ترتيب الردود'));
    await press(t, find.text('الأحدث'));
  }
  final scroll = _scroll(t);
  scroll.jumpTo(scroll.position.maxScrollExtent);
  await t.pumpAndSettle();
  final offset = scroll.offset;
  expect(offset, greaterThan(64));
  await _close(t);
  return offset;
}

void main() {
  setUpAll(loadFonts);

  testWidgets('Reading trail resumes the exact order and offset in one tap', (
    t,
  ) async {
    await launch(t, 390);
    final offset = await _read(t, 't0', reverse: true);
    final post = _entry(t, 't0');
    final context = t.element(key('create'));
    unawaited(ThreadPage.resumeReading(context, post));
    unawaited(ThreadPage.resumeReading(context, post));
    await t.pumpAndSettle();
    expect(find.byType(ThreadPage, skipOffstage: false), findsOneWidget);
    expect(key('thread-continue'), findsNothing);
    expect(_scroll(t).offset, closeTo(offset, 1));
    await press(t, find.byTooltip('أول النقاش'));
    expect(find.text('الأحدث'), findsOneWidget);
    await _close(t);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'The newest checkpoint moves first and removal is independent of bookmarks',
    (t) async {
      await launch(t, 320, scale: 1.5);
      final ref = _home(t);
      await ref.read(savedProvider.notifier).setSaved('t0', true);
      await _read(t, 't0');
      await _read(t, 't1');
      final trail = ref.read(readingTrailProvider);
      expect(trail, ['t1', 't0']);
      expect(() => trail.clear(), throwsUnsupportedError);
      await _read(t, 't0');
      expect(ref.read(readingTrailProvider), ['t0', 't1']);
      ThreadPage.forgetReading(ref, 't0');
      expect(ref.read(readingTrailProvider), ['t1']);
      ThreadPage.clearReading(ref);
      expect(ref.read(readingTrailProvider), isEmpty);
      expect(ref.read(savedProvider), {'t0'});
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'A forgotten or hidden checkpoint cannot resume even after unblock',
    (t) async {
      await launch(t, 390);
      final ref = _home(t);
      final post = _entry(t, 't0');
      Future<void> cannotResume(Entry entry) async {
        unawaited(ThreadPage.resumeReading(t.element(key('create')), entry));
        await t.pumpAndSettle();
        expect(find.byType(ThreadPage), findsNothing);
      }

      await cannotResume(post);
      await _read(t, 't0');
      await cannotResume(_entry(t, 't0-r0'));
      ThreadPage.forgetReading(ref, post.id);
      await cannotResume(post);
      await _read(t, 't0');
      final controller = ref.read(communityProvider.notifier);
      await controller.block(post.authorId, true);
      await controller.block(post.authorId, false);
      await t.pumpAndSettle();
      expect(ref.read(readingTrailProvider), isEmpty);
      await cannotResume(post);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Focused reply links leave recency and the previous anchor alone',
    (t) async {
      await launch(t, 390);
      final offset = await _read(t, 't0');
      unawaited(
        ThreadPage.openEntry(t.element(key('create')), _entry(t, 't0-r2')),
      );
      await t.pumpAndSettle();
      await _close(t);
      expect(_home(t).read(readingTrailProvider), ['t0']);
      unawaited(
        ThreadPage.resumeReading(t.element(key('create')), _entry(t, 't0')),
      );
      await t.pumpAndSettle();
      expect(_scroll(t).offset, closeTo(offset, 1));
      expect(key('thread-continue'), findsNothing);
    },
  );
}
