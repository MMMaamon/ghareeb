import '../data/repository.dart';
import '../l10n/catalog.dart';
import 'visibility.dart' show isSampleNote;

/// Stable IDs are used for comparison. Labels, notes and example replies never
/// identify a choice. New prompts must explicitly opt in to discovery.
final class Scenario {
  const Scenario({
    required this.id,
    required String title,
    required String question,
    required Map<String, String> options,
    this.comparable = false,
  }) : _title = title,
       _question = question,
       _options = options;

  factory Scenario.fromJson(Json json) => Scenario(
    id: json['id'] as String,
    title: json['title'] as String,
    question: json['question'] as String,
    options: Map.unmodifiable((json['options'] as Json).cast<String, String>()),
    comparable: json['comparable'] == true,
  );

  final String id, _title, _question;
  final Map<String, String> _options;
  final bool comparable;

  // Keep const prompts usable across language changes. Only the displayed
  // labels vary, never the IDs, option order or serialized payload.
  String get sourceTitle => _title;
  Map<String, String> get sourceOptions => _options;
  String get title => tr(_title);
  String get question => tr(_question);
  Map<String, String> get options => identical(displayMessages, Messages.arabic)
      ? _options
      : Map.unmodifiable(_options.map((id, label) => MapEntry(id, tr(label))));

  Json toJson() => {
    'id': id,
    'title': _title,
    'question': _question,
    'options': _options,
    'comparable': comparable,
  };
}

final class ScenarioAnswer {
  const ScenarioAnswer({
    required this.dayId,
    required this.authorId,
    required this.optionId,
    String note = '',
    this.scenarioId,
  }) : _note = note;

  factory ScenarioAnswer.fromJson(Json json) => ScenarioAnswer(
    dayId: json['day_id'] as String,
    authorId: json['author_id'] as String,
    scenarioId: json['scenario_id'] as String?,
    optionId: json['option_id'] as String,
    note: json['note'] as String? ?? '',
  );

  final String dayId, authorId, optionId, _note;
  final String? scenarioId;
  String get id => '$dayId:$authorId';
  String? get translationSource =>
      isSampleNote(scenarioId, authorId, optionId, _note) ? _note : null;
  String get note => translationSource == null ? _note : tr(_note);

  Json toJson() => {
    'day_id': dayId,
    'author_id': authorId,
    if (scenarioId != null) 'scenario_id': scenarioId,
    'option_id': optionId,
    'note': _note,
  };
}

/// The only view of a day sent to the app. Never decode others for a locked
/// day, even if a malformed response were to include them.
final class ScenarioDay {
  ScenarioDay({
    required this.dayId,
    required this.scenario,
    required this.mine,
    List<ScenarioAnswer> others = const [],
  }) : others = mine == null
           ? const []
           : List.unmodifiable(
               others.where(
                 (a) =>
                     a.dayId == dayId &&
                     a.authorId != mine.authorId &&
                     scenario.options.containsKey(a.optionId),
               ),
             );

  factory ScenarioDay.fromJson(Json json) {
    final dayId = json['day_id'] as String;
    final scenario = Scenario.fromJson(json['scenario'] as Json);
    final mine = json['mine'] == null
        ? null
        : ScenarioAnswer.fromJson(json['mine'] as Json);
    if (mine != null &&
        (mine.dayId != dayId || !scenario.options.containsKey(mine.optionId))) {
      throw const FormatException('Invalid scenario answer');
    }
    return ScenarioDay(
      dayId: dayId,
      scenario: scenario,
      mine: mine,
      others: mine == null
          ? const []
          : (json['others'] as List<dynamic>)
                .cast<Json>()
                .map(ScenarioAnswer.fromJson)
                .toList(),
    );
  }

  final String dayId;
  final Scenario scenario;
  final ScenarioAnswer? mine;
  final List<ScenarioAnswer> others;

  Json toJson() => {
    'day_id': dayId,
    'scenario': scenario.toJson(),
    if (mine != null) ...{
      'mine': mine!.toJson(),
      'others': others.map((a) => a.toJson()).toList(),
    },
  };
}
