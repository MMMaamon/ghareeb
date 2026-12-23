import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/highlights.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';

import 'widget_helpers.dart';

Json _member(String id) => {
  'id': id,
  'name': 'ثعلب فضولي',
  'avatar': 1,
  'points': 0,
  'created_at': '2026-01-01',
};

class _Board extends Fake implements CommunityRepository {
  String? owner = 'me';
  bool blocked = false;
  bool newer = false;

  @override
  Future<Json> load() async => {
    'me': owner == null ? null : _member(owner!),
    'members': [_member('fox')],
    'blocked': [if (blocked) _member('fox')],
    'posts': [
      for (final day in [1, if (newer) 2])
        <String, dynamic>{
          'id': 'p$day',
          'author_id': 'fox',
          'topic': 'work',
          'kind': 'ask',
          'body': 'سؤال عن الشغل',
          'created_at': '2026-01-0$day',
          'helpful': 0,
          'voted': false,
        },
    ],
  };
}

bool _seen(WidgetTester t, [String id = 'fox']) {
  final target = key('highlight-$id');
  final portrait = t.widget<HighlightPortrait>(
    find.descendant(of: target, matching: find.byType(HighlightPortrait)),
  );
  expect(
    t.widget<Semantics>(target).properties.value,
    portrait.seen ? 'شفتها في الجلسة دي' : null,
  );
  return portrait.seen;
}

void main() {
  setUpAll(loadFonts);

  testWidgets('The viewer marks just the authors opened, in the same order', (
    t,
  ) async {
    final demo = await launch(t, 390);
    final before = demo.prefs.getKeys();
    final start = t.getRect(key('highlight-m1'));
    expect(_seen(t, 'm1'), isFalse);
    // Tapping directly must not scroll either axis like ensureVisible does.
    await t.tap(key('highlight-m1'));
    await t.pumpAndSettle();
    await press(t, key('highlight-next'));
    await press(t, key('highlight-close'));
    expect(t.getRect(key('highlight-m1')), start);
    expect(_seen(t, 'm1'), isTrue);
    expect(_seen(t, 'm2'), isTrue);
    expect(_seen(t, 'm4'), isFalse);
    expect(demo.prefs.getKeys(), before);
  });

  late WidgetRef ref;
  late _Board board;
  Entry post([String id = 'p1']) =>
      ref.read(communityProvider).requireValue.entries[id]!;
  Future<void> refresh() => ref.read(communityProvider.notifier).refresh();

  Future<void> mount(WidgetTester t) async {
    board = _Board();
    await t.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(board)],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (_, current, _) {
                ref = current;
                return const Column(children: [CommunityHighlights()]);
              },
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('A new root clears the old mark, a normal refresh keeps it', (
    t,
  ) async {
    await mount(t);
    markHighlightSeen(ref, post());
    await refresh();
    await t.pumpAndSettle();
    expect(_seen(t), isTrue);
    board.newer = true;
    await refresh();
    markHighlightSeen(ref, post());
    await t.pumpAndSettle();
    expect(_seen(t), isFalse);
    markHighlightSeen(ref, post('p2'));
    await t.pumpAndSettle();
    expect(_seen(t), isTrue);
    board.newer = false;
    await refresh();
    await t.pumpAndSettle();
    expect(_seen(t), isFalse);
  });

  testWidgets('A block between frames discards the mark and pending preview', (
    t,
  ) async {
    await mount(t);
    final stale = post();
    markHighlightSeen(ref, stale);
    board.blocked = true;
    await refresh();
    board.blocked = false;
    await refresh();
    markHighlightSeen(ref, stale);
    await t.pumpAndSettle();
    expect(_seen(t), isFalse);
  });

  testWidgets(
    'Changing account, logout and switching repositories reset rings',
    (t) async {
      await mount(t);
      for (final owner in ['second', null]) {
        final stale = post();
        markHighlightSeen(ref, stale);
        board.owner = owner;
        await refresh();
        board.owner = 'me';
        await refresh();
        markHighlightSeen(ref, stale);
        await t.pumpAndSettle();
        expect(_seen(t), isFalse);
      }
      markHighlightSeen(ref, post());
      await t.pumpAndSettle();
      expect(_seen(t), isTrue);
      await mount(t);
      expect(_seen(t), isFalse);
    },
  );
}
