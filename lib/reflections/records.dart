import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/demo.dart';
import '../scenarios/catalog.dart';
import '../scenarios/scenario.dart';
import '../scenarios/personal_history.dart';

// Reading starts only when the member explicitly opens the history dialog.
// Dismissing it drops the derived data. A reload never shows a stale snapshot.
final myReflectionsProvider = FutureProvider.autoDispose<List<Reflection>>((
  ref,
) async {
  final source = ref.watch(repositoryProvider);
  if (source is! DemoRepository) return const [];
  final board = ref.watch(communityProvider).asData?.value;
  final viewer = board?.me?.id;
  final day = board?.scenario?.dayId;
  if (viewer == null || day == null) return const [];
  return reflectOnAnswers(await source.myAnswers(), viewer: viewer, today: day);
}, retry: (_, _) => null);

/// Read-only view of a confirmed choice. No sample replies or drafts.
final class Reflection {
  const Reflection({
    required this.day,
    required this.scenario,
    required this.choice,
    required this.note,
    required this.outsideWindow,
    required this.optionId,
    required this.previous,
  });

  final DateTime day;
  final Scenario scenario;
  final String choice, note, optionId;
  final bool outsideWindow;
  bool get other => optionId == 'other';
  final ({DateTime day, String choice})? previous;

  String get dayId => dayIdFor(day);
}

List<Reflection> reflectOnAnswers(
  Iterable<ScenarioAnswer> answers, {
  required String viewer,
  required String today,
}) {
  // Calendar days, even if daylight saving time changed between answers.
  final now = DateTime.parse('${today}T00:00:00Z');
  final own =
      answers
          .where((a) => a.authorId == viewer && a.dayId.compareTo(today) <= 0)
          .toList()
        ..sort((a, b) => a.dayId.compareTo(b.dayId));
  final earlier = <String, ({DateTime day, String choice})>{};
  final rows = <Reflection>[];
  for (final answer in own) {
    final day = DateTime.tryParse('${answer.dayId}T00:00:00Z');
    if (day == null || dayIdFor(day) != answer.dayId) continue;
    // Resolve the original catalogue edition, not today's rotation.
    final Scenario scenario;
    try {
      scenario = scenarioForAnswer(answer);
    } on FormatException {
      continue;
    }
    final choice = scenario.options[answer.optionId];
    if (choice == null) continue;
    rows.add(
      Reflection(
        day: day,
        scenario: scenario,
        choice: choice,
        note: answer.note,
        optionId: answer.optionId,
        outsideWindow: now.difference(day).inDays >= PersonalHistory.windowDays,
        previous: earlier[scenario.id],
      ),
    );
    earlier[scenario.id] = (day: day, choice: choice);
  }
  return List.unmodifiable(rows.reversed);
}
