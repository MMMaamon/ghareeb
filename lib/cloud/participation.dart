import '../data/repository.dart';
import '../discovery/matcher.dart';
import '../l10n/catalog.dart';
import '../scenarios/catalog.dart';
import '../scenarios/scenario.dart';

/// API 3 includes the calendar cutoff. Only the server can unlock responses.
/// Do not import fictional answers or infer eligibility from cached posts.
Json decodeBoard(Json raw) {
  final me = raw['me'];
  if (me == null) return {'me': null};
  final day = raw['day_id'] as String;
  final since = raw['fortnight_since'] as String? ?? fortnightStart;
  final prompt = scenarioForDay(day, fortnightSince: since);
  ScenarioAnswer readAnswer(Json row) =>
      ScenarioAnswer.fromJson({...row, 'scenario_id': prompt.id});
  final own = raw['mine'];
  final mine = own == null ? null : readAnswer(own as Json);
  if (mine != null &&
      (mine.authorId != (me as Json)['id'] ||
          mine.dayId != day ||
          !prompt.options.containsKey(mine.optionId))) {
    throw const FormatException('Wrong daily answer');
  }
  final reports = raw['moderator'] == true
      ? _rows(
          raw['reports'],
        ).map((row) => presentModerationContent(row, since)).toList()
      : <Json>[];
  final enabled = raw['discoverable'] == true;
  return {
    for (final key in [
      'me',
      'members',
      'posts',
      'blocked',
      'moderator',
      'my_impacts',
      'impact_summary',
    ])
      key: raw[key],
    'reports': reports,
    'pilot': raw['pilot'] == true,
    'discoverable': enabled,
    'scenario': ScenarioDay(
      dayId: day,
      scenario: prompt,
      mine: mine,
      others: mine == null
          ? const []
          : _rows(raw['others']).map(readAnswer).toList(),
    ).toJson(),
    'suggestions': [
      if (enabled)
        for (final item in _rows(raw['suggestions']))
          Suggestion.fromServer(item, fortnightSince: since).toJson(),
    ],
  };
}

Iterable<Json> _rows(Object? data) =>
    (data as List<dynamic>? ?? const []).cast<Json>();

/// Both initial reports and second reviews show the selected Arabic
/// choice from the calendar that was active on the answer's date.
Json presentModerationContent(Json row, [String? calendarStart]) {
  final day = row['day_id'];
  if (day == null) return row;
  final since =
      calendarStart ?? row['fortnight_since'] as String? ?? fortnightStart;
  final scenario = scenarioForDay(day as String, fortnightSince: since);
  final option = scenario.options[row['option_id']];
  return {
    ...row,
    'body': [
      tr('لو مكانك · {0}', [scenario.title]),
      if (option != null) option,
      if (row['body'] is String && (row['body'] as String).isNotEmpty)
        row['body'] as String,
    ].join('\n'),
  };
}
