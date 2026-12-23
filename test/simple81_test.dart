import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/text_policy.dart';
import 'package:ghareeb/l10n/detection.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

Json _place(LocalWorld w) => w.feed()['place69'] as Json;

void _send(LocalWorld w, String task, [Json more = const {}]) =>
    w.mutate({'op': 'place69', 'task': task, 'scenario': 'friend', ...more});

Matcher _fails(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

const _words = {'action': 'هكلمه لوحدنا بهدوء', 'why': 'عشان أفهم قصده الأول'};

Future<void> _tap(WidgetTester t, String id) async {
  final target = key(id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .4);
    await t.pumpAndSettle();
  }
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _show(WidgetTester t, String id) async {
  if (key(id).evaluate().isNotEmpty) return;
  await t.scrollUntilVisible(
    key(id),
    140,
    scrollable: find
        .descendant(
          of: find.byType(RefreshIndicator),
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        )
        .first,
  );
  await t.pumpAndSettle();
}

Future<LocalWorld> _mount(
  WidgetTester t,
  Size size,
  double scale, [
  LocalWorld? world,
]) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final w = world ?? LocalWorld.seeded();
  await t.pumpWidget(LocalPlayground(temporary: true, world: w));
  await t.pumpAndSettle();
  return w;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadReviewFonts();
    for (final language in AppLanguage.values) {
      await const MessageDelegate().load(language.locale);
    }
  });

  test('A choice without words opens the results and names nobody', () {
    final w = LocalWorld.seeded();
    expect((_place(w)['rounds'] as Json)['friend'], isNull);
    _send(w, 'vote', {'vote': 1});
    final view = _place(w);
    expect(view['answered'], ['friend']);
    expect((view['ballots81'] as Json)['friend'], {
      'counts': [0, 1, 0, 0],
      'mine': 1,
    });
    expect((view['details71'] as Json)['friend'], isNotNull);
    expect(() => _send(w, 'vote', {'vote': 0}), _fails('gh_answered'));
    expect(
      () => _send(w, 'answer', {'vote': 0, ..._words}),
      _fails('gh_answered'),
    );

    // Someone else sees a total after choosing, and can't tell who it was.
    final me = w.viewer;
    w.useExample(w.examples[1]);
    expect(_place(w)['ballots81'], isNull);
    _send(w, 'vote', {'vote': 1});
    expect((_place(w)['ballots81'] as Json)['friend'], {
      'counts': [0, 2, 0, 0],
      'mine': 1,
    });
    _send(w, 'unvote');
    expect((_place(w)['rounds'] as Json)['friend'], isNull);
    expect(() => _send(w, 'unvote'), _fails('gh_missing'));

    w.useExample(me);
    _send(w, 'answer', {'vote': 1, ..._words});
    expect(_place(w)['ballots81'], isNull);
    expect(
      ((_place(w)['rounds'] as Json)['friend'] as List).where(
        (r) => (r as Json)['member'] == me,
      ),
      hasLength(1),
    );
  });

  test('A present age under eighteen is explained, an earlier one is fine', () {
    for (final text in [
      'أنا عندي 15 سنة ومش عارف أتعامل مع أهلي',
      'عمري ١٤ ومحتاج نصيحة',
      'أنا عندي خمستاشر سنة',
      'I’m 16 years old and stuck',
    ]) {
      expect(() => screenDemoText(text), _fails('gh_minor'), reason: text);
    }
    for (final text in [
      'لما كان عندي 15 سنة سافرت لوحدي',
      'ابني عنده 15 سنة ومش بيسمع الكلام',
      'عندي 15 سنة خبرة في نفس الشغل',
      'عندي 25 سنة ومش لاقي شغل',
      'when I was 15 I left home',
    ]) {
      expect(screenDemoText(text), text);
    }
    expect(
      () => screenDemoText('كلمني صفر واحد صفر واحد اتنين تلاتة أربعة'),
      _fails('gh_contact'),
    );
  });

  for (final (size, scale) in const [
    (Size(320, 640), 1.35),
    (Size(390, 844), 1.0),
    (Size(1280, 900), 1.0),
  ]) {
    testWidgets(
      'One row per post, with report and block at the top of a short menu ${size.width}',
      (t) async {
        final w = await _mount(t, size, scale);
        final post = w.feed()['posts'] as List;
        final id = post.cast<Json>().firstWhere(
          (p) => p['parent_id'] == null && p['author_id'] != w.viewer,
        )['id'];
        await _show(t, 'live-menu-$id');
        expect(key('private70-$id'), findsNothing);
        expect(key('live-reply-$id'), findsNothing);
        await _tap(t, 'live-menu-$id');
        final items = t
            .widgetList<PopupMenuItem<String>>(
              find.byWidgetPredicate((w) => w is PopupMenuItem<String>),
            )
            .map((i) => i.value)
            .toList();
        expect(items.take(2), ['report', 'block']);
        expect(items.last, 'ways81');
        expect(items.length, lessThanOrEqualTo(7));
        for (final label in ['إبلاغ', 'حظر الشخصية']) {
          final box = t.getRect(find.text(label));
          expect(box.bottom, lessThan(size.height));
        }
        await _tap(t, 'ways81-$id');
        expect(key('ways81'), findsOneWidget);
        expect(
          find.text('سؤال قصير يوضّح الكلام قبل ما تحكم.'),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
      },
    );
  }

  // The longest words of eight languages, on the smallest phone.
  for (final language in AppLanguage.values) {
    for (final chosen in [false, true]) {
      testWidgets('The menu stays beside a reaction ${language.name} $chosen', (
        t,
      ) async {
        final before = automaticLanguage;
        automaticLanguage = language;
        addTearDown(() => automaticLanguage = before);
        final w = LocalWorld.seeded();
        final id = (w.feed()['posts'] as List).cast<Json>().firstWhere(
          (p) => p['parent_id'] == null && p['author_id'] != w.viewer,
        )['id'];
        if (chosen) {
          w.mutate({'op': 'impact', 'post': id, 'kind': 'perspective'});
        }
        await _mount(t, const Size(320, 640), 1, w);
        await _show(t, 'live-menu-$id');
        expect(
          Localizations.localeOf(t.element(key('live-menu-$id'))).languageCode,
          language.locale.languageCode,
        );
        final line = t.getCenter(key('live-menu-$id')).dy;
        for (final part in ['live-open', 'live-impact']) {
          expect(t.getCenter(key('$part-$id')).dy, closeTo(line, 3));
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
      });
    }
  }

  testWidgets('A mutual friend can be messaged from their page', (t) async {
    final w = await _mount(t, const Size(390, 844), 1);
    final friend = w.examples[1];
    expect(w.mutual(w.viewer, friend), isTrue);
    final id = (w.feed()['posts'] as List).cast<Json>().firstWhere(
      (p) => p['parent_id'] == null && p['author_id'] == friend,
    )['id'];
    await _show(t, 'live-menu-$id');
    final card = find.ancestor(
      of: key('live-menu-$id'),
      matching: find.byWidgetPredicate(
        (w) => w.key == ValueKey('live-card-$id'),
      ),
    );
    final person = find.descendant(
      of: card,
      matching: key('live-person-$friend'),
    );
    await Scrollable.ensureVisible(t.element(person.first), alignment: .4);
    await t.pumpAndSettle();
    await t.tap(person.first);
    await t.pumpAndSettle();
    await _tap(t, 'live-profile-chat');
    expect(key('live-profile-chat').hitTestable(), findsNothing);
    expect(find.byType(TextField).hitTestable(), findsWidgets);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });
}
