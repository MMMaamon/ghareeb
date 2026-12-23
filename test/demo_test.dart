import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/encounters.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/data/text_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';

Matcher fails(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

List<Json> rows(Json state, [String key = 'posts']) =>
    (state[key] as List<dynamic>).cast<Json>();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late DemoRepository repo;
  late DateTime now;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime.utc(2026, 12, 16, 9);
    repo = DemoRepository(prefs, clock: () => now);
  });

  Future<void> join({
    String date = '2008-12-16',
    int avatar = 4,
    String? alias,
  }) => repo.mutate('gh_join', {
    'p_birth': date,
    'p_avatar': avatar,
    'p_alias': alias ?? aliases[avatar],
  });

  Future<void> publish(String body, {Object? parent, String topic = 'life'}) =>
      repo.mutate('gh_publish', {
        'p_topic': topic,
        'p_kind': parent == null ? 'story' : 'reply',
        'p_body': body,
        'p_parent': parent,
      });

  Future<void> vote(Object? id) => repo.mutate('gh_vote', {'p_post': id});
  Future<void> block(Object? id, bool value) =>
      repo.mutate('gh_block', {'p_member': id, 'p_blocked': value});
  Future<void> report(Object? id, [String reason = 'إساءة']) =>
      repo.mutate('gh_report', {'p_post': id, 'p_reason': reason});

  test('unjoined visitors cannot read the board, write or moderate', () async {
    expect(repo.demo, isTrue);
    final state = await repo.load();
    expect(state['me'], isNull);
    expect(rows(state), isEmpty);
    expect(rows(state, 'members'), isEmpty);
    await expectLater(publish('نصيحة'), fails('gh_forbidden'));
    await expectLater(vote('p'), fails('gh_forbidden'));
    await expectLater(repo.mutate('gh_review', {}), fails('gh_forbidden'));
    expect(prefs.getKeys(), isEmpty);
  });

  test('age threshold, malformed dates and invalid avatar pairs', () async {
    for (final date in [
      '2008-12-17',
      '2028-02-29',
      '1906-12-15',
      '2000-02-31',
      '',
      '2008-1-3',
    ]) {
      await expectLater(join(date: date), fails('gh_age'));
    }
    await expectLater(join(alias: 'اسم خاص'), fails('gh_invalid'));
    await expectLater(join(avatar: 99, alias: 'لا'), fails('gh_invalid'));
    expect(prefs.getKeys(), isEmpty);
    await join();
    expect((await repo.load())['me'], isNotNull);
  });

  test('leap day does not unlock on February 28', () async {
    now = DateTime.utc(2026, 2, 28, 23, 59, 59);
    await expectLater(join(date: '2008-02-29'), fails('gh_age'));
    now = now.add(const Duration(seconds: 1));
    await join(date: '2008-02-29');
  });

  test(
    'one immutable persona survives restart without birth date or phone',
    () async {
      final first = join();
      await expectLater(join(avatar: 6), fails('gh_taken'));
      await first;
      final me = (await repo.load())['me'] as Json;
      expect(me['name'], startsWith(aliases[4]));
      expect(me['avatar'], 4);
      for (final key in prefs.getKeys()) {
        final raw = prefs.getString(key)!;
        for (final field in ['2008-12-16', 'birth', 'phone', 'account_id']) {
          expect(raw, isNot(contains(field)));
        }
      }
      await prefs.reload();
      repo = DemoRepository(prefs);
      expect((await repo.load())['me'], equals(me));
      await expectLater(join(avatar: 0), fails('gh_taken'));
      await expectLater(repo.mutate('gh_review', {}), fails('gh_forbidden'));
    },
  );

  test(
    'seed data decodes across all five topics with questions, stories and replies',
    () async {
      await join();
      final board = await repo.load();
      final feed = Community.fromJson(board);
      expect(feed.me, isNotNull);
      expect(feed.threads, hasLength(10));
      expect(feed.threads.first.kind, 'ask');
      expect(feed.replies[feed.threads.first.id], hasLength(3));
      expect(feed.entries, hasLength(36));
      final people = rows(board, 'members');
      expect(people.map((p) => p['name']).toSet(), hasLength(people.length));
      final posts = rows(board);
      for (final topic in ['work', 'relations', 'money', 'mind', 'life']) {
        final roots = posts.where(
          (p) => p['topic'] == topic && p['parent_id'] == null,
        );
        expect(roots.map((p) => p['kind']), containsAll(['ask', 'story']));
        for (final post in roots) {
          expect(posts.any((p) => p['parent_id'] == post['id']), isTrue);
        }
      }
      for (final member in people) {
        final authored = posts.where((p) => p['author_id'] == member['id']);
        expect(
          member['points'],
          5 * authored.fold<int>(0, (sum, p) => sum + (p['helpful'] as int)),
        );
      }
    },
  );

  test(
    'The old friend discussion keeps both sides of the exchange after restart',
    () async {
      await join();
      final feed = Community.fromJson(await DemoRepository(prefs).load());
      final replies = feed.replies['t8']!;
      expect(replies.map((r) => r.id), ['t8-r0', 't8-r1', 't8-r2', 't8-r3']);
      expect(replies.map((r) => r.authorId), ['m7', 'm3', 'm4', 'm3']);
      expect(replies.map((r) => r.replyTo), [null, null, 't8-r1', 't8-r2']);
      expect(replies[2].translationSource, contains('قصّرت في حقه'));
      expect(replies[3].translationSource, contains('اعتذرت له'));
      final start = encountersFor(
        feed,
        'm3',
      ).singleWhere((row) => row.response.id == 't8-r1');
      expect(start.followUp, same(replies[2]));
      expect(conversationTail(feed, start).single, same(replies[3]));

      await block('m3', true);
      final hidden = Community.fromJson(await repo.load());
      expect(hidden.entries['t8-r2']!.replyTo, isNull);
      expect(conversationTail(hidden, start), isEmpty);
    },
  );

  test(
    'A new board has two separate exchanges and retains the earlier conversation',
    () async {
      await join();
      final feed = Community.fromJson(await repo.load());
      expect(featuredConversation(feed)?.id, 't7-r0');
      for (final (person, start, follow, last) in [
        ('m5', 't7-r1', 't7-r3', 't7-r4'),
        ('m0', 't7-r0', 't7-r2', 't7-r5'),
      ]) {
        final row = encountersFor(
          feed,
          person,
        ).singleWhere((e) => e.response.id == start);
        expect(row.followUp?.id, follow);
        expect(conversationTail(feed, row).single.id, last);
      }
      await block('m0', true);
      final hidden = Community.fromJson(await repo.load());
      expect(featuredConversation(hidden)?.id, 't7-r1');
      await block('m5', true);
      final original = Community.fromJson(await repo.load());
      expect(featuredConversation(original)?.id, 't8-r1');
    },
  );

  test('Opening an older board does not insert new example replies', () async {
    await join();
    const key = 'ghareeb.demo.v2';
    final saved = jsonDecode(prefs.getString(key)!) as Json;
    rows(saved).removeWhere(
      (r) => const {
        't8-r2',
        't8-r3',
        't7-r2',
        't7-r3',
        't7-r4',
        't7-r5',
      }.contains(r['id']),
    );
    final original = jsonEncode(saved);
    await prefs.setString(key, original);
    final feed = Community.fromJson(await DemoRepository(prefs).load());
    expect(feed.replies['t8']!.map((r) => r.id), ['t8-r0', 't8-r1']);
    expect(feed.replies['t7']!.map((r) => r.id), ['t7-r0', 't7-r1']);
    expect(prefs.getString(key), original);
  });

  test(
    'votes toggle counts and award exactly five points to the author',
    () async {
      await join();
      final state = await repo.load();
      for (final original in rows(state).take(2)) {
        int points(Json data) =>
            rows(
                  data,
                  'members',
                ).firstWhere((m) => m['id'] == original['author_id'])['points']
                as int;
        await vote(original['id']);
        final after = await repo.load();
        final post = rows(after).firstWhere((p) => p['id'] == original['id']);
        expect(post['voted'], isTrue);
        expect(post['helpful'], (original['helpful'] as int) + 1);
        expect(points(after), points(state) + 5);
        await vote(original['id']);
        expect(await repo.load(), equals(state));
      }
      await publish('مشاركة جديدة');
      final own = rows(await repo.load()).first;
      await expectLater(vote(own['id']), fails('gh_forbidden'));
      await expectLater(report(own['id']), fails('gh_forbidden'));
      await expectLater(block(own['author_id'], true), fails('gh_forbidden'));
    },
  );

  test(
    'reports persist privately and are deduplicated across launches',
    () async {
      await join();
      final post = rows(await repo.load()).first;
      await expectLater(report(post['id'], ' '), fails('gh_invalid'));
      await expectLater(report(post['id'], 'ك' * 201), fails('gh_invalid'));
      await report(post['id']);
      await prefs.reload();
      repo = DemoRepository(prefs);
      await expectLater(report(post['id']), fails('gh_duplicate'));
      final board = await repo.load();
      expect(board['moderator'], isFalse);
      expect(board['reports'], isEmpty);
    },
  );

  test(
    'blocking hides the whole thread and disallows stale mutations',
    () async {
      await join();
      final root = rows(await repo.load()).first;
      final author = root['author_id'];
      final id = root['id'];
      await publish('رد من القارئ', parent: id);
      final original = await repo.load();
      final reply = rows(original).first;
      expect(reply['topic'], root['topic']);
      await expectLater(
        publish('رد متداخل', parent: reply['id']),
        fails('gh_missing'),
      );
      await block(author, true);
      await block(author, true);
      final hidden = await repo.load();
      expect(rows(hidden, 'blocked').single['id'], author);
      expect(rows(hidden, 'members').any((m) => m['id'] == author), isFalse);
      expect(
        rows(
          hidden,
        ).any((p) => p['parent_id'] == id || p['author_id'] == author),
        isFalse,
      );
      await expectLater(vote(id), fails('gh_missing'));
      await expectLater(report(id), fails('gh_missing'));
      await expectLater(publish('رد جديد', parent: id), fails('gh_missing'));
      await block(author, false);
      expect(await repo.load(), equals(original));
    },
  );

  test(
    'filter handles Arabic obfuscation, mixed numerals and private contacts',
    () async {
      await join();
      final id = rows(await repo.load()).first['id'];
      for (final phrase in [
        'يَا حـمَااار',
        'يا غ\u200bبـي',
        'يا ك ل ب',
        'يا شـرمـوط',
        'اِبْن وِسْخَة',
        'بقولك يا غبي',
        'والله هقتلك لو شفتك',
      ]) {
        await expectLater(publish(phrase), fails('gh_abuse'));
        await expectLater(publish(phrase, parent: id), fails('gh_abuse'));
      }
      for (final phrase in [
        'رقمي ٠١٢-٣٤٥٦',
        '۱٢34 ٥٦۷',
        'test@example.org',
        'موقعي https://example.org',
        'www.example.org',
      ]) {
        await expectLater(publish(phrase), fails('gh_contact'));
      }
      for (final phrase in ['   ', 'ك' * 1201, '\u200f\u200d', '...']) {
        await expectLater(publish(phrase), fails('gh_invalid'));
      }
      await expectLater(publish('موضوع', topic: 'bogus'), fails('gh_invalid'));
      await publish(' أحب تصوير حيوان أليف عند دخول البيت. ');
      expect(
        rows(await repo.load()).first['body'],
        'أحب تصوير حيوان أليف عند دخول البيت.',
      );
      for (final phrase in [
        'أنا حاسس إني غبي ومش بفهم',
        'معايا كلب صغير وعايز أربيه',
        'كنا مع بعض 2019-2024',
        'جوزي قالي والله هقتلك',
      ]) {
        expect(screenDemoText(phrase), phrase);
      }
    },
  );

  test(
    'rolling quotas survive concurrent taps, blocking and restart',
    () async {
      await join();
      final roots = rows(
        await repo.load(),
      ).where((p) => p['parent_id'] == null).toList();
      await Future.wait([for (var i = 0; i < 3; i++) publish('تجربة $i')]);
      await expectLater(publish('رابعة'), fails('gh_limit'));
      for (var i = 0; i < 10; i++) {
        await publish('مشاركة $i', parent: roots.first['id']);
      }
      await block(roots.first['author_id'], true);
      await prefs.reload();
      repo = DemoRepository(prefs, clock: () => now);
      now = now.add(const Duration(hours: 23, minutes: 59));
      await expectLater(publish('رابعة'), fails('gh_limit'));
      await expectLater(
        publish('أحد عشر', parent: roots[1]['id']),
        fails('gh_limit'),
      );
      now = now.add(const Duration(minutes: 1));
      await publish('نشر بعد يوم');
      await publish('رد بعد يوم', parent: roots[1]['id']);
      now = now.add(const Duration(days: 6));
      for (var i = 0; i < 30; i++) {
        await publish('تعليق اليوم $i');
      }
      await expectLater(publish('أكثر من ثلاثين'), fails('gh_limit'));
    },
  );
}
