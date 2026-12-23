import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/discovery/matcher.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/scenarios/scenario.dart';

void main() {
  final today = DateTime(2026, 12, 19, 23, 59);
  const days = ['2026-12-17', '2026-12-18', '2026-12-19'];
  const choices = ['ask', 'message', 'later'];

  DiscoveryProfile profile(
    String id, {
    List<String> dates = days,
    List<String> options = choices,
    bool enabled = true,
    Set<String> blocked = const {},
    bool suspended = false,
  }) => DiscoveryProfile(
    id: id,
    discoverable: enabled,
    blocked: blocked,
    suspended: suspended,
    answers: [
      for (final (i, day) in dates.indexed)
        ScenarioAnswer(
          authorId: id,
          dayId: day,
          optionId: options[i],
          note: 'نص خاص لا يظهر في الترشيح',
        ),
    ],
  );

  List<Suggestion> compare(DiscoveryProfile peer, {DiscoveryProfile? viewer}) =>
      matchProfiles(
        now: today,
        viewer: viewer ?? profile('me'),
        candidates: [peer],
      );

  test('2 of 3 yields grounded examples, no private notes or score', () {
    final item = compare(
      profile('peer', options: ['ask', 'message', 'walk']),
    ).single;
    expect(item.title, 'الاعتذار');
    expect(item.sharedChoice, 'أبعتله اعتذار دلوقتي');
    expect(item.alsoAgreed, 'الخروجة');
    expect(item.differed, 'وقت الصحاب');
    expect(
      item.toJson().keys,
      unorderedEquals([
        'member_id',
        'title',
        'shared_choice',
        'also_agreed',
        'differed',
      ]),
    );
    expect(jsonEncode(item.toJson()), isNot(contains('نص خاص')));
    expect(Suggestion.fromJson(item.toJson()).toJson(), item.toJson());
    expect(compare(profile('peer')).single.differed, isNull);
  });

  test('2 of 2, 1 of 3 and a third non-comparable choice do not qualify', () {
    expect(compare(profile('peer', dates: days.take(2).toList())), isEmpty);
    expect(compare(profile('peer', options: ['ask', 'call', 'walk'])), isEmpty);
    for (final invalid in ['other', 'bogus']) {
      final options = ['ask', 'message', invalid];
      expect(compare(profile('peer', options: options)), isEmpty);
      expect(
        compare(profile('peer'), viewer: profile('me', options: options)),
        isEmpty,
      );
    }
  });

  test(
    'both participants must be available, opted in, unblocked and distinct',
    () {
      for (final peer in [
        profile('me'),
        profile('peer', enabled: false),
        profile('peer', blocked: {'me'}),
        profile('peer', suspended: true),
        DiscoveryProfile(id: 'peer', answers: profile('peer').answers),
        DiscoveryProfile(
          id: 'peer',
          answers: profile('me').answers,
          discoverable: true,
        ),
      ]) {
        expect(compare(peer), isEmpty);
      }
      for (final viewer in [
        profile('me', enabled: false),
        profile('me', blocked: {'peer'}),
        profile('me', suspended: true),
      ]) {
        expect(compare(profile('peer'), viewer: viewer), isEmpty);
      }
    },
  );

  test(
    'only the last 30 device dates count, excluding future or invalid dates',
    () {
      List<Suggestion> at(DateTime date) => matchProfiles(
        now: date,
        viewer: profile('me'),
        candidates: [profile('peer')],
      );
      expect(at(DateTime(2026, 12, 18, 23, 59)), isEmpty);
      expect(at(DateTime(2027, 1, 15, 23, 59)), hasLength(1));
      expect(at(DateTime(2027, 1, 16)), isEmpty);
      expect(
        compare(profile('peer', dates: [...days.take(2), '2026-12-49'])),
        isEmpty,
      );
    },
  );

  test('three answers to one recurring question do not unlock discovery', () {
    const repeated = ['2026-12-03', '2026-12-10', '2026-12-17'];
    const same = ['ask', 'ask', 'ask'];
    expect(
      compare(
        profile('peer', dates: repeated, options: same),
        viewer: profile('me', dates: repeated, options: same),
      ),
      isEmpty,
    );
  });

  test('sensitive or confessional topics must opt out by default', () {
    for (final id in ['sensitive', 'confession']) {
      expect(
        matchProfiles(
          now: today,
          viewer: profile('me'),
          candidates: [profile('peer')],
          scenarioAt: (day) => day == days.last
              ? Scenario(
                  id: id,
                  title: id,
                  question: '?',
                  options: const {'later': 'x'},
                )
              : scenarioForDay(day),
        ),
        isEmpty,
      );
    }
  });

  test(
    'eligible profiles rotate daily, independent of score or source order',
    () {
      List<String> rotated(DateTime date, List<String> ids) => matchProfiles(
        now: date,
        viewer: profile('me'),
        candidates: ids.map((id) => profile(id)),
      ).map((item) => item.memberId).toList();
      const ids = ['A', 'B', 'C'];
      final first = rotated(today, ids);
      expect(rotated(today, ids.reversed.toList()), first);
      expect(rotated(DateTime(2026, 12, 20), ids), [
        ...first.skip(1),
        first.first,
      ]);
    },
  );

  test(
    'server evidence is localized from known choices, without free text',
    () {
      final evidence = {
        'member_id': 'peer',
        'agreed_day': days.first,
        'shared_option': 'ask',
        'also_day': days[1],
        'differed_day': days.last,
        'note': 'بيانات خاصة',
      };
      final result = Suggestion.fromServer(evidence);
      expect(result.sharedChoice, 'أسأله إيه يناسبه');
      expect(result.differed, 'وقت الصحاب');
      expect(result.alsoAgreed, 'الاعتذار');
      expect(jsonEncode(result.toJson()), isNot(contains('بيانات خاصة')));
      for (final invalid in ['other', 'call', 'bad']) {
        expect(
          () => Suggestion.fromServer({...evidence, 'shared_option': invalid}),
          throwsFormatException,
        );
      }
    },
  );
}
