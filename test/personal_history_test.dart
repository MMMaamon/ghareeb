import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late DemoRepository db;
  late DateTime now;
  Future<Community> board() async => Community.fromJson(await db.load());
  Future<void> answer(int day, {bool other = false}) async {
    now = DateTime(2027, 1, day, 23, 59);
    final id = dayIdFor(now);
    await db.mutate('gh_answer_scenario', {
      'p_day': id,
      'p_option': other ? 'other' : scenarioForDay(id).options.keys.first,
      'p_note': 'رأيي في الموقف',
    });
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime(2026, 12, 1, 10);
    db = DemoRepository(prefs, clock: () => now);
    await db.mutate('gh_join', {
      'p_avatar': 2,
      'p_alias': aliases[2],
      'p_birth': '1996-04-05',
    });
  });
  test(
    'Year boundary, day 30 inclusive, day 31 excluded and clock rollback',
    () async {
      for (final day in [-29, -28, 0, 1, 2]) {
        await answer(day);
      }
      now = DateTime(2027, 1, 1);
      final recorded = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      await prefs.reload();
      db = DemoRepository(prefs, clock: () => now);
      final first = (await board()).journal!;
      expect(first.answers.map((a) => a.dayId), [
        '2027-01-01',
        '2026-12-31',
        '2026-12-03',
      ]);
      expect(first.answers.every((a) => a.authorId == 'me'), isTrue);
      expect(() => first.answers.clear(), throwsUnsupportedError);
      now = DateTime(2026, 12, 30);
      final earlier = await board();
      expect(earlier.scenario!.mine, isNull);
      expect(earlier.scenario!.others, isEmpty);
      expect(earlier.journal!.answers.map((a) => a.dayId), [
        '2026-12-03',
        '2026-12-02',
      ]);
      expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, recorded);
    },
  );
  test(
    'Repeated prompts and custom choices are readable without granting discovery',
    () async {
      await answer(1);
      await answer(15);
      await answer(16, other: true);
      final page = await board();
      expect(page.journal!.answers, hasLength(3));
      expect(page.journal!.comparableCount, 1);
      expect(page.discoverable, isFalse);
      expect(page.suggestions, isEmpty);
      expect(
        page.entries.values.where((p) => p.body == 'رأيي في الموقف'),
        isEmpty,
      );
      await answer(17);
      await answer(18);
      expect((await board()).journal!.comparableCount, 3);
      expect((await board()).suggestions, isEmpty);
    },
  );
  test(
    'An archive cannot replace today, include a stranger or duplicate a day',
    () async {
      await answer(1);
      now = DateTime(2027, 1, 15);
      final raw = await db.load();
      final valid = (raw['my_previous_days'] as List).single as Json;
      raw['my_previous_days'] = [
        {...valid, 'day_id': '2027-01-02', 'author_id': 'stranger'},
        {...valid, 'day_id': '2027-01-08', 'option_id': 'bad'},
        {...valid, 'day_id': '2027-01-08', 'note': 'ك' * 281},
        {...valid, 'day_id': '2027-01-08', 'note': 42},
        {...valid, 'day_id': '2026-12-32'},
        {...valid, 'day_id': '2027-01-15'},
        {...valid, 'day_id': '2027-01-22'},
        valid,
        {...valid, 'note': 'different'},
        null,
      ];
      final parsed = Community.fromJson(raw);
      expect(parsed.journal!.answers.single.note, 'رأيي في الموقف');
      expect(parsed.scenario!.mine, isNull);
      expect(parsed.scenario!.others, isEmpty);
    },
  );
  test(
    'A weekly upgrade keeps the original prompt and ignores unrelated prompt IDs',
    () async {
      now = DateTime(2026, 12, 31);
      final raw = await db.load();
      final legacy = storedScenarioAnswer({
        'day_id': '2026-12-24',
        'option_id': 'ask',
        'author_id': 'me',
        'note': 'قبل تغيير الجدول',
      });
      raw['my_previous_days'] = [
        legacy.toJson(),
        {
          ...legacy.toJson(),
          'day_id': '2026-12-25',
          'scenario_id': 'outing',
          'option_id': 'other',
        },
        {...legacy.toJson(), 'day_id': '2026-12-23', 'scenario_id': 42},
      ];
      final journal = Community.fromJson(raw).journal!;
      expect(journal.answers.single.dayId, '2026-12-24');
      expect(scenarioForAnswer(journal.answers.single).id, 'outing');
      expect(journal.comparableCount, 1);
      expect(scenarioForDay('2026-12-24').id, isNot('outing'));
    },
  );

  test(
    'Missing, malformed or oversized history does not invent a journal',
    () async {
      await answer(1);
      final raw = await db.load()
        ..remove('my_previous_days');
      expect(Community.fromJson(raw).journal, isNull);
      for (final bad in [true, '', List.filled(30, null)]) {
        final view = Community.fromJson({...raw, 'my_previous_days': bad});
        expect(view.journal, isNull);
        expect(view.scenario!.mine, isNotNull);
      }
    },
  );
}
