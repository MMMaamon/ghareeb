import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/check_in.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

const _source = 'بعد الزعل بعت لصاحبي إني مستعد أسمعه، وسيبت له وقت يردّ.';
const _ask =
    'افتكرت كلامك عن صاحبك. إنت عامل إيه دلوقتي؟ لو حابب تحكي أنا سامعك.';
const _update = 'اختار معاد يناسبه واتقابلنا. سمعت كلامه للآخر قبل ما أتكلم.';

class _Scenario {
  _Scenario(this.t);
  final WidgetTester t;
  final w = LocalWorld.seeded();
  late final root = w.uuid();
  late final reply = w.uuid();
  String get asker => w.examples.first;
  String get author => w.examples[1];

  Future<void> start({
    Size size = const Size(1040, 1080),
    double scale = 1,
    bool dark = false,
    bool onReply = false,
  }) async {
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
      final ctx = t.element(find.byType(SizedBox));
      await t.runAsync(() async {
        for (var i = 0; i < 8; i++) {
          if (!ctx.mounted) return;
          await precacheImage(AssetImage(PersonaAvatar.characterAsset(i)), ctx);
        }
      });
    }
    SharedPreferences.setMockInitialValues({});
    w.useExample(onReply ? w.examples[2] : author);
    w.mutate({
      'op': 'publish',
      'id': root,
      'topic': 'relations',
      'kind': 'story',
      'body': onReply ? 'زعلنا من بعض. إزاي نرجع نتكلم؟' : _source,
    });
    if (onReply) {
      w.useExample(author);
      w.mutate({
        'op': 'publish',
        'id': reply,
        'topic': 'relations',
        'kind': 'reply',
        'parent': root,
        'body': _source,
      });
    }
    w.useExample(asker);
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('review-screen'),
        child: LocalPlayground(temporary: true, world: w),
      ),
    );
    await t.pumpAndSettle();
    await write(onReply ? reply : root);
  }

  Future<void> press(String id) async {
    final target = key(id);
    if (target.evaluate().isEmpty && id.startsWith('live-menu-')) {
      final feed = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      await t.scrollUntilVisible(
        target,
        180,
        scrollable: feed.first,
        maxScrolls: 12,
      );
      await t.pumpAndSettle();
    }
    expect(target, findsOneWidget, reason: id);
    if (target.hitTestable().evaluate().isEmpty) {
      await Scrollable.ensureVisible(t.element(target), alignment: .5);
      await t.pumpAndSettle();
    }
    expect(target.hitTestable(), findsOneWidget, reason: id);
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<void> write(String id) async {
    if (id != root && key('live-thread').evaluate().isEmpty) {
      await press('live-open-$root');
    }
    await press('live-menu-$id');
    await press('ways81-$id');
    await press('care-write-$id');
    expect(key('care-body'), findsOneWidget);
    expect(t.widget<TextField>(key('care-body')).controller!.text, isEmpty);
    expect(t.widget<Text>(key('care-source')).data, _source);
    expect(key('care-publish'), findsNothing);
    final editor = key('care-editor');
    for (final member in w.members.values) {
      expect(
        find.descendant(
          of: editor,
          matching: find.text(member['name'] as String),
        ),
        findsNothing,
      );
    }
  }

  Future<void> preview(String body) async {
    await t.ensureVisible(key('care-body'));
    await t.pumpAndSettle();
    await t.enterText(key('care-body'), body);
    await t.pumpAndSettle();
    await press('care-preview');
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

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets(
      'Preview a local check-in on a post before publishing at $variant',
      (t) async {
        final s = _Scenario(t);
        await s.start(size: size, scale: scale, dark: dark);
        final before = s.w.posts.length;
        await s.preview('  $_ask  ');
        expect(t.widget<Text>(key('care-reviewed')).data, _ask);
        expect(s.w.posts.length, before);
        await saveReview(t, 'local-care-write-$variant');
        await s.press('care-publish');
        expect(key('care-editor'), findsNothing);
        expect(s.w.posts.length, before + 1);
        final question = s.w.posts.values.last;
        expect(question['body'], _ask);
        expect(question['intent'], CheckIn.ask.wire);
        expect(question['parent_id'], s.root);
        expect(question['reply_to'], isNull);
        expect(question['author_id'], s.asker);
        await s.finish();
      },
    );
  }

  testWidgets(
    'The exact reply author can share an update directed to the question',
    (t) async {
      final s = _Scenario(t);
      await s.start(onReply: true);
      await s.preview(_ask);
      await s.press('care-publish');
      final question = s.w.posts.values.last;
      expect(question['reply_to'], s.reply);
      await s.press('live-thread-back');
      await s.press('local-picker');
      await s.press('local-person-${s.author}');
      await s.press('live-open-${s.root}');
      await s.write(question['id'] as String);
      expect(t.widget<Text>(key('care-question')).data, _ask);
      await s.preview(_source);
      expect(key('care-error'), findsOneWidget);
      await s.preview(_update);
      await s.press('care-publish');
      final row = s.w.posts.values.last;
      expect(row['author_id'], s.author);
      expect(row['intent'], CheckIn.update.wire);
      expect(row['body'], _update);
      expect(row['parent_id'], s.root);
      expect(row['reply_to'], question['id']);
      await s.finish();
    },
  );

  testWidgets('Screening, editing and discarding never post the draft', (
    t,
  ) async {
    final s = _Scenario(t);
    await s.start();
    final before = s.w.posts.length;
    for (final invalid in [
      'تمام؟',
      'أ' * 601,
      'راسلني على person@example.com',
      _source,
    ]) {
      await s.preview(invalid);
      expect(key('care-error'), findsOneWidget);
      expect(key('care-publish'), findsNothing);
    }
    await s.preview(_ask);
    await s.press('care-edit');
    expect(t.widget<TextField>(key('care-body')).controller!.text, _ask);
    await s.press('care-close');
    await s.press('live-confirm');
    expect(key('care-editor'), findsNothing);
    expect(s.w.posts.length, before);
    expect(s.w.encode(), isNot(contains(_ask)));
    await s.finish();
  });

  testWidgets('Withdrawn source revokes the local preview before publishing', (
    t,
  ) async {
    final s = _Scenario(t);
    await s.start();
    await s.preview(_ask);
    final container = ProviderScope.containerOf(
      t.element(key('care-editor')),
      listen: false,
    );
    s.w.useExample(s.author);
    s.w.mutate({'op': 'withdraw', 'post': s.root});
    s.w.useExample(s.asker);
    await container.read(liveProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(key('care-revoked'), findsOneWidget);
    expect(key('care-publish'), findsNothing);
    expect(key('care-source'), findsNothing);
    expect(s.w.encode(), isNot(contains(_ask)));
    await s.finish();
  });
}
