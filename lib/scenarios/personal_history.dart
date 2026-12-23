import '../data/repository.dart';
import 'catalog.dart';
import 'scenario.dart';

/// The journal is a read-only view of choices that already exist on this
/// installation. It is not written to storage or used to authorize discovery.
final class PersonalHistory {
  PersonalHistory._(this.todayId, this.answers, this.comparableCount);

  static const windowDays = 30;
  final String todayId;
  final List<ScenarioAnswer> answers;
  final int comparableCount;

  /// Index the local board by calendar date, not by 24-hour intervals. Never
  /// pass another person's data or duplicate the current answer in this field.
  static List<Json> previousDays(
    DateTime now,
    Map<String, ScenarioAnswer> saved,
    String member,
  ) {
    final result = <Json>[];
    for (var i = 1; i < windowDays; i++) {
      final day = dayIdFor(DateTime.utc(now.year, now.month, now.day - i));
      final answer = saved[day];
      if (answer != null && answer.authorId == member && answer.dayId == day) {
        result.add(answer.toJson());
      }
    }
    return result;
  }

  /// Only today's authoritative response can unlock today's entry. The
  /// history key is absent on boards that do not provide a private archive.
  static PersonalHistory? read({
    required String owner,
    required ScenarioDay today,
    required Object? previous,
  }) {
    if (previous is! List || previous.length >= windowDays) return null;
    final date = DateTime.tryParse('${today.dayId}T00:00:00Z');
    if (date == null || dayIdFor(date) != today.dayId) return null;
    final earliest = dayIdFor(
      date.subtract(const Duration(days: windowDays - 1)),
    );
    final byDate = <String, ScenarioAnswer>{};
    final distinct = <String>{};
    void collect(ScenarioAnswer answer) {
      if (answer.authorId != owner ||
          answer.note.runes.length > 280 ||
          byDate.containsKey(answer.dayId)) {
        return;
      }
      final Scenario prompt;
      try {
        prompt = scenarioForAnswer(answer);
      } on FormatException {
        return;
      }
      if (answer.dayId == today.dayId && prompt.id != today.scenario.id) return;
      if (!prompt.options.containsKey(answer.optionId)) return;
      byDate[answer.dayId] = answer;
      if (prompt.comparable && answer.optionId != 'other') {
        distinct.add(prompt.id);
      }
    }

    if (today.mine case final ScenarioAnswer mine) {
      if (mine.dayId == today.dayId) collect(mine);
    }
    for (final raw in previous) {
      if (raw is! Json ||
          raw['author_id'] != owner ||
          raw['day_id'] is! String ||
          raw['option_id'] is! String ||
          (raw['scenario_id'] != null && raw['scenario_id'] is! String) ||
          (raw['note'] != null && raw['note'] is! String)) {
        continue;
      }
      final answer = ScenarioAnswer.fromJson(raw);
      final id = answer.dayId;
      if (id.compareTo(earliest) < 0 || id.compareTo(today.dayId) >= 0) {
        continue;
      }
      final day = DateTime.tryParse('${id}T00:00:00Z');
      if (day != null && dayIdFor(day) == id) collect(answer);
    }
    final ordered = byDate.values.toList()
      ..sort((a, b) => b.dayId.compareTo(a.dayId));
    return PersonalHistory._(
      today.dayId,
      List.unmodifiable(ordered),
      distinct.length,
    );
  }
}
