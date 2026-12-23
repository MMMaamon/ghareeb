import '../data/repository.dart';
import '../l10n/catalog.dart';
import '../scenarios/catalog.dart';
import '../scenarios/scenario.dart';
import '../scenarios/visibility.dart';

/// Opt-in, blocking and suspension are checked independently for each party.
/// Discovery has no access to reactions, reputation or contact settings.
class DiscoveryProfile {
  const DiscoveryProfile({
    required this.id,
    required this.answers,
    this.discoverable = false,
    this.blocked = const {},
    this.suspended = false,
  });

  final String id;
  final Iterable<ScenarioAnswer> answers;
  final Set<String> blocked;
  final bool discoverable, suspended;

  bool get eligible => discoverable && !suspended;
}

/// A card can only describe choices from the catalogue. It never contains
/// private notes or the other person's actual choice on a disagreement.
class Suggestion {
  const Suggestion({
    required this.memberId,
    required String title,
    required String sharedChoice,
    required String alsoAgreed,
    String? differed,
  }) : _title = title,
       _sharedChoice = sharedChoice,
       _alsoAgreed = alsoAgreed,
       _differed = differed;

  factory Suggestion.fromJson(Json json) => Suggestion(
    memberId: json['member_id'] as String,
    title: json['title'] as String,
    sharedChoice: json['shared_choice'] as String,
    alsoAgreed: json['also_agreed'] as String,
    differed: json['differed'] as String?,
  );

  factory Suggestion.fromServer(
    Json map, {
    String fortnightSince = fortnightStart,
  }) {
    Scenario prompt(String day) =>
        scenarioForDay(day, fortnightSince: fortnightSince);
    final agreed = prompt(map['agreed_day'] as String);
    final also = prompt(map['also_day'] as String);
    final optionId = map['shared_option'] as String;
    final choice = agreed.sourceOptions[optionId];
    final day = map['differed_day'] as String?;
    final different = day == null ? null : prompt(day);
    if (!agreed.comparable ||
        !also.comparable ||
        agreed.id == also.id ||
        optionId == 'other' ||
        choice == null ||
        (different != null &&
            (!different.comparable ||
                different.id == agreed.id ||
                different.id == also.id))) {
      throw const FormatException('Invalid discovery evidence');
    }
    return Suggestion(
      memberId: map['member_id'] as String,
      title: agreed.sourceTitle,
      sharedChoice: choice,
      alsoAgreed: also.sourceTitle,
      differed: different?.sourceTitle,
    );
  }

  final String memberId, _title, _sharedChoice, _alsoAgreed;
  final String? _differed;
  String get title => tr(_title);
  String get sharedChoice => tr(_sharedChoice);
  String get alsoAgreed => tr(_alsoAgreed);
  String? get differed => _differed == null ? null : tr(_differed);

  Json toJson() => {
    'member_id': memberId,
    'title': _title,
    'shared_choice': _sharedChoice,
    'also_agreed': _alsoAgreed,
    if (_differed != null) 'differed': _differed,
  };
}

typedef _Decision = ({Scenario scenario, String option});

/// Use local calendar dates, even during daylight saving changes. Today plus
/// the previous 29 calendar dates form the window for daily answers.
Map<String, _Decision> _decisions(
  DiscoveryProfile member,
  DateTime today,
  Scenario Function(String) scenarioAt,
) {
  final decisions = <String, _Decision>{};
  for (final answer in member.answers) {
    if (answer.authorId != member.id || answer.optionId == 'other') continue;
    final date = DateTime.tryParse('${answer.dayId}T00:00:00Z');
    if (date == null || dayIdFor(date) != answer.dayId) continue;
    final age = today.difference(date).inDays;
    if (age < 0 || age >= 30) continue;
    final scenario = scenarioAt(answer.dayId);
    if (!scenario.comparable ||
        !scenario.options.containsKey(answer.optionId)) {
      continue;
    }
    decisions[answer.dayId] = (scenario: scenario, option: answer.optionId);
  }
  return decisions;
}

List<Suggestion> matchProfiles({
  required DateTime now,
  required DiscoveryProfile viewer,
  required Iterable<DiscoveryProfile> candidates,
  Scenario Function(String) scenarioAt = scenarioForDay,
}) {
  if (!viewer.eligible) return const [];
  final today = DateTime.utc(now.year, now.month, now.day);
  final mine = _decisions(viewer, today, scenarioAt);
  if (mine.length < 3) return const [];

  final days = mine.keys.toList()..sort((a, b) => b.compareTo(a));
  final matches = <Suggestion>[];
  for (final other in candidates) {
    if (!other.eligible ||
        other.id == viewer.id ||
        viewer.blocked.contains(other.id) ||
        other.blocked.contains(viewer.id)) {
      continue;
    }
    final theirs = _decisions(other, today, scenarioAt);
    final seen = <String>{};
    final agreements = <_Decision>[];
    String? differed;
    for (final day in days) {
      final ours = mine[day]!;
      final peer = theirs[day];
      // A recurring situation cannot supply all three examples.
      // The latest mutually comparable occurrence is the one that counts.
      if (peer == null || !seen.add(ours.scenario.id)) continue;
      if (peer.option == ours.option) {
        agreements.add(ours);
      } else {
        differed ??= ours.scenario.sourceTitle;
      }
    }
    if (seen.length < 3 || agreements.length < 2) continue;
    final example = agreements.first;
    matches.add(
      Suggestion(
        memberId: other.id,
        title: example.scenario.sourceTitle,
        sharedChoice: example.scenario.sourceOptions[example.option]!,
        alsoAgreed: agreements[1].scenario.sourceTitle,
        differed: differed,
      ),
    );
  }
  if (matches.length < 2) return matches;
  matches.sort((a, b) => a.memberId.compareTo(b.memberId));
  final start = today.difference(DateTime.utc(2000)).inDays % matches.length;
  return [...matches.skip(start), ...matches.take(start)];
}

/// Only generate fictional responses to days the viewer already answered.
/// Nothing from the discussion feed is used as evidence.
List<Suggestion> demoSuggestions({
  required DateTime now,
  required bool discoverable,
  required Iterable<ScenarioAnswer> mine,
  required Set<String> blocked,
  Set<String> suspended = const {},
  Set<String> optedOut = const {'m7', 'm6'},
}) {
  if (!discoverable || suspended.contains('me')) return const [];
  final today = DateTime.utc(now.year, now.month, now.day);
  final viewer = DiscoveryProfile(
    id: 'me',
    answers: mine,
    blocked: blocked,
    discoverable: true,
  );
  final byDay = {for (final answer in mine) answer.dayId: answer};
  Scenario prompt(String day) => scenarioForAnswer(byDay[day]!);
  final answered = _decisions(viewer, today, prompt);
  if (answered.length < 3) return const [];
  final peers = <String, List<ScenarioAnswer>>{};
  for (final day in answered.keys) {
    for (final answer in sampleAnswers(day, prompt: prompt(day))) {
      (peers[answer.authorId] ??= []).add(answer);
    }
  }
  return matchProfiles(
    now: now,
    viewer: viewer,
    scenarioAt: prompt,
    candidates: [
      for (final peer in peers.entries)
        DiscoveryProfile(
          id: peer.key,
          answers: peer.value,
          discoverable: !optedOut.contains(peer.key),
          suspended: suspended.contains(peer.key),
        ),
    ],
  );
}
