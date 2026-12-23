import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/search.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/text_policy.dart';
import 'package:ghareeb/l10n/language.dart';
import 'package:ghareeb/l10n/messages.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/scenarios/scenario.dart';
import 'package:ghareeb/scenarios/visibility.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _day = '2026-12-17';

Future<void> _switchTo(AppLanguage language) async {
  activateMessages(await const MessageDelegate().load(language.locale));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => activateMessages(Messages.arabic));
  tearDown(() => activateMessages(Messages.arabic));

  test(
    'one board and search index follow the language without rewriting posts',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = DemoRepository(prefs, clock: () => DateTime(2026, 12, 17));
      await _switchTo(AppLanguage.english);
      await repo.mutate('gh_join', {
        'p_birth': '1990-06-01',
        'p_alias': aliases.first,
        'p_avatar': 0,
      });
      final original = await repo.load();
      final sample = (original['posts'] as List<dynamic>).cast<Json>().first;
      final raw = sample['body'] as String;
      expect(raw, startsWith('إزاي أغيّر مجالي'));
      expect((original['me'] as Json)['name'], 'بومة الليل 5816');

      // A member can write the exact same words as a bundled example.
      await repo.mutate('gh_publish', {
        'p_topic': 'work',
        'p_kind': 'ask',
        'p_body': raw,
      });
      final before = prefs.getString('ghareeb.demo.v2');
      final board = Community.fromJson(await repo.load());
      final search = DiscussionSearch(board);
      final own = board.threads.singleWhere((entry) => entry.authorId == 'me');
      final post = board.entries['t0']!;
      final reply = board.entries['t0-r0']!;
      expect(own.body, raw);
      expect(
        post.body.split('\n').first,
        'How do I switch careers without risking my job?',
      );
      expect(reply.body, startsWith('I started by designing a menu'));
      expect(board.me!.name, 'Orbit 5816');
      expect(board.members['m1']!.name, 'Paper 2937');
      expect(search.find(query: 'switch careers').single.post, same(post));

      await _switchTo(AppLanguage.chinese);
      expect(post.body.split('\n').first, '怎么才能在保住工作的同时转行？');
      expect(reply.body, startsWith('我最初是给楼下的餐厅设计菜单'));
      expect(board.members['m1']!.name, '纸 2937');
      expect(search.find(query: 'switch careers'), isEmpty);
      expect(search.find(query: '转行，销售').single.post, same(post));
      expect(search.find(query: '餐厅，菜单').single.reply, same(reply));
      expect(own.body, raw);

      await _switchTo(AppLanguage.korean);
      expect(board.members['m1']!.name, '종이 2937');
      expect(search.find(query: '餐厅，菜单'), isEmpty);
      expect(search.find(query: '식당 메뉴판').single.reply, same(reply));
      expect(own.body, raw);
      expect(
        Member.fromJson({...original['me'] as Json, 'id': 'remote'}).name,
        'بومة الليل 5816',
      );
      expect(Entry.fromJson({...sample, 'author_id': 'remote'}).body, raw);

      await _switchTo(AppLanguage.arabic);
      expect(post.body, raw);
      expect(board.me!.name, 'مدار 5816');
      expect(aliases.first, 'بومة الليل');
      await prefs.reload();
      expect(prefs.getString('ghareeb.demo.v2'), before);
    },
  );

  test(
    'prompt labels and fictional notes switch while JSON stays canonical',
    () async {
      final note = sampleAnswers(_day).first.note;
      final mine = ScenarioAnswer(
        dayId: _day,
        scenarioId: 'outing',
        authorId: 'me',
        optionId: 'ask',
        note: note,
      );
      final raw = visibleScenario(_day, mine, {}).toJson();
      final original = jsonEncode(raw);
      final day = ScenarioDay.fromJson(raw);
      final example = day.others.first;
      final remote = ScenarioAnswer.fromJson({
        ...example.toJson(),
        'author_id': 'remote',
      });
      final prompt = day.scenario;
      await _switchTo(AppLanguage.english);
      expect(prompt.title, 'The outing');
      expect(prompt.question, startsWith('A friend told you in private'));
      expect(prompt.options['ask'], 'Ask what works for them');
      expect(example.note, startsWith('He might want to come after the meal.'));
      expect(day.mine!.note, note);
      expect(remote.note, note);
      expect(jsonEncode(day.toJson()), original);

      await _switchTo(AppLanguage.chinese);
      expect(prompt.title, '出游');
      expect(prompt.options['ask'], '问问他怎样合适');
      expect(example.note, '他可能想吃完饭再来。我会先问问他，免得替他做决定。');
      expect(day.mine!.note, note);
      expect(remote.note, note);
      expect(jsonEncode(day.toJson()), original);

      await _switchTo(AppLanguage.arabic);
      expect(prompt.title, 'الخروجة');
      expect(prompt.options['ask'], 'أسأله إيه يناسبه');
      expect(example.note, note);
    },
  );

  test('every language covers all daily labels and sample notes', () async {
    final original = jsonEncode(scenarios.map((s) => s.toJson()).toList());
    for (final language in AppLanguage.values) {
      await _switchTo(language);
      for (final prompt in scenarios) {
        for (final label in [
          prompt.title,
          prompt.question,
          ...prompt.options.values,
          for (final answer in sampleAnswers(_day, prompt: prompt)) answer.note,
        ]) {
          expect(label, isNotEmpty);
          expect(
            RegExp('[ء-ي]').hasMatch(label),
            language == AppLanguage.arabic,
            reason: '${language.code} ${prompt.id} $label',
          );
        }
      }
      expect(jsonEncode(scenarios.map((s) => s.toJson()).toList()), original);
    }
  });

  test('Unicode input is preserved and contacts are still screened', () {
    for (final text in [
      'أهلاً',
      'Hello',
      'Été',
      'İstanbul',
      '¿Qué tal?',
      'Grüße',
      'Друзья',
      '今天天气很好。',
      '오늘은 기분이 좋아요',
      '𠀀',
      'ＡＢＣ',
    ]) {
      expect(screenDemoText(text), text);
    }
    for (final contact in ['电话１２３４５６７', '주소＠example.com', '１２３٤٥67']) {
      expect(
        () => screenDemoText(contact),
        throwsA(
          isA<CommunityError>().having((e) => e.code, 'code', 'gh_contact'),
        ),
      );
    }
    expect(() => screenDemoText('。！？'), throwsA(isA<CommunityError>()));
  });

  test('search matches across scripts and retains the exact source', () {
    for (final (query, text) in [
      ('ÉTÉ', 'E\u0301te\u0301'),
      ('istanbul', 'İSTANBUL'),
      ('strasse', 'Straße'),
      ('привет', 'ПРИВЕТ!'),
      ('Ｈｅｌｌｏ', 'hello'),
      ('朋友，设计', '我的朋友喜欢设计。'),
      ('친구', '오랜 친구예요'),
    ]) {
      expect(contributionMatcher(query)(text), isTrue, reason: text);
      final fragments = searchFragments(text, query).toList();
      expect(fragments.map((part) => part.text).join(), text);
      expect(fragments.any((part) => part.match), isTrue);
    }
    final hits = searchFragments('𠀀和朋友一起看书。', '朋友，看书').where((p) => p.match);
    expect(hits.map((p) => p.text), ['朋友', '看书']);
  });
}
