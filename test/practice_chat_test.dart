import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/conversations/practice/round.dart';
import 'package:ghareeb/data/repository.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);
  const start = PracticeRound();
  final pending = start.act(PracticeAction.invite);
  final recipient = pending.switchSides();
  final live = recipient.act(PracticeAction.accept);
  final denied = throwsA(
    isA<CommunityError>().having((e) => e.code, 'code', 'gh_forbidden'),
  );

  test(
    'only recipient can consent; hidden and withdrawn invitations are final',
    () {
      expect(start.switchSides(), same(start));
      expect(pending.act(PracticeAction.accept), same(pending));
      expect(recipient.act(PracticeAction.withdraw), same(recipient));
      expect(live.step, StepInChat.chatting);
      expect(live.lines, isEmpty);
      for (final round in [start, pending, recipient]) {
        expect(() => round.write('test'), denied);
        expect(round.canReport(0), isFalse);
      }
      for (final stopped in [
        pending.act(PracticeAction.withdraw),
        pending.act(PracticeAction.hide),
        recipient.act(PracticeAction.decline),
        recipient.act(PracticeAction.block),
        live.act(PracticeAction.end),
        live.switchSides().act(PracticeAction.block),
      ]) {
        expect(stopped.closed, isTrue);
        expect(() => stopped.write('test'), denied);
        for (final action in PracticeAction.values) {
          expect(stopped.act(action), same(stopped));
        }
      }
    },
  );

  test(
    'only visible received lines can be reported once; ending erases all',
    () {
      final me = live.write('أهلا').switchSides().write('يا أهلا');
      expect(me.canReport(0), isTrue);
      for (final i in [-1, 1, 2]) {
        expect(me.report(i, PracticeReason.spam), same(me));
      }
      final flagged = me.report(0, PracticeReason.spam);
      expect(flagged.report(0, PracticeReason.abuse), same(flagged));
      expect(flagged.reports[0], PracticeReason.spam);
      expect(flagged.switchSides().canReport(1), isTrue);
      for (final action in [PracticeAction.end, PracticeAction.block]) {
        final stopped = flagged.act(action);
        expect(stopped.lines, isEmpty);
        expect(stopped.reports, isEmpty);
        expect(stopped.canReport(0), isFalse);
      }
    },
  );

  test('the chat shares local safety rules and bounds memory', () {
    for (final invalid in [
      '',
      '   ',
      '١٢٣٤٥٦٧',
      'www.site.com',
      'a@b',
      'a' * 1201,
      'يا حمار',
    ]) {
      expect(() => live.write(invalid), throwsA(isA<CommunityError>()));
    }
    var round = live;
    for (var i = 0; i < 60; i++) {
      round = round.write(' رسالة $i  ').switchSides();
    }
    expect(round.lines.first.text, 'رسالة 0');
    expect(
      () => round.write('زيادة'),
      throwsA(isA<CommunityError>().having((e) => e.code, 'code', 'gh_limit')),
    );
  });

  Future<void> open(WidgetTester tester) async {
    for (final id in [
      'start-walkthrough',
      'training-0-a',
      'training-1-b',
      'training-2-c',
      'practice-open',
      'practice-invite',
    ]) {
      await press(tester, key(id));
    }
    expect(key('practice-text'), findsNothing);
    await press(tester, key('practice-recipient'));
    expect(key('practice-text'), findsNothing);
  }

  testWidgets(
    'both roles on a small screen can play, report and block without persistence',
    (tester) async {
      final db = await launch(tester, 320, scale: 1.35);
      Map<String, Object?> snapshot() => {
        for (final key in db.prefs.getKeys()) key: db.prefs.get(key),
      };
      final initial = snapshot();
      await open(tester);
      await press(tester, key('practice-accept'));
      await press(tester, key('practice-starter'));
      expect(key('practice-line-0'), findsNothing);
      expect(
        tester.widget<TextField>(key('practice-text')).controller!.text,
        contains('الهدية'),
      );
      await tester.enterText(key('practice-text'), '١٢٣٤٥٦٧');
      await press(tester, key('practice-send'));
      expect(find.textContaining('احذف أرقام'), findsOneWidget);
      await tester.enterText(key('practice-text'), 'مسوّدة خاصة');
      await press(tester, key('practice-switch'));
      expect(
        tester.widget<TextField>(key('practice-text')).controller!.text,
        isEmpty,
      );
      await tester.enterText(key('practice-text'), 'إيه الهدية اللي فرّحتك؟');
      await press(tester, key('practice-send'));
      expect(key('practice-line-0'), findsOneWidget);
      expect(key('practice-report-0'), findsNothing);
      await press(tester, key('practice-switch'));
      expect(
        tester.widget<TextField>(key('practice-text')).controller!.text,
        isEmpty,
      );
      await tester.enterText(key('practice-text'), 'جواب بخط جدّي');
      await press(tester, key('practice-send'));
      await press(tester, key('practice-report-0'));
      await press(tester, key('practice-reason-spam'));
      expect(key('practice-report-0'), findsNothing);
      expect(find.textContaining('بلاغ تجريبي'), findsOneWidget);
      await press(tester, key('practice-menu'));
      await press(tester, find.text('حظر في المحاكاة'));
      await press(tester, key('chat-confirm'));
      expect(find.text('اتوقف التواصل بالحظر'), findsOneWidget);
      expect(find.text('جواب بخط جدّي'), findsNothing);
      expect(key('practice-text'), findsNothing);
      await press(tester, key('practice-finish'));
      expect(key('scenario-open'), findsOneWidget);
      await db.prefs.reload();
      expect(snapshot(), initial);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'decline and close reset the walkthrough; keyboard and role changes stay usable',
    (tester) async {
      await launch(tester, 390);
      await open(tester);
      await press(tester, key('practice-decline'));
      expect(key('practice-invite'), findsNothing);
      expect(key('practice-text'), findsNothing);
      await press(tester, key('practice-exit'));
      await open(tester);
      await press(tester, key('practice-accept'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 540);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.enterText(key('practice-text'), 'hello');
      await press(tester, key('practice-send'));
      expect(key('practice-line-0'), findsOneWidget);
      await press(tester, key('practice-switch'));
      await press(tester, key('practice-exit'));
      expect(tester.takeException(), isNull);
    },
  );
}
