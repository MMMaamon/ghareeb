import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/cloud/participation.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/impact/impact.dart';

void main() {
  const day = '2026-12-17';
  Json member(String id) => {
    'id': id,
    'name': id,
    'avatar': 1,
    'points': 0,
    'created_at': '2026-12-10T00:00:00Z',
  };
  Json answer(String id) => {
    'day_id': day,
    'author_id': id,
    'option_id': 'ask',
    'note': 'اختيار $id',
  };
  Json response() => {
    'me': member('alice'),
    'members': [member('bob'), member('carol')],
    'day_id': day,
    'mine': null,
    'others': [answer('bob'), answer('carol')],
    'moderator': false,
    'reports': [
      {'day_id': day, 'option_id': 'pair', 'body': 'بلاغ خاص'},
    ],
    'suggestions': [
      {
        'member_id': 'bob',
        'agreed_day': day,
        'shared_option': 'ask',
        'also_day': '2026-12-16',
        'differed_day': '2026-12-15',
      },
    ],
  };
  test(
    'Connected projection drops locked responses and unauthorized reports and matches',
    () {
      final result = decodeBoard(response());
      expect(jsonEncode(result), isNot(contains('اختيار bob')));
      expect(jsonEncode(result), isNot(contains('بلاغ خاص')));
      final board = Community.fromJson(result);
      expect(board.scenario!.others, isEmpty);
      expect(board.scenario!.scenario.title, 'الخروجة');
      expect(board.suggestions, isEmpty);
      expect(board.pilot, isFalse);
      expect(board.discoverable, isFalse);
    },
  );
  test(
    'Server choices use the same display strings without introducing fictional members',
    () {
      final board = Community.fromJson(
        decodeBoard({
          ...response(),
          'mine': answer('alice'),
          'discoverable': true,
          'blocked': [member('carol')],
          'moderator': true,
          'my_impacts': {'scenario:$day:bob': 'relief'},
          'impact_summary': ['support'],
        }),
      );
      expect(board.scenario!.others.single.authorId, 'bob');
      expect(board.suggestions.single.title, 'الخروجة');
      expect(board.suggestions.single.sharedChoice, 'أسأله إيه يناسبه');
      expect(board.myImpacts['scenario:$day:bob'], ImpactKind.relief);
      expect(board.impactSummary, [ImpactKind.support]);
      expect(board.reports.single['body'], contains('أرتّب معاه خروجة لوحدنا'));
      expect(board.members.keys, unorderedEquals(['alice', 'bob']));
    },
  );
  test('Reject an answer belonging to another member or a different day', () {
    for (final mine in [
      answer('bob'),
      {...answer('alice'), 'day_id': '2026-12-16'},
    ]) {
      expect(
        () => decodeBoard({...response(), 'mine': mine}),
        throwsFormatException,
      );
    }
  });
  test(
    'Late server upgrade preserves old reports, suggestions and daily choices',
    () {
      const old = '2026-12-24';
      final board = Community.fromJson(
        decodeBoard({
          ...response(),
          'day_id': old,
          'fortnight_since': '2026-12-25',
          'mine': {...answer('alice'), 'day_id': old},
          'others': [
            {...answer('bob'), 'day_id': old},
          ],
          'moderator': true,
          'reports': [
            {'day_id': old, 'option_id': 'ask', 'body': 'التفاصيل'},
          ],
          'discoverable': true,
          'suggestions': [
            {
              'member_id': 'bob',
              'agreed_day': old,
              'shared_option': 'ask',
              'also_day': '2026-12-23',
            },
          ],
        }),
      );
      expect(board.scenario!.scenario.id, 'outing');
      expect(board.scenario!.others.single.scenarioId, 'outing');
      expect(board.reports.single['body'], contains('الخروجة'));
      expect(board.suggestions.single.sharedChoice, 'أسأله إيه يناسبه');
      expect(board.suggestions.single.alsoAgreed, 'آخر الأسبوع');
      final fresh = Community.fromJson(
        decodeBoard({
          ...response(),
          'day_id': '2026-12-25',
          'fortnight_since': '2026-12-25',
        }),
      );
      expect(fresh.scenario!.scenario.id, 'rain');
      expect(fresh.scenario!.others, isEmpty);
    },
  );

  test('Disabled discovery never parses stale match evidence', () {
    final raw = {
      ...response(),
      'discoverable': false,
      'suggestions': ['invalid'],
    };
    expect(Community.fromJson(decodeBoard(raw)).suggestions, isEmpty);
    expect(decodeBoard({...raw, 'me': null}), {'me': null});
  });
}
