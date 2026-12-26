import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/circle.dart';
import 'package:ghareeb/data/passage.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/identity/expression.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

LiveState _read(WidgetTester t) => ProviderScope.containerOf(
  t.element(find.byKey(const ValueKey('live-home'), skipOffstage: false)),
  listen: false,
).read(liveProvider);

Future<LocalWorld> _mount(
  WidgetTester t,
  Size size,
  double scale,
  bool dark,
) async {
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
  if (captureReview) {
    await t.pumpWidget(const SizedBox.shrink());
    final c = t.element(find.byType(SizedBox));
    await t.runAsync(() async {
      for (final expression in Expression.values) {
        if (c.mounted) await precacheImage(AssetImage(expression.asset), c);
      }
      for (var i = 0; i < 8 && c.mounted; i++) {
        await precacheImage(AssetImage(PersonaAvatar.characterAsset(i)), c);
      }
    });
  }
  SharedPreferences.setMockInitialValues(nameless91);
  final world = LocalWorld.seeded();
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(nameless: true, temporary: true, world: world),
    ),
  );
  await t.pumpAndSettle();
  return world;
}

Future<void> _press(WidgetTester t, String id) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final scroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await t.scrollUntilVisible(
      target,
      140,
      scrollable: scroll.first,
      maxScrolls: 15,
    );
    await t.pumpAndSettle();
  }
  expect(target, findsOneWidget, reason: id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .45);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _react(WidgetTester t, String id, String kind) async {
  await _press(t, 'live-impact-$id');
  await _press(t, 'direct70-$id-$kind');
  expect(key('private70-$id'), findsNothing);
}

Future<void> _part(WidgetTester t, String id) async {
  await _press(t, 'live-menu-$id');
  await _press(t, 'ways81-$id');
  await _press(t, 'passage-write-$id');
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets(
      'One tap on a private reaction, then a public sentence reply to the exact comment $variant',
      (t) async {
        final world = await _mount(t, size, scale, dark);
        final board = _read(t).board!;
        final root = board.threads.first;
        final comment = board.replies[root.id]!.single;
        final count = world.posts.length;
        final reactions = world.impacts.length;
        String prefix(String item) => 'portion70-${comment.id}-inline-$item';
        await _react(t, root.id, 'understood');
        expect(
          _read(t).board!.myImpacts['post:${root.id}'],
          ImpactKind.understood,
        );
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        await saveReview(t, 'local-strip70-$variant');
        await _react(t, root.id, 'support');
        expect(
          _read(t).board!.myImpacts['post:${root.id}'],
          ImpactKind.support,
        );
        await _react(t, root.id, 'support');
        expect(_read(t).board!.myImpacts['post:${root.id}'], isNull);
        expect(world.impacts.length, reactions);
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        await _press(t, 'live-open-${root.id}');
        await _react(t, comment.id, 'understood');
        expect(
          _read(t).board!.myImpacts['reply:${comment.id}'],
          ImpactKind.understood,
        );
        expect(world.posts.length, count);
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        await _part(t, comment.id);
        expect(key('pick70-${comment.id}-0'), findsOneWidget);
        expect(key(prefix('publish')), findsNothing);
        await saveReview(t, 'local-portion70-$variant');
        await _press(t, 'pick70-${comment.id}-0');
        final lines = splitPassages(comment.body);
        expect(t.widget<Text>(key('part70-${comment.id}')).data, lines.first);
        await t.enterText(key(prefix('words')), lines.first);
        await t.pumpAndSettle();
        await _press(t, prefix('check'));
        expect(key(prefix('warning')), findsOneWidget);
        const words =
            'لما حد بيقول لي لأ، بحاول أسأله مرة واحدة هو محتاج إيه بدل ما أقرّر له.';
        await t.enterText(key(prefix('words')), words);
        await t.pumpAndSettle();
        await _press(t, 'change70-${comment.id}');
        await _press(t, 'pick70-${comment.id}-1');
        expect(
          t.widget<TextField>(key(prefix('words'))).controller!.text,
          words,
        );
        await _press(t, prefix('style-relate'));
        await _press(t, prefix('check'));
        expect(t.widget<Text>(key(prefix('preview'))).data, words);
        expect(t.widget<Text>(key('part70-${comment.id}')).data, lines.last);
        expect(
          find.textContaining(board.members[comment.authorId]!.name),
          findsNothing,
        );
        await saveReview(t, 'local-note70-$variant');
        await _press(t, prefix('publish'));
        expect(world.posts.length, count + 1);
        final sent = world.posts.values.singleWhere((r) => r['body'] == words);
        expect(sent['parent_id'], root.id);
        expect(sent['reply_to'], comment.id);
        expect(sent['passage'], 1);
        expect(sent['intent'], 'relate');
        expect(sent.values.contains(lines.last), isFalse);
        expect(sent.values.contains(comment.body), isFalse);
        expect(sent.values.contains(root.body), isFalse);
        await _press(t, 'portion-sent70-${comment.id}');
        expect(key('live-thread-entry-${sent['id']}'), findsOneWidget);
        expect(key('passage-quote-${sent['id']}'), findsOneWidget);
        await _press(t, 'passage-quote-${sent['id']}');
        expect(key('live-thread-entry-${comment.id}'), findsOneWidget);
        await _finish(t);
      },
    );
  }

  testWidgets(
    'Editing a preview, changing a line and replying to the post never targets a reply',
    (t) async {
      final w = await _mount(t, const Size(390, 844), 1, false);
      final root = _read(t).board!.threads.first;
      String prefix(String part) => 'portion70-${root.id}-inline-$part';
      await _part(t, root.id);
      await _press(t, 'pick70-${root.id}-0');
      await t.enterText(key(prefix('words')), 'رقمي ٠١٢٣٤٥٦٧٨٩');
      await t.pumpAndSettle();
      await _press(t, prefix('check'));
      expect(key(prefix('warning')), findsOneWidget);
      expect(key(prefix('publish')), findsNothing);
      const text = 'الموقف ده فكّرني بأبويا، كان بيحب يختار بنفسه.';
      await t.enterText(key(prefix('words')), text);
      await t.pumpAndSettle();
      await _press(t, prefix('check'));
      await _press(t, prefix('edit'));
      await _press(t, 'change70-${root.id}');
      await _press(t, 'pick70-${root.id}-2');
      await _press(t, prefix('check'));
      await _press(t, prefix('publish'));
      final latest = w.posts.values.singleWhere((r) => r['body'] == text);
      expect(latest['parent_id'], root.id);
      expect(latest['passage'], 2);
      expect(latest['reply_to'], isNull);
      await _finish(t);
    },
  );

  testWidgets(
    'Block during preview retires exact editor and no published turn survives',
    (t) async {
      final world = await _mount(t, const Size(390, 844), 1, false);
      final board = _read(t).board!;
      final root = board.threads.first;
      final reply = board.replies[root.id]!.single;
      await _press(t, 'live-open-${root.id}');
      await _part(t, reply.id);
      await _press(t, 'pick70-${reply.id}-0');
      const text = 'أنا ساعات بيصعب عليا أسيب حد واقف، حتى لو مش محتاج.';
      await t.enterText(key('portion70-${reply.id}-inline-words'), text);
      await t.pumpAndSettle();
      await _press(t, 'portion70-${reply.id}-inline-check');
      expect(key('portion70-${reply.id}-inline-publish'), findsOneWidget);
      final scope = ProviderScope.containerOf(
        t.element(key('live-thread')),
        listen: false,
      );
      await scope.read(liveProvider.notifier).send('block', {
        'member': reply.authorId,
        'enabled': true,
      });
      await t.pumpAndSettle();
      expect(key('portion70-${reply.id}-inline-publish'), findsNothing);
      expect(find.text(text), findsNothing);
      expect(world.posts.values.any((e) => e['body'] == text), isFalse);
      await _finish(t);
    },
  );
  for (final (width, scale, dark) in [
    (320, 1.35, false),
    (390, 1.0, false),
    (390, 1.0, true),
    (1280, 1.0, false),
  ]) {
    final variant = '$width-${dark ? "dark" : "light"}';
    testWidgets(
      'A gesture leads to this author in another conversation $variant',
      (t) async {
        final w = await _mount(
          t,
          Size(width.toDouble(), width == 320 ? 640 : 844),
          scale,
          dark,
        );
        final original = _read(t).board!;
        final post = original.threads.first;
        final id = post.id;
        final pair = CircleIndex(original).anotherExchange(post)!;
        final count = w.posts.length;
        final alias = original.members[post.authorId]!.name;
        final second = original.members[pair.source.authorId]!.name;
        final initial = w.impacts.length;
        // The gestures stay closed until the reader asks for them.
        final strip = key('private70-$id');
        expect(strip, findsNothing);
        await _press(t, 'live-impact-$id');
        await Scrollable.ensureVisible(t.element(strip), alignment: .49);
        await t.pumpAndSettle();
        for (final kind in ImpactKind.values) {
          final button = key('direct70-$id-${kind.name}');
          expect(button, findsOneWidget);
          final r = t.getRect(button);
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(width.toDouble()));
          expect(r.height, greaterThanOrEqualTo(44));
          final face = t.widget<ExpressionFace>(
            find.descendant(of: button, matching: find.byType(ExpressionFace)),
          );
          expect(face.expression, kind.expression);
        }
        await _press(t, 'direct70-$id-laughter');
        expect(strip, findsNothing);
        expect(key('impact-explain92-$id'), findsOneWidget);
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        await _press(t, 'live-impact-$id');
        expect(key('other79-$id'), findsOneWidget);
        expect(w.impacts.length, initial + 1);
        expect(_read(t).board!.myImpacts['post:$id'], ImpactKind.laughter);
        await _press(t, 'other79-$id');
        final example = key('exchange79-$id-${pair.reply.id}');
        expect(example, findsOneWidget);
        expect(
          find.descendant(of: example, matching: find.textContaining(alias)),
          findsNothing,
        );
        expect(
          find.descendant(of: example, matching: find.textContaining(second)),
          findsNothing,
        );
        expect(key('circle-context-${pair.source.id}'), findsOneWidget);
        await Scrollable.ensureVisible(t.element(example), alignment: .52);
        await t.pumpAndSettle();
        await saveReview(t, 'moment79-$variant');
        if (width == 390 && !dark) {
          await _press(t, 'other79-thread-$id');
          expect(key('live-thread-entry-${pair.reply.id}'), findsOneWidget);
          expect(find.textContaining(alias), findsNothing);
          await _press(t, 'live-thread-back');
          expect(example, findsOneWidget);
          await _press(t, 'explain79-$id');
          expect(key('live-effect-editor'), findsOneWidget);
          for (final kind in ImpactKind.values) {
            expect(
              t
                  .widget<ChoiceChip>(key('live-effect-kind-${kind.name}'))
                  .selected,
              isFalse,
            );
          }
          expect(key('live-effect-publish'), findsNothing);
          await _press(t, 'live-effect-editor-close');
          expect(example, findsOneWidget);
        }
        await _press(t, 'other79-profile-$id');
        expect(key('spotlight-open-${pair.reply.id}'), findsOneWidget);
        expect(find.textContaining(alias), findsNothing);
        expect(find.textContaining(second), findsNothing);
        expect(w.posts, hasLength(count));
        expect(w.impacts.length, initial + 1);
        await _finish(t);
      },
    );
  }
}
