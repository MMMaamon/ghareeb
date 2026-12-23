import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/coffee/cafe_menu.dart';
import 'package:ghareeb/coffee/coffee.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

final _open = key('coffee-open');
final _index = key('coffee-index');
final _close = key('coffee-index-close');
final _search = key('coffee-index-search');
final _own = key('coffee-text-own');
final _reply = key('coffee-text-m3');
final _like = key('coffee-react-m3');

Future<void> _join(WidgetTester t) async {
  await press(t, _open);
  expect(_index, findsNothing);
  await press(t, key('coffee-consent'));
  await press(t, key('coffee-join'));
  expect(_index, findsOneWidget);
}

Future<void> _show(WidgetTester t, String section) async {
  await press(t, _index);
  await press(t, key('coffee-index-$section'));
}

Future<void> _write(WidgetTester t, Finder field, String text) async {
  await t.enterText(field, text);
  await t.pumpAndSettle();
}

String _draft(WidgetTester t, Finder field) =>
    t.widget<TextField>(field).controller!.text;

void _checkTableTitle(WidgetTester t, String title) {
  final label = find.descendant(
    of: key('coffee-switch'),
    matching: find.text(title),
  );
  expect(t.renderObject<RenderParagraph>(label).didExceedMaxLines, isFalse);
}

void main() {
  if (!coffeeEnabled) return;
  setUpAll(loadFonts);

  testWidgets('Arabic search jumps to a question at a different table', (
    t,
  ) async {
    await launch(t, 390);
    await _join(t);
    _checkTableTitle(t, cafeTables.first.title);
    await press(t, _index);
    expect(key('coffee-index-all'), findsOneWidget);
    expect(key('coffee-index-topic-checkin'), findsOneWidget);
    await _write(t, _search, 'عبارة مش موجودة في الأسئلة');
    expect(key('coffee-index-topic-checkin'), findsNothing);
    await _write(t, _search, 'فيلم يومك');
    expect(key('coffee-index-topic-checkin'), findsNothing);
    await press(t, key('coffee-index-topic-movie'));
    expect(_close, findsNothing);
    _checkTableTitle(t, cafeTables.last.title);
    expect(find.text(cafeTables.last.topics.last.question), findsOneWidget);
    await press(t, key('coffee-next'));
    expect(find.text(cafeTables.last.topics.first.question), findsOneWidget);
  });

  testWidgets('A reply draft reopens at its own table, question and author', (
    t,
  ) async {
    await launch(t, 1280);
    await _join(t);
    const answer = 'ممكن أعزمه على فنجان قهوة.';
    const reply = 'عجبتني فكرة التمشية.';
    const other = 'نفسي أجرب النجارة.';
    await _write(t, _own, answer);
    await press(t, key('coffee-reply-m3'));
    await _write(t, _reply, reply);
    await press(t, key('coffee-rail-work'));
    await _write(t, _own, other);
    await _show(t, 'drafts');
    expect(key('coffee-index-draft-checkin-own'), findsOneWidget);
    await press(t, key('coffee-index-draft-checkin-m3'));
    expect(_own, findsNothing);
    expect(_draft(t, _reply), reply);
    await _write(t, _reply, '$reply نتمشى بكرة؟');
    await press(t, key('coffee-add-m3'));
    expect(_draft(t, _own), answer);
    await _show(t, 'drafts');
    expect(key('coffee-index-draft-checkin-m3'), findsNothing);
    await press(t, key('coffee-index-draft-apprentice-own'));
    expect(_draft(t, _own), other);
    await _show(t, 'sent');
    await press(t, key('coffee-index-sent-checkin-m3'));
    expect(find.text('$reply نتمشى بكرة؟'), findsOneWidget);
    expect(_draft(t, _own), answer);
  });

  testWidgets('Sent and liked items return to the right question', (t) async {
    await launch(t, 390);
    await _join(t);
    const text = 'هسأل عليه من وقت للتاني.';
    await _write(t, _own, text);
    await press(t, key('coffee-add-own'));
    await press(t, key('coffee-next'));
    await press(t, _like);
    await press(t, key('coffee-next'));
    await _show(t, 'sent');
    await press(t, key('coffee-index-sent-checkin-own'));
    expect(find.text(text), findsOneWidget);
    await press(t, key('coffee-delete-own'));
    await _show(t, 'sent');
    expect(key('coffee-index-sent-checkin-own'), findsNothing);
    await press(t, key('coffee-index-likes'));
    await press(t, key('coffee-index-like-reconnect-m3'));
    expect(find.text(cafeTables.first.topics[1].question), findsOneWidget);
    expect(t.widget<IconButton>(_like).isSelected, isTrue);
    await press(t, _like);
    await _show(t, 'likes');
    expect(key('coffee-index-like-reconnect-m3'), findsNothing);
  });

  testWidgets('A report removes only the affected reply and reaction', (
    t,
  ) async {
    await launch(t, 390);
    await _join(t);
    await press(t, _like);
    await press(t, key('coffee-next'));
    await press(t, _like);
    await press(t, key('coffee-reply-m3'));
    await _write(t, _reply, 'كلمة حلوة بعد غياب.');
    await press(t, key('coffee-add-m3'));
    await press(t, key('coffee-more-m3'));
    await press(t, key('coffee-report-m3'));
    await press(t, find.text('إساءة'));
    await _show(t, 'sent');
    expect(key('coffee-index-sent-reconnect-m3'), findsNothing);
    await press(t, key('coffee-index-likes'));
    expect(key('coffee-index-like-reconnect-m3'), findsNothing);
    expect(key('coffee-index-like-checkin-m3'), findsOneWidget);
  });

  testWidgets('Blocked members disappear from all private lists', (t) async {
    await launch(t, 1280);
    final scope = ProviderScope.containerOf(
      t.element(_open.first),
      listen: false,
    );
    await _join(t);
    await press(t, _like);
    await press(t, key('coffee-reply-m3'));
    await _write(t, _reply, 'رد على أول سؤال.');
    await press(t, key('coffee-add-m3'));
    await press(t, key('coffee-next'));
    await _write(t, _own, 'إجابة مستقلة.');
    await press(t, key('coffee-reply-m3'));
    await _write(t, _reply, 'مسودة لنفس الشخصية.');
    await scope.read(communityProvider.notifier).block('m3', true);
    await t.pumpAndSettle();
    await _show(t, 'drafts');
    expect(key('coffee-index-draft-reconnect-own'), findsOneWidget);
    expect(key('coffee-index-draft-reconnect-m3'), findsNothing);
    await press(t, key('coffee-index-sent'));
    expect(key('coffee-index-sent-checkin-m3'), findsNothing);
    await press(t, key('coffee-index-likes'));
    expect(key('coffee-index-like-checkin-m3'), findsNothing);
  });

  testWidgets('Back closes the index before leaving at double text size', (
    t,
  ) async {
    await launch(t, 320, scale: 2);
    await _join(t);
    const text = 'كلام لسه مخلصتوش.';
    await _write(t, _own, text);
    await press(t, _index);
    await _write(t, _search, 'غياب');
    addTearDown(t.view.resetViewInsets);
    t.view.viewInsets = const FakeViewPadding(bottom: 330);
    await t.pumpAndSettle();
    expect(Directionality.of(t.element(_search)), TextDirection.rtl);
    expect(t.takeException(), isNull);
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_close, findsNothing);
    expect(key('coffee-confirm-leave'), findsNothing);
    expect(_draft(t, _own), text);
    await _show(t, 'drafts');
    await press(t, key('coffee-index-draft-checkin-own'));
    expect(_draft(t, _own), text);
    expect(t.takeException(), isNull);
  });

  testWidgets('Surprise opens a different question in the same session', (
    t,
  ) async {
    await launch(t, 390);
    await _join(t);
    final initial = cafeTables.first.topics.first;
    expect(find.text(initial.question), findsOneWidget);
    await press(t, _index);
    await press(t, key('coffee-index-surprise'));
    expect(_close, findsNothing);
    expect(find.text(initial.question), findsNothing);
    final others = {
      for (final table in cafeTables)
        for (final topic in table.topics)
          if (topic.id != initial.id) topic.question,
    };
    expect(
      find.byWidgetPredicate((w) => w is Text && others.contains(w.data)),
      findsOneWidget,
    );
    expect(_own, findsOneWidget);
  });

  testWidgets('Discarding an unfinished edit preserves the sent answer', (
    t,
  ) async {
    await launch(t, 390);
    await _join(t);
    const sent = 'هسأل عليه وأسيب له مساحة.';
    const edit = 'هسأل عليه بعد الشغل.';
    final draft = key('coffee-index-draft-checkin-own');
    await _write(t, _own, sent);
    await press(t, key('coffee-add-own'));
    await press(t, key('coffee-edit-own'));
    await _write(t, _own, edit);
    await press(t, key('coffee-next'));
    await _show(t, 'drafts');
    await press(t, draft);
    expect(_draft(t, _own), edit);
    expect(find.text(sent), findsOneWidget);
    await _show(t, 'drafts');
    await press(t, key('coffee-discard-checkin-own'));
    await press(t, key('coffee-discard-yes'));
    expect(_close, findsOneWidget);
    expect(draft, findsNothing);
    await press(t, key('coffee-index-sent'));
    await press(t, key('coffee-index-sent-checkin-own'));
    expect(find.text(sent), findsOneWidget);
    expect(find.text(edit), findsNothing);
    await press(t, key('coffee-edit-own'));
    expect(_draft(t, _own), sent);
  });

  testWidgets('Re-entry starts with an empty private index', (t) async {
    final db = await launch(t, 390);
    await _join(t);
    final before = {for (final k in db.prefs.getKeys()) k: db.prefs.get(k)};
    await press(t, _like);
    await _write(t, _own, 'هسأل عليه بكرة.');
    await press(t, key('coffee-add-own'));
    await press(t, key('coffee-reply-m3'));
    await _write(t, _reply, 'دي مسودة خاصة.');
    await _show(t, 'drafts');
    expect(key('coffee-index-draft-checkin-m3'), findsOneWidget);
    await press(t, _close);
    await press(t, key('coffee-leave'));
    await press(t, key('coffee-confirm-leave'));
    await _join(t);
    await _show(t, 'drafts');
    expect(key('coffee-index-draft-checkin-m3'), findsNothing);
    await press(t, key('coffee-index-sent'));
    expect(key('coffee-index-sent-checkin-own'), findsNothing);
    await press(t, key('coffee-index-likes'));
    expect(key('coffee-index-like-checkin-m3'), findsNothing);
    expect({
      for (final k in db.prefs.getKeys()) k: db.prefs.get(k),
    }, equals(before));
  });
}
