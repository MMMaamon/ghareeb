import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/scenarios/visibility.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 12, 17, 12);

  test(
    'keys distinguish content types, preserve answer IDs and reject invalid data',
    () {
      const refs = [
        ContentRef.post('same'),
        ContentRef.reply('same'),
        ContentRef.scenario('2026-12-17:m2'),
      ];
      expect(refs.toSet(), hasLength(3));
      for (final target in refs) {
        expect(ContentRef.parse(target.key), target);
        for (final kind in ImpactKind.values) {
          final record = ImpactRecord(
            senderId: 'a',
            target: target,
            kind: kind,
            createdAt: now,
          );
          expect(
            ImpactRecord.fromJson(record.toJson()).toJson(),
            record.toJson(),
          );
        }
      }
      for (final key in [null, 1, 'post', 'reply:', 'post:  ', 'bad:p']) {
        expect(() => ContentRef.parse(key), throwsA(isA<CommunityError>()));
      }
      expect(() => ImpactKind.parse('helpful'), throwsA(isA<CommunityError>()));
    },
  );

  test('same choice does not refresh its date or affect another sender', () {
    final records = <ImpactRecord>[];
    const target = ContentRef.reply('same');
    final authors = {target.key: 'owner'};
    void write(
      String sender,
      ImpactKind? kind, {
      int days = 0,
      Set<String> excluded = const {},
    }) => setImpactRecord(
      records,
      senderId: sender,
      target: target,
      kind: kind,
      now: now.add(Duration(days: days)),
      visibleAuthors: authors,
      excludedMembers: excluded,
    );

    write('a', ImpactKind.laughter);
    write('b', ImpactKind.support);
    write('a', ImpactKind.laughter, days: 10);
    expect(records, hasLength(2));
    expect(records.first.createdAt, now);
    write('a', ImpactKind.relief, days: 11);
    expect(records, hasLength(2));
    expect(records.first.kind, ImpactKind.relief);
    expect(records.first.createdAt, now.add(const Duration(days: 11)));
    for (final excluded in [
      {'b'},
      {'owner'},
    ]) {
      expect(
        () => write('b', null, excluded: excluded),
        throwsA(isA<CommunityError>()),
      );
      expect(
        ownImpactNames(
          records,
          senderId: 'b',
          visibleAuthors: authors,
          excludedMembers: excluded,
        ),
        isEmpty,
      );
    }
    write('a', null);
    write('a', null);
    expect(records.single.senderId, 'b');
    expect(records.single.kind, ImpactKind.support);
  });

  group('repository', () {
    late SharedPreferences prefs;
    late DemoRepository repo;
    Future<Community> read() async => Community.fromJson(await repo.load());
    Future<void> set(ContentRef target, ImpactKind? kind) => repo.mutate(
      'gh_set_impact',
      {'p_target': target.key, 'p_kind': kind?.name},
    );
    Future<void> block(String author) =>
        repo.mutate('gh_block', {'p_member': author, 'p_blocked': true});

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      repo = DemoRepository(prefs, clock: () => now);
      await repo.mutate('gh_join', {
        'p_avatar': 1,
        'p_alias': aliases[1],
        'p_birth': '1994-05-06',
      });
    });

    test(
      'explicit change, retry and removal survive reopening, old votes untouched',
      () async {
        const post = ContentRef.post('t0');
        const reply = ContentRef.reply('t0-r0');
        final before = (await read()).entries[post.id]!;
        await Future.wait([
          set(post, ImpactKind.laughter),
          set(post, ImpactKind.laughter),
        ]);
        await set(reply, ImpactKind.support);
        await set(post, ImpactKind.relief);
        await prefs.reload();
        repo = DemoRepository(prefs, clock: () => now);
        final board = await read();
        expect(board.myImpacts, {
          post.key: ImpactKind.relief,
          reply.key: ImpactKind.support,
        });
        expect(board.impactSummary, isEmpty);
        expect(board.entries[post.id]!.helpful, before.helpful);
        await set(post, null);
        await set(post, null);
        expect((await read()).myImpacts, {reply.key: ImpactKind.support});
        await block(before.authorId);
        expect((await read()).myImpacts, isEmpty);
        await expectLater(
          set(post, ImpactKind.relief),
          throwsA(isA<CommunityError>()),
        );
        await expectLater(
          set(reply, ImpactKind.relief),
          throwsA(isA<CommunityError>()),
        );
      },
    );

    test('reject missing, wrong-type, self and unknown choices', () async {
      await repo.mutate('gh_publish', {
        'p_topic': 'life',
        'p_kind': 'story',
        'p_body': 'يوم جميل',
        'p_parent': null,
      });
      final board = await read();
      final own = board.threads.singleWhere(
        (item) => item.authorId == board.me!.id,
      );
      for (final target in [
        const ContentRef.post('missing'),
        const ContentRef.reply('t0'),
        const ContentRef.post('t0-r0'),
        ContentRef.post(own.id),
      ]) {
        await expectLater(
          set(target, ImpactKind.support),
          throwsA(isA<CommunityError>()),
        );
      }
      await expectLater(
        repo.mutate('gh_set_impact', {
          'p_target': 'post:t0',
          'p_kind': 'helpful',
        }),
        throwsA(isA<CommunityError>()),
      );
      expect((await read()).myImpacts, isEmpty);
    });

    test(
      'the answer lock, ownership and subsequent blocking apply to scenario impacts',
      () async {
        final day = (await read()).scenario!.dayId;
        final sample = sampleAnswers(day).first;
        final answer = ContentRef.scenario(sample.id);
        await expectLater(
          set(answer, ImpactKind.relief),
          throwsA(isA<CommunityError>()),
        );
        await repo.mutate('gh_answer_scenario', {
          'p_day': day,
          'p_option': 'other',
          'p_note': '',
        });
        final mine = (await read()).scenario!.mine!;
        await expectLater(
          set(ContentRef.scenario(mine.id), ImpactKind.relief),
          throwsA(isA<CommunityError>()),
        );
        await set(answer, ImpactKind.perspective);
        expect((await read()).myImpacts, {answer.key: ImpactKind.perspective});
        await block(sample.authorId);
        expect((await read()).myImpacts, isEmpty);
        await expectLater(
          set(answer, ImpactKind.relief),
          throwsA(isA<CommunityError>()),
        );
      },
    );
  });
}
