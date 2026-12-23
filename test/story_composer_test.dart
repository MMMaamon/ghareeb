import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, launch, press;

const _situation = 'حد معانا حاول يتكلم واتقاطع مرتين.';
const _action = 'وقفت الكلام وسألته لو يحب يكمّل.';
const _followUp = 'قال إنه يفضّل نتكلم لوحدنا، فاستنيت لحد ما خلصنا.';
const _story = '$_situation\n\n$_action\n\n$_followUp';

Future<void> _start(WidgetTester t) async {
  await press(t, key('quick-story'));
  await press(t, key('story-open'));
}

Future<void> _answer(WidgetTester t) async {
  await t.enterText(key('story-situation'), _situation);
  await t.enterText(key('story-action'), _action);
  await t.pumpAndSettle();
}

String _body(WidgetTester t) =>
    t.widget<TextField>(key('post-body')).controller!.text;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  final review = key('story-review');
  for (final (size, scale, dark) in const [
    (Size(390, 844), 1.0, false),
    (Size(1280, 900), 1.0, false),
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, true),
    (Size(320, 640), 2.0, true),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Story prompts stay private and editable at $variant', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      await t.enterText(key('birth'), '15041995');
      await press(t, key('enter'));
      await _start(t);
      final prefs = await SharedPreferences.getInstance();
      final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      for (final field in [
        'story-situation',
        'story-action',
        'story-follow-up',
      ]) {
        expect(
          t.widget<TextField>(key(field)).enableIMEPersonalizedLearning,
          isFalse,
        );
      }
      expect(key('save-draft'), findsNothing);
      expect(key('translate-draft'), findsNothing);
      expect(key('publish'), findsNothing);
      await _answer(t);
      await t.enterText(key('story-follow-up'), _followUp);
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      await Scrollable.ensureVisible(t.element(key('story-cancel')));
      await t.pumpAndSettle();
      if (scale != 2) await saveReview(t, 'story-composer-$variant');
      await press(t, review);
      expect(key('story-composer'), findsNothing);
      expect(_body(t), _story);
      await press(t, key('compose-preview'));
      expect(key('post-preview'), findsOneWidget);
      await press(t, key('compose-edit'));
      await t.enterText(key('post-body'), '$_story\nاتعلمت من الموقف ده.');
      await t.pumpAndSettle();
      expect(_body(t), endsWith('اتعلمت من الموقف ده.'));
      expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Keep an existing draft and only publish on explicit action', (
    t,
  ) async {
    final db = await launch(t, 390);
    const note = 'موقف في الشغل';
    await press(t, key('quick-story'));
    await press(t, key('compose-topic'));
    await press(t, key('compose-topic-life'));
    await t.enterText(key('post-body'), note);
    await press(t, key('save-draft'));
    final saved = db.prefs.get('ghareeb.drafts.v1.me');
    final posts = (await db.load())['posts'];
    await press(t, key('create'));
    await press(t, key('story-open'));
    expect(find.text('الحكاية هتتضاف بعد الكلام اللي كتبته.'), findsOneWidget);
    await _answer(t);
    await press(t, review);
    const expected = '$note\n\n$_situation\n\n$_action';
    expect(_body(t), expected);
    expect(db.prefs.get('ghareeb.drafts.v1.me'), saved);
    expect((await db.load())['posts'], posts);
    await press(t, key('publish'));
    final published = Community.fromJson(await db.load()).threads.first;
    expect(published.topic, 'life');
    expect(published.kind, 'story');
    expect(published.body, expected);
    expect(db.prefs.containsKey('ghareeb.drafts.v1.me'), isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('Reject empty prompts, contact data and oversized merged posts', (
    t,
  ) async {
    await launch(t, 390);
    await _start(t);
    await t.enterText(key('story-situation'), _situation);
    for (final blank in ['', ' \n ', '\u200e\u200b\u2066\u200d']) {
      await t.enterText(key('story-action'), blank);
      await press(t, review);
      expect(find.text('اكتب الموقف وتصرّفك فيه الأول.'), findsOneWidget);
    }
    await t.enterText(key('story-action'), 'كلمته على 01000000000');
    await press(t, review);
    expect(find.textContaining('احذف أرقام التواصل'), findsOneWidget);
    await t.enterText(key('story-action'), 'ب' * 1199);
    await press(t, review);
    expect(find.text('اختصر النص لحد ١٢٠٠ حرف.'), findsOneWidget);
    await t.enterText(key('story-action'), _action);
    await press(t, review);
    expect(_body(t), '$_situation\n\n$_action');
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Back and Escape guard the prompts while retaining the original post',
    (t) async {
      await launch(t, 390);
      await press(t, key('quick-story'));
      await t.enterText(key('post-body'), 'كلامي الأصلي');
      await press(t, key('story-open'));
      await t.enterText(key('story-situation'), _situation);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('confirm-save-draft'), findsNothing);
      await press(t, find.text('كمّل الكتابة'));
      expect(find.text(_situation), findsOneWidget);
      await t.showKeyboard(key('story-situation'));
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      await press(t, find.text('تجاهل التعديلات'));
      expect(_body(t), 'كلامي الأصلي');
      await press(t, key('story-open'));
      expect(find.text(_situation), findsNothing);
      await press(t, key('story-cancel'));
      expect(_body(t), 'كلامي الأصلي');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Only root story posts can use the prompts', (t) async {
    await launch(t, 390);
    await press(t, key('quick-reply-t0'));
    expect(key('story-open'), findsNothing);
    await press(t, find.byTooltip('إغلاق'));
    await press(t, key('create'));
    expect(key('story-open'), findsNothing);
    await press(t, find.text('احكي تجربة'));
    expect(key('story-open'), findsOneWidget);
  });

  testWidgets(
    'Revoking the session removes all story prompts and stale actions',
    (t) async {
      final db = await launch(t, 390);
      final scope = ProviderScope.containerOf(
        t.element(find.byType(GhareebApp)),
        listen: false,
      );
      final before = (await db.load())['posts'];
      await _start(t);
      await _answer(t);
      final staleReview = t.widget<FilledButton>(review).onPressed!;
      scope.updateOverrides([
        repositoryProvider.overrideWithValue(DemoRepository(db.prefs)),
        localStoreProvider.overrideWithValue(db.prefs),
      ]);
      await scope.read(communityProvider.future);
      staleReview();
      await t.pumpAndSettle();
      expect(key('story-composer'), findsNothing);
      expect(key('post-body'), findsNothing);
      expect(find.text(_situation), findsNothing);
      expect((await db.load())['posts'], before);
      expect(db.prefs.containsKey('ghareeb.drafts.v1.me'), isFalse);
      await press(t, find.text('إغلاق'));
      expect(key('create'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
