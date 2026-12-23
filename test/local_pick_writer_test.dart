import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

const _body = 'اختلفنا على القرار. سبت صاحبي يكمّل وبعدين سألته عن اللي مقلقه.';
const _why = 'قبل كده كنت بستعجل في الرد. سؤالي المرّة دي خلّاني أفهمه.';
const _newer = 'رجعت أفكّر في السؤال لما اتكلمنا تاني.';

class _Writer {
  _Writer(this.t);
  final WidgetTester t;
  final world = LocalWorld.seeded();
  late final root = world.uuid();
  late final reply = world.uuid();
  String get me => world.examples.first;
  late final ProviderContainer scope;

  Future<void> press(String id) async {
    final target = key(id);
    expect(target, findsOneWidget, reason: id);
    if (target.hitTestable().evaluate().isEmpty) {
      await Scrollable.ensureVisible(t.element(target), alignment: .5);
      await t.pumpAndSettle();
    }
    expect(target.hitTestable(), findsOneWidget, reason: id);
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<void> start({bool onReply = false}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1080, 1180);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    if (onReply) world.useExample(world.examples[2]);
    world.mutate({
      'op': 'publish',
      'id': root,
      'topic': 'relations',
      'kind': 'story',
      'body': onReply
          ? 'قرار الشغل عامل مشكلة بيني وبين صاحبي. أفتح الموضوع إزاي؟'
          : _body,
    });
    if (onReply) {
      world.useExample(me);
      world.mutate({
        'op': 'publish',
        'id': reply,
        'topic': 'relations',
        'kind': 'reply',
        'parent': root,
        'body': _body,
      });
    }
    await t.pumpWidget(LocalPlayground(temporary: true, world: world));
    await t.pumpAndSettle();
    scope = ProviderScope.containerOf(
      t.element(key('live-home')),
      listen: false,
    );
    if (onReply) await press('live-open-$root');
    final source = onReply ? reply : root;
    await press('live-menu-$source');
    await press('story-write-$source');
    expect(key('story-writer'), findsOneWidget);
    expect(key('story-submit'), findsNothing);
    expect(t.widget<TextField>(key('story-note')).controller!.text, isEmpty);
    expect(
      find.descendant(of: key('story-writer'), matching: find.text(_body)),
      findsOneWidget,
    );
    for (final member in world.members.values) {
      expect(
        find.descendant(
          of: key('story-writer'),
          matching: find.text(member['name'] as String),
        ),
        findsNothing,
      );
    }
  }

  Future<void> preview(String text) async {
    await t.ensureVisible(key('story-note'));
    await t.pumpAndSettle();
    await t.enterText(key('story-note'), text);
    await t.pumpAndSettle();
    await press('story-preview');
  }

  Future<void> expectRevoked() async {
    await scope.read(liveProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(key('story-revoked'), findsOneWidget);
    expect(key('story-submit'), findsNothing);
    expect(find.text(_why), findsNothing);
    expect(world.encode(), isNot(contains(_why)));
  }

  Future<void> finish() async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    expect(t.takeException(), isNull);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  for (final length in [0, 6, 180]) {
    testWidgets(
      'The optional reason accepts $length characters after trimming',
      (t) async {
        final s = _Writer(t);
        await s.start();
        final count = s.world.posts.length;
        final note = 'ك' * length;
        await s.preview('  $note  ');
        expect(key('story-submit'), findsOneWidget);
        expect(s.world.picks.where((p) => p['author'] == s.me), isEmpty);
        await s.press('story-submit');
        expect(key('story-writer'), findsNothing);
        final pick = s.world.picks.singleWhere((p) => p['author'] == s.me);
        expect(pick['post'], s.root);
        expect(pick['note'], note);
        expect(pick['lens'], 'everyday');
        expect(s.world.posts, hasLength(count));
        expect(s.world.posts[s.root]!['body'], _body);
        await s.finish();
      },
    );
  }

  testWidgets(
    'Reject short, overlong, copied or identifying reasons before review',
    (t) async {
      final s = _Writer(t);
      await s.start();
      for (final invalid in [
        'أ' * 5,
        'أ' * 181,
        '  $_body  ',
        'راسلني على person@example.com',
        'كلّمني على ١٢٣٤٥٦٧٨٩',
        'رابط للصورة https://example.com',
      ]) {
        await s.preview(invalid);
        expect(key('story-error'), findsOneWidget, reason: invalid);
        expect(key('story-submit'), findsNothing);
      }
      expect(s.world.picks.where((p) => p['author'] == s.me), isEmpty);
      await s.finish();
    },
  );

  testWidgets(
    'Revising keeps the draft local and confirming discard clears it',
    (t) async {
      final s = _Writer(t);
      await s.start();
      await s.press('story-lens-difference');
      await s.preview(_why);
      expect(find.text(_why), findsOneWidget);
      await s.press('story-revise');
      expect(t.widget<TextField>(key('story-note')).controller!.text, _why);
      expect(
        t.widget<ChoiceChip>(key('story-lens-difference')).selected,
        isTrue,
      );
      await s.press('story-close');
      await s.press('live-confirm');
      expect(key('story-writer'), findsNothing);
      expect(s.world.encode(), isNot(contains(_why)));
      expect(s.world.picks.where((p) => p['author'] == s.me), isEmpty);
      await s.finish();
    },
  );

  testWidgets(
    'A reply author can curate only their turn inside another person’s discussion',
    (t) async {
      final s = _Writer(t);
      await s.start(onReply: true);
      await s.press('story-lens-difference');
      await s.preview(_why);
      await s.press('story-submit');
      final pick = s.world.picks.singleWhere((p) => p['author'] == s.me);
      expect(pick['post'], s.reply);
      expect(pick['lens'], 'difference');
      expect(pick['note'], _why);
      expect(s.world.posts[s.reply]!['parent_id'], s.root);
      await s.press('live-menu-${s.root}');
      expect(key('story-write-${s.root}'), findsNothing);
      await s.finish();
    },
  );

  testWidgets('Withdrawing the source revokes an open story preview', (
    t,
  ) async {
    final s = _Writer(t);
    await s.start();
    await s.preview(_why);
    expect(key('story-submit'), findsOneWidget);
    s.world.mutate({'op': 'withdraw', 'post': s.root});
    await s.expectRevoked();
    expect(s.world.picks.where((p) => p['author'] == s.me), isEmpty);
    await s.finish();
  });

  testWidgets(
    'A newer selection of the same post cannot be overwritten by an old preview',
    (t) async {
      final s = _Writer(t);
      await s.start();
      await s.preview(_why);
      expect(key('story-submit'), findsOneWidget);
      s.world.mutate({
        'op': 'pick',
        'post': s.root,
        'lens': 'retry',
        'note': _newer,
      });
      await s.expectRevoked();
      expect(
        s.world.picks.singleWhere((p) => p['post'] == s.root)['note'],
        _newer,
      );
      await s.finish();
    },
  );
}
