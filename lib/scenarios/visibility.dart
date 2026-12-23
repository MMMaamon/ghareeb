import 'catalog.dart';
import 'scenario.dart';

// Separate from the question catalogue so locked days never need answer text
// at the view boundary. Each of the eight participants answers three or four
// different questions, in both reading positions. Keep the original pairings
// for the first four dates so existing local reactions keep their subjects.
const _examples = {
  'outing': [
    (
      'm2',
      'ask',
      'ممكن يكون عايز ييجي بعد الأكل. أسأله الأول عشان ما أقرّرش مكانه.',
    ),
    (
      'm0',
      'change',
      'هقترح نتمشّى ونشرب حاجة على النيل من غير ما أقول مين كلّمني.',
    ),
  ],
  'apology': [
    ('m1', 'call', 'ممكن أكون فهمت سكوته غلط. هسمع منه الأول.'),
    (
      'm2',
      'message',
      'بحب أوضّح إني خدت بالي، وأسيب له مساحة يردّ وقت ما يحب.',
    ),
  ],
  'time': [
    ('m2', 'walk', 'ربع ساعة مشي معاه أحلى عندي من إننا نأجّل أسبوع.'),
    (
      'm3',
      'later',
      'لو فضلت أبصّ في الساعة مش هركّز في كلامه. نحدّد يوم أهدى.',
    ),
  ],
  'credit': [
    ('m4', 'name', 'هقول لهم إن أول رسمة للفكرة كانت على ورقة في دفتره.'),
    ('m2', 'together', 'هو أقدر واحد يشرح إيه اللي خلّاه يفكّر فيها من الأول.'),
  ],
  'privacy': [
    ('m3', 'keep', 'بحب إن فيه ذكريات تفضل بيننا إحنا بس.'),
    (
      'm5',
      'retake',
      'نحتفظ بالأولى لينا ونكون اتفقنا على التانية قبل التصوير.',
    ),
  ],
  'disagreement': [
    ('m0', 'scene', 'ساعات اللي أنا شايفه نهاية حلوة بيكون سبب اعتراضه.'),
    (
      'm6',
      'swap',
      'عملناها قبل كده وضحكنا لما كل واحد فينا لقِي حجّة مقنعة للتاني.',
    ),
  ],
  'weekend': [
    ('m7', 'split', 'أرتاح الصبح وننزل بعد العصر نستكشف مكان جديد.'),
    ('m1', 'home', 'نختار وصفة عمرنا ما جرّبناها ونشغّل حاجة بنحبها.'),
  ],
  'listening': [
    (
      'm5',
      'clarify',
      'ساعات ببقى عايز أفضفض بس. عشان كده بسأل قبل ما أقول رأيي.',
    ),
    ('m4', 'listen', 'آخر مرة حكالي، وصل للحل بنفسه وهو بيرتّب أفكاره.'),
  ],
  'rain': [
    ('m4', 'museum', 'كل مرة نعدّي من قدّامه ونقول مرة تانية. أهي جت لوحدها!'),
    ('m7', 'shelter', 'ريحة المطر مع كباية شاي أحلى عندي من المشوار نفسه.'),
  ],
  'recipe': [
    ('m6', 'portion', 'نجرّب ونشوف. يمكن نكتشف إننا بنحبها بطريقتين.'),
    ('m3', 'taste', 'هنسيب الملح للآخر. أول مرة طبخت نسيت إني حطّيته مرتين.'),
  ],
  'ride': [
    (
      'm1',
      'story',
      'غالبًا كل واحد فينا هيفتكر تفصيلة التاني ماخدش باله منها.',
    ),
    ('m0', 'quiet', 'بحب أشوف نور البيوت من الشباك وأتخيّل حكاية كل بيت.'),
  ],
  'puzzle': [
    ('m7', 'hint', 'وأنا بلعب، أحلى لحظة عندي لما ألقط الفكرة بنفسي.'),
    ('m0', 'demo', 'هو شاطر في التفاصيل وأنا بشوف الصورة كلها. بنكمّل بعض.'),
  ],
  'surprise': [
    (
      'm6',
      'voice',
      'وحشني صوت ضحك صحابي لما سافرت قبل كده. هخليهم يسجّلوا مواقفنا المضحكة.',
    ),
    ('m1', 'album', 'هسيب آخر كام صفحة فاضيين عشان يضيف حكاياته من السفر.'),
  ],
  'garden': [
    (
      'm3',
      'shade',
      'نفسي بعد كام سنة نقعد تحتها ونفتكر اليوم اللي زرعناها فيه.',
    ),
    ('m5', 'herbs', 'تخيّل تنزل تجيب نعناع للشاي وتلاقي جارك جاي لنفس السبب.'),
  ],
};

/// A real member may type the same words as an example. Require the whole
/// fixture, including the fictional author, before translating the note.
bool isSampleNote(
  String? scenario,
  String author,
  String option,
  String note,
) => _examples[scenario]?.contains((author, option, note)) ?? false;

List<ScenarioAnswer> sampleAnswers(String dayId, {Scenario? prompt}) {
  final scenario = prompt ?? scenarioForDay(dayId);
  return [
    for (final (authorId, optionId, note) in _examples[scenario.id]!)
      ScenarioAnswer(
        scenarioId: scenario.id,
        dayId: dayId,
        authorId: authorId,
        optionId: optionId,
        note: note,
      ),
  ];
}

ScenarioDay visibleScenario(
  String dayId,
  ScenarioAnswer? mine,
  Set<String> blocked,
) {
  final scenario = mine?.dayId == dayId && mine?.authorId == 'me'
      ? scenarioForAnswer(mine!)
      : scenarioForDay(dayId);
  final unlocked =
      mine != null &&
      mine.authorId == 'me' &&
      mine.dayId == dayId &&
      scenario.options.containsKey(mine.optionId);
  return ScenarioDay(
    dayId: dayId,
    scenario: scenario,
    mine: unlocked ? mine : null,
    others: unlocked
        ? sampleAnswers(
            dayId,
            prompt: scenario,
          ).where((a) => !blocked.contains(a.authorId)).toList()
        : const [],
  );
}
