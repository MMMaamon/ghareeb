import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/scenarios/scenario.dart';
import 'package:ghareeb/scenarios/visibility.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'demo_test.dart' show fails;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late DemoRepository db;
  late DateTime now;
  const today = '2026-12-17';

  Future<ScenarioDay> view() async =>
      Community.fromJson(await db.load()).scenario!;
  Future<void> answer({
    String day = today,
    String option = 'ask',
    String note = '',
  }) => db.mutate('gh_answer_scenario', {
    'p_day': day,
    'p_option': option,
    'p_note': note,
  });
  Future<void> report(String id) =>
      db.mutate('gh_report_scenario', {'p_answer': id, 'p_reason': 'إزعاج'});

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime(2026, 12, 17, 23, 59);
    db = DemoRepository(prefs, clock: () => now);
    await db.mutate('gh_join', {
      'p_avatar': 4,
      'p_alias': aliases[4],
      'p_birth': '1991-11-10',
    });
  });

  test(
    'Invalid options, abuse, contacts and overlong notes stay locked',
    () async {
      await expectLater(answer(option: 'unknown'), fails('gh_invalid'));
      await expectLater(answer(note: 'يا غبي'), fails('gh_abuse'));
      await expectLater(answer(note: '٠١٠١٢٣٤٥٦٧٨'), fails('gh_contact'));
      await expectLater(answer(note: 'ك' * 281), fails('gh_invalid'));
      expect((await view()).others, isEmpty);
      await answer(option: 'other', note: 'ك' * 280);
      expect((await view()).mine!.note, 'ك' * 280);
    },
  );

  test(
    'A double tap cannot replace the first choice even after restart',
    () async {
      await Future.wait([
        answer(note: 'مساحة للاختيار'),
        answer(note: 'مساحة للاختيار'),
      ]);
      await expectLater(answer(option: 'change'), fails('gh_answered'));
      await prefs.reload();
      db = DemoRepository(prefs, clock: () => now);
      final restored = await view();
      expect(restored.mine!.optionId, 'ask');
      expect(restored.mine!.note, 'مساحة للاختيار');
      expect(restored.others, hasLength(2));
    },
  );

  test(
    'Second week unlocks new replies and records original prompt IDs',
    () async {
      now = DateTime(2026, 12, 24);
      const day = '2026-12-24';
      final before = await view();
      expect(before.scenario.id, 'listening');
      expect(before.others, isEmpty);
      await expectLater(answer(day: day, option: 'ask'), fails('gh_invalid'));
      await answer(day: day, option: 'clarify');
      final after = await view();
      expect(after.mine!.scenarioId, 'listening');
      expect(after.others.map((a) => a.scenarioId), ['listening', 'listening']);
      await report(after.others.first.id);
      await prefs.reload();
      db = DemoRepository(prefs, clock: () => now);
      expect((await view()).mine!.optionId, 'clarify');
      now = DateTime(2027, 1, 7);
      expect((await view()).scenario.id, 'listening');
      expect((await view()).others, isEmpty);
    },
  );

  test(
    'Legacy choices, notes and discovery retain their original weekly meaning',
    () async {
      const key = 'ghareeb.demo.v2';
      final legacy = jsonDecode(prefs.getString(key)!) as Json;
      final options = {
        '2026-12-24': 'ask',
        '2026-12-25': 'message',
        '2026-12-26': 'walk',
        '2026-12-27': 'other',
      };
      legacy['answers'] = {
        for (final row in options.entries)
          row.key: {
            'day_id': row.key,
            'author_id': 'me',
            'option_id': row.value,
            'note': 'ملاحظة قديمة',
          },
      };
      final saved = jsonEncode(legacy);
      await prefs.setString(key, saved);
      now = DateTime(2026, 12, 24);
      final first = await view();
      expect(first.scenario.id, 'outing');
      expect(first.others.first.optionId, 'ask');
      expect(prefs.getString(key), saved);
      await answer(day: '2026-12-24', option: 'ask', note: 'ملاحظة قديمة');
      await db.mutate('gh_discovery', {'p_enabled': true});
      now = DateTime(2026, 12, 27);
      final board = Community.fromJson(await db.load());
      expect(board.scenario!.scenario.id, 'credit');
      expect(board.scenario!.mine!.note, 'ملاحظة قديمة');
      expect(board.suggestions.single.title, 'وقت الصحاب');
      expect(board.suggestions.single.alsoAgreed, 'الاعتذار');
      now = DateTime(2026, 12, 28);
      expect((await view()).scenario.id, 'puzzle');
      await answer(day: '2026-12-28', option: 'hint');
      final active = jsonDecode(prefs.getString(key)!) as Json;
      final items = active['answers'] as Json;
      expect((items['2026-12-27'] as Json)['scenario_id'], 'credit');
      expect((items['2026-12-28'] as Json)['scenario_id'], 'puzzle');
      (items['2026-12-27'] as Json)['scenario_id'] = 'unrelated';
      await prefs.setString(key, jsonEncode(active));
      await expectLater(db.load(), fails('gh_corrupt'));
    },
  );

  test('A stale day at midnight cannot write into either question', () async {
    final before = await view();
    now = DateTime(2026, 12, 18, 0, 1);
    await expectLater(answer(option: 'other'), fails('gh_day'));
    final after = await view();
    expect(after.dayId, '2026-12-18');
    expect(after.scenario.id, isNot(before.scenario.id));
    expect(after.mine, isNull);
    expect(after.others, isEmpty);
    await answer(day: after.dayId, option: 'other');
    expect((await view()).mine!.dayId, '2026-12-18');
    now = DateTime(2026, 12, 17, 23, 59);
    expect((await view()).mine, isNull);
  });

  test(
    'No scenario can be found in posts. Direct report checks read access',
    () async {
      final sample = sampleAnswers(today).first;
      expect(jsonEncode(await db.load()), isNot(contains(sample.note)));
      await expectLater(report(sample.id), fails('gh_missing'));
      await answer();
      expect(jsonEncode(await db.load()), contains(sample.note));
      expect(
        jsonEncode((await db.load())['posts']),
        isNot(contains(sample.note)),
      );
      final board = Community.fromJson(await db.load());
      expect(board.entries[sample.id], isNull);
      expect(board.scenario!.others.first.id, sample.id);
      await report(sample.id);
      await expectLater(report(sample.id), fails('gh_duplicate'));
      await db.mutate('gh_block', {
        'p_member': sample.authorId,
        'p_blocked': true,
      });
      expect((await view()).others, hasLength(1));
      expect(jsonEncode(await db.load()), isNot(contains(sample.note)));
      await expectLater(report(sample.id), fails('gh_missing'));
      await db.mutate('gh_block', {
        'p_member': sample.authorId,
        'p_blocked': false,
      });
      expect((await view()).others, hasLength(2));
    },
  );
}
