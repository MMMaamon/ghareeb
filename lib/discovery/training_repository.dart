import '../identity/display_alias.dart';
import '../l10n/catalog.dart';
import '../scenarios/scenario.dart';
import 'matcher.dart';

// These examples stay outside the daily catalogue. Finishing the walkthrough
// must not reveal anybody's response to an unanswered daily question.
const trainingScenarios = [
  Scenario(
    id: 'practice-book',
    title: 'الكتاب',
    question: 'صاحبك خلّص كتاب شدّه جدًا، وإنت ما قرأتوش. هتسأله عن إيه؟',
    comparable: true,
    options: {
      'a': 'إيه أكتر جملة فضلت في بالك؟',
      'b': 'مين في القصة حسّيته شبهك؟',
      'c': 'لو هتغيّر النهاية، هتكتب إيه؟',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'practice-arrival',
    title: 'أول يوم',
    question: 'زميل جديد دخل وقت الاستراحة ومش عارف حد. هتبدأ معاه إزاي؟',
    comparable: true,
    options: {
      'a': 'أعزمه يشرب معايا شاي',
      'b': 'أعرّفه على باقي الشلّة',
      'c': 'أعرض عليه نلفّ سوا في المكان',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'practice-gift',
    title: 'الهدية',
    question: 'صاحبك نجح بعد شهور من التعب. إزاي تفرّحه؟',
    comparable: true,
    options: {
      'a': 'أكتب له جواب بخط إيدي',
      'b': 'أحضّر له أكلته المفضّلة',
      'c': 'ألمّ صحابنا ونحتفل سوا',
      'other': 'تصرّف تاني',
    },
  ),
];

typedef TrainingPerson = ({String name, int avatar, String choices});

// All options are fixed before the first tap. The five eligible profiles cover
// every combination of three comparable choices without mirroring the viewer.
// Three-digit suffixes keep the walkthrough characters distinct from both
// the viewer and public sample members, whose suffixes have four digits.
String _trainingName(int avatar, int tag) => '${displayAlias(avatar)} $tag';

final _trainingPeopleLookup = LocalizedMenu<Map<String, TrainingPerson>>(
  () => <String, TrainingPerson>{
    'owl': (name: _trainingName(0, 214), avatar: 0, choices: 'aaa'),
    'fox': (name: _trainingName(1, 381), avatar: 1, choices: 'abc'),
    'cat': (name: _trainingName(2, 516), avatar: 2, choices: 'bac'),
    'bear': (name: _trainingName(3, 438), avatar: 3, choices: 'bba'),
    'penguin': (name: _trainingName(4, 692), avatar: 4, choices: 'ccb'),
    'blocked': (name: _trainingName(5, 863), avatar: 5, choices: 'aaa'),
    'private': (name: _trainingName(7, 147), avatar: 7, choices: 'aaa'),
  },
);
Map<String, TrainingPerson> get trainingPeople => _trainingPeopleLookup.value;

/// One fresh instance per dialog. No SharedPreferences, network repository
/// or ordinary community controller is available to the walkthrough.
class TrainingRepository {
  static const _days = ['2026-01-01', '2026-01-02', '2026-01-03'];
  final _choices = <String>[];

  int get step => _choices.length;

  void choose(int expectedStep, String id) {
    if (expectedStep != step ||
        step >= trainingScenarios.length ||
        !trainingScenarios[step].options.containsKey(id)) {
      return;
    }
    _choices.add(id);
  }

  void restart() => _choices.clear();

  List<ScenarioAnswer> _answers(String member, List<String> choices) => [
    for (final (i, option) in choices.indexed)
      ScenarioAnswer(dayId: _days[i], authorId: member, optionId: option),
  ];

  List<Suggestion> get suggestions => matchProfiles(
    now: DateTime.utc(2026, 1, 3),
    scenarioAt: (day) => trainingScenarios[_days.indexOf(day)],
    viewer: DiscoveryProfile(
      id: 'guest',
      answers: _answers('guest', _choices),
      discoverable: true,
      blocked: const {'blocked'},
    ),
    candidates: [
      for (final person in trainingPeople.entries)
        DiscoveryProfile(
          id: person.key,
          discoverable: person.key != 'private',
          answers: _answers(person.key, person.value.choices.split('')),
        ),
    ],
  );
}
