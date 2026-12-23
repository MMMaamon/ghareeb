import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/coffee/cafe_menu.dart';
import 'package:ghareeb/coffee/coffee.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

final _own = key('coffee-text-own');
final _reply = key('coffee-text-m3');
final _react = key('coffee-react-m3');
final _join = key('coffee-join');
final _open = key('coffee-open');
final _consent = key('coffee-consent');
final _leave = key('coffee-leave');
final _confirm = key('coffee-confirm-leave');

Future<void> _enter(WidgetTester t, {String? table}) async {
  await press(t, _open);
  if (table != null) await press(t, key('coffee-table-$table'));
  await press(t, _consent);
  await press(t, _join);
}

Future<void> _switch(WidgetTester t, String table) async {
  await press(t, key('coffee-switch'));
  await press(t, key('coffee-table-$table').last);
}

String _draft(WidgetTester t, Finder input) =>
    t.widget<TextField>(input).controller!.text;

bool _reacted(WidgetTester t) =>
    t.widget<IconButton>(_react).isSelected == true;

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

void main() {
  if (!coffeeEnabled) return;
  setUpAll(loadFonts);

  test('Table and topic identifiers stay unique across local drafts', () {
    expect(cafeTables.map((table) => table.id).toSet(), {
      'friends',
      'work',
      'stories',
      'light',
    });
    final topics = <String>{};
    for (final table in cafeTables) {
      expect(table.topics, hasLength(3));
      for (final topic in table.topics) {
        expect(topics.add(topic.id), isTrue, reason: topic.id);
        expect(topic.replies.keys, unorderedEquals(['m3', 'm0', 'm5']));
        expect(topic.replies.values, everyElement(isNotEmpty));
      }
    }
  });

  testWidgets(
    'Lobby requires consent for the chosen table, Back closes the picker first',
    (t) async {
      await launch(t, 390);
      await press(t, _open);
      await press(t, key('coffee-table-stories'));
      expect(t.widget<FilledButton>(_join).onPressed, isNull);
      expect(_own, findsNothing);
      await press(t, _consent);
      await press(t, _join);
      final stories = cafeTables.firstWhere((table) => table.id == 'stories');
      expect(find.text(stories.topics.first.question), findsOneWidget);
      await press(t, key('coffee-switch'));
      expect(key('coffee-table-light'), findsWidgets);
      await _back(t);
      expect(find.text(stories.topics.first.question), findsOneWidget);
      expect(_own, findsOneWidget);
      await _back(t);
      expect(_open, findsOneWidget);
      expect(_confirm, findsNothing);
    },
  );

  testWidgets('Each table resumes its own question and keeps drafts isolated', (
    t,
  ) async {
    await launch(t, 390);
    await _enter(t);
    const idea = 'هسيب له مساحة ياخد وقته.';
    await t.enterText(_own, idea);
    await press(t, key('coffee-topic-2'));
    expect(_draft(t, _own), isEmpty);
    const last = 'دي إجابتي للسؤال التالت.';
    await t.enterText(_own, last);
    await _switch(t, 'work');
    expect(_draft(t, _own), isEmpty);
    await press(t, key('coffee-topic-1'));
    const other = 'هجرّب أتعلم حاجة صغيرة كل يوم.';
    await t.enterText(_own, other);
    await _switch(t, 'friends');
    expect(_draft(t, _own), last);
    await press(t, key('coffee-next'));
    expect(_draft(t, _own), idea);
    await _switch(t, 'work');
    expect(_draft(t, _own), other);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Directed drafts and question answers never overwrite one another',
    (t) async {
      await launch(t, 1280);
      await _enter(t);
      const idea = 'ممكن أروح أتمشى معاه.';
      const note = 'حبيت فكرة المشي دي.';
      await t.enterText(_own, idea);
      await press(t, key('coffee-reply-m3'));
      expect(_own, findsNothing);
      expect(_draft(t, _reply), isEmpty);
      await t.enterText(_reply, note);
      await press(t, key('coffee-cancel'));
      expect(_draft(t, _own), idea);
      await press(t, key('coffee-reply-m3'));
      expect(_draft(t, _reply), note);
      await press(t, key('coffee-add-m3'));
      expect(_draft(t, _own), idea);
      expect(find.text(note), findsOneWidget);
      await press(t, key('coffee-topic-1'));
      expect(find.text(note), findsNothing);
      await press(t, key('coffee-topic-0'));
      expect(find.text(note), findsOneWidget);
      await press(t, key('coffee-delete-m3'));
      expect(find.text(note), findsNothing);
      expect(_draft(t, _own), idea);
      await press(t, key('coffee-reply-m3'));
      expect(_draft(t, _reply), isEmpty);
    },
  );

  testWidgets(
    'Editing replaces one answer and deleting restores the composer',
    (t) async {
      await launch(t, 390);
      await _enter(t, table: 'light');
      const first = 'هختار مكان هادي.';
      const edited = 'هختار مكان هادي جنب البحر.';
      await t.enterText(_own, first);
      await press(t, key('coffee-add-own'));
      expect(find.text(first), findsOneWidget);
      await press(t, key('coffee-edit-own'));
      expect(_draft(t, _own), first);
      await t.enterText(_own, edited);
      await press(t, key('coffee-add-own'));
      expect(find.text(first), findsNothing);
      expect(find.text(edited), findsOneWidget);
      await press(t, key('coffee-delete-own'));
      expect(find.text(edited), findsNothing);
      expect(_draft(t, _own), isEmpty);
      await _back(t);
      expect(_open, findsOneWidget);
    },
  );

  testWidgets(
    'Reports hide one post without removing other replies to its author',
    (t) async {
      await launch(t, 1280);
      await _enter(t);
      await press(t, key('coffee-reply-m3'));
      const reply = 'كلام جميل.';
      await t.enterText(_reply, reply);
      await press(t, key('coffee-add-m3'));
      await press(t, key('coffee-next'));
      await press(t, key('coffee-more-m3'));
      await press(t, key('coffee-report-m3'));
      await press(t, find.text('إساءة'));
      expect(key('coffee-reply-m3'), findsNothing);
      await press(t, key('coffee-topic-0'));
      expect(find.text(reply), findsOneWidget);
      await press(t, key('coffee-next'));
      expect(find.textContaining('بلاغ مؤقت'), findsOneWidget);
      await press(t, key('coffee-more-m3'));
      expect(key('coffee-report-m3'), findsNothing);
      expect(key('coffee-block-m3'), findsOneWidget);
      await _back(t);
      await press(t, key('coffee-rail-work'));
      expect(key('coffee-reply-m3'), findsOneWidget);
    },
  );

  testWidgets('Reactions are reversible, per question and cleared on exit', (
    t,
  ) async {
    await launch(t, 1280);
    await _enter(t);
    expect(_reacted(t), isFalse);
    await press(t, _react);
    expect(_reacted(t), isTrue);
    await press(t, key('coffee-next'));
    expect(_reacted(t), isFalse);
    await press(t, key('coffee-topic-0'));
    expect(_reacted(t), isTrue);
    await press(t, _react);
    expect(_reacted(t), isFalse);
    await press(t, _react);
    await press(t, _leave);
    await _enter(t);
    expect(_reacted(t), isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Back protects drafts on other tables and confirmation clears every table',
    (t) async {
      final db = await launch(t, 390);
      await _enter(t);
      final before = {for (final k in db.prefs.getKeys()) k: db.prefs.get(k)};
      const note = 'لو تحب، أنا موجود.';
      await t.enterText(_own, note);
      await _switch(t, 'work');
      await _back(t);
      expect(_confirm, findsOneWidget);
      await press(t, key('coffee-stay'));
      await _switch(t, 'friends');
      expect(_draft(t, _own), note);
      await press(t, key('coffee-add-own'));
      await _switch(t, 'light');
      await t.enterText(_own, 'مش هتبقى محفوظة');
      await press(t, _leave);
      await press(t, _confirm);
      expect(_open, findsOneWidget);
      await _enter(t);
      expect(find.text(note), findsNothing);
      expect(_draft(t, _own), isEmpty);
      await _switch(t, 'light');
      expect(_draft(t, _own), isEmpty);
      expect({
        for (final k in db.prefs.getKeys()) k: db.prefs.get(k),
      }, equals(before));
    },
  );

  testWidgets(
    'Blocking while targeting a member removes replies, drafts and reactions across topics',
    (t) async {
      await launch(t, 390);
      final provider = ProviderScope.containerOf(
        t.element(_open.first),
        listen: false,
      );
      final board = provider.read(communityProvider.notifier);
      await _enter(t);
      await press(t, _react);
      await press(t, key('coffee-reply-m3'));
      const sent = 'اقتراح مناسب.';
      await t.enterText(_reply, sent);
      await press(t, key('coffee-add-m3'));
      await press(t, key('coffee-next'));
      await press(t, key('coffee-reply-m3'));
      await t.enterText(_reply, 'مسودة للمشارك');
      await board.block('m3', true);
      await t.pumpAndSettle();
      expect(_reply, findsNothing);
      expect(key('coffee-m3'), findsNothing);
      expect(_own, findsOneWidget);
      await board.block('m3', false);
      await t.pumpAndSettle();
      await press(t, key('coffee-reply-m3'));
      expect(_draft(t, _reply), isEmpty);
      await press(t, key('coffee-cancel'));
      await press(t, key('coffee-topic-0'));
      expect(find.text(sent), findsNothing);
      expect(_reacted(t), isFalse);
      expect(key('coffee-reply-m3'), findsOneWidget);
    },
  );

  testWidgets(
    'The RTL composer stays visible above the keyboard at double text size',
    (t) async {
      await launch(t, 320, scale: 2);
      await _enter(t);
      expect(Directionality.of(t.element(_own)), TextDirection.rtl);
      await press(t, key('coffee-reply-m3'));
      addTearDown(t.view.resetViewInsets);
      t.view.viewInsets = const FakeViewPadding(bottom: 360);
      await t.pumpAndSettle();
      await t.enterText(_reply, 'أنا معاك.');
      await t.pumpAndSettle();
      expect(t.getBottomLeft(_reply).dy, lessThanOrEqualTo(500));
      expect(t.getBottomLeft(key('coffee-add-m3')).dy, lessThanOrEqualTo(500));
      await press(t, key('coffee-add-m3'));
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      expect(find.text('أنا معاك.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
