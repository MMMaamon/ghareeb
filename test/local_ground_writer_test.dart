import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/ground.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

const _source =
    'صاحبي اتأخر علينا تاني. وقّفت الكلام وقلت له قدّام الكل إن وقتنا مهم.';
const _agree = 'من حق اللي استنّى إن وقته يتقدّر.';
const _action =
    'هسأله على جنب إيه اللي عطّله، ونتفق نبدأ في معادنا المرة الجاية.';
const _pair = '$_agree\n\n$_action';
const _follow =
    'لسه شايف إن وقتنا مهم، بس التنبيه قدّام الناس أحرجه. هكلمه لوحدنا.';

class _Scenario {
  _Scenario(this.t);
  final WidgetTester t;
  final w = LocalWorld.seeded();
  late final root = w.uuid();
  late final reply = w.uuid();
  String get writer => w.examples.first;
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
    w.useExample(writer);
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

  Future<void> write(String id, {bool follow = false}) async {
    if (id != root && key('live-thread').evaluate().isEmpty) {
      await press('live-open-$root');
    }
    await press('live-menu-$id');
    await press('ways81-$id');
    await press('ground-write-$id');
    for (final name
        in follow ? ['ground-body'] : ['ground-agree', 'ground-action']) {
      expect(key(name), findsOneWidget);
      expect(t.widget<TextField>(key(name)).controller!.text, isEmpty);
    }
    expect(t.widget<Text>(key('ground-source')).data, _source);
    expect(key('ground-publish'), findsNothing);
    final editor = key('ground-editor');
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

  Future<void> input(String id, String text) async {
    final field = key(id);
    await t.ensureVisible(field);
    await t.pumpAndSettle();
    await t.enterText(field, text);
    await t.pumpAndSettle();
  }

  Future<void> preview({String agree = _agree, String action = _action}) async {
    await input('ground-agree', agree);
    await input('ground-action', action);
    await press('ground-preview');
  }

  Future<void> follow(String text) async {
    await input('ground-body', text);
    await press('ground-preview');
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
      'Review a point of agreement and a different action before publishing at $variant',
      (t) async {
        final s = _Scenario(t);
        await s.start(size: size, scale: scale, dark: dark);
        final before = s.w.posts.length;
        await s.preview(agree: '  $_agree ', action: ' $_action  ');
        final preview = key('ground-reviewed');
        for (final text in [
          'متفق معاك في',
          'هتصرّف بشكل مختلف',
          _agree,
          _action,
        ]) {
          expect(
            find.descendant(of: preview, matching: find.text(text)),
            findsOneWidget,
          );
        }
        expect(s.w.posts.length, before);
        await saveReview(t, 'local-ground-write-$variant');
        await s.press('ground-publish');
        expect(key('ground-editor'), findsNothing);
        expect(s.w.posts.length, before + 1);
        final turn = s.w.posts.values.last;
        expect(turn['body'], _pair);
        expect(turn['intent'], Ground.split.wire);
        expect(turn['parent_id'], s.root);
        expect(turn['reply_to'], isNull);
        expect(turn['author_id'], s.writer);
        await s.finish();
      },
    );
  }

  testWidgets(
    'The speaker can answer a response to their reply with their own perspective',
    (t) async {
      final s = _Scenario(t);
      await s.start(onReply: true);
      await s.preview();
      await s.press('ground-publish');
      final split = s.w.posts.values.last;
      expect(split['reply_to'], s.reply);
      await s.press('live-thread-back');
      await s.press('local-picker');
      await s.press('local-person-${s.author}');
      await s.press('live-open-${s.root}');
      await s.write(split['id'] as String, follow: true);
      expect(key('ground-split'), findsOneWidget);
      for (final text in [_source, _agree, _action, _pair, 'أ' * 601]) {
        await s.follow(text);
        expect(key('ground-error'), findsOneWidget);
        expect(key('ground-publish'), findsNothing);
      }
      await s.follow(_follow);
      await s.press('ground-publish');
      final row = s.w.posts.values.last;
      expect(row['author_id'], s.author);
      expect(row['intent'], Ground.follow.wire);
      expect(row['body'], _follow);
      expect(row['parent_id'], s.root);
      expect(row['reply_to'], split['id']);
      await s.finish();
    },
  );

  testWidgets(
    'Check passages separately and together, allow editing and discarding',
    (t) async {
      final s = _Scenario(t);
      await s.start();
      final before = s.w.posts.length;
      for (final (agree, action) in [
        ('تمام؟', _action),
        (_agree, 'أ' * 300),
        (_agree, _agree),
        ('ردّين في\nسطرين', _action),
        ('راسلني على person@example.com', _action),
        ('كان معاه 1234', '5678 هتكفي'),
        (_source, _action),
        (_agree, _source),
      ]) {
        await s.preview(agree: agree, action: action);
        expect(key('ground-error'), findsOneWidget, reason: '$agree | $action');
        expect(key('ground-publish'), findsNothing);
      }
      await s.preview();
      await s.press('ground-edit');
      expect(t.widget<TextField>(key('ground-agree')).controller!.text, _agree);
      expect(
        t.widget<TextField>(key('ground-action')).controller!.text,
        _action,
      );
      await s.press('ground-close');
      await s.press('live-confirm');
      expect(key('ground-editor'), findsNothing);
      expect(s.w.posts.length, before);
      expect(s.w.encode(), isNot(contains(_agree)));
      await s.finish();
    },
  );

  testWidgets('Withdrawn source revokes the preview before publishing', (
    t,
  ) async {
    final s = _Scenario(t);
    await s.start();
    await s.preview();
    final container = ProviderScope.containerOf(
      t.element(key('ground-editor')),
      listen: false,
    );
    s.w.useExample(s.author);
    s.w.mutate({'op': 'withdraw', 'post': s.root});
    s.w.useExample(s.writer);
    await container.read(liveProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(key('ground-revoked'), findsOneWidget);
    expect(key('ground-publish'), findsNothing);
    expect(key('ground-source'), findsNothing);
    expect(s.w.encode(), isNot(contains(_agree)));
    await s.finish();
  });
}
