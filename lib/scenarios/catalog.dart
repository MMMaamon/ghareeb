import '../data/repository.dart';
import 'scenario.dart';

// These IDs remain stable across editions. A repeat of the question gets its
// own daily key, even when local clocks move forward or back by an hour.
const scenarios = [
  Scenario(
    id: 'outing',
    title: 'الخروجة',
    question:
        'صاحبك قالك على انفراد إن الخروجة غالية عليه، وباقي الشلّة متحمّسين للمكان. هتعمل إيه؟',
    comparable: true,
    options: {
      'change': 'أقترح مكان تاني',
      'ask': 'أسأله إيه يناسبه',
      'pair': 'أرتّب معاه خروجة لوحدنا',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'apology',
    title: 'الاعتذار',
    question:
        'بعد ما رجعت البيت، افتكرت إفيه قلته قدّام صحابك ولاحظت إن واحد منهم سكت بعدها. هتعمل إيه؟',
    comparable: true,
    options: {
      'message': 'أبعتله اعتذار دلوقتي',
      'call': 'أكلّمه وأسأله حسّ بإيه',
      'meet': 'أقابله وأعتذر له وشّ لوشّ',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'time',
    title: 'وقت الصحاب',
    question:
        'صاحبك اتأخر نص ساعة على ميعادكم، واتصل قالك لسه محتاج وقت. وإنت عندك مشوار بعده. هتعمل إيه؟',
    comparable: true,
    options: {
      'shorten': 'أستناه ونقصّر القعدة',
      'later': 'نتفق على يوم تاني',
      'walk': 'أقابله في طريقي للمشوار',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'credit',
    title: 'نسب الفضل',
    question:
        'الفريق شَكَرَك على فكرة بدأت من زميل مش حاضر وإنت طوّرتها. إزاي تحب تبيّن دوره؟',
    comparable: true,
    options: {
      'name': 'أذكر اسمه في نفس اللحظة',
      'together': 'نحكي سوا إزاي طوّرناها',
      'write': 'أكتب عن دوره في ملخّص الفريق',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'privacy',
    title: 'الخصوصية',
    question:
        'طلعتوا بصورة حلوة، وواحد من الشلّة بيحب يحتفظ بصوره لنفسه. إيه اقتراحك للصورة دي؟',
    comparable: true,
    options: {
      'keep': 'نحتفظ بيها من غير نشر',
      'ask': 'نسأل كل واحد يفضّل إيه',
      'retake': 'ناخد صورة تانية للي حابب ينشر',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'disagreement',
    title: 'الاختلاف',
    question:
        'اتفرّجتوا على فيلم إنت حبّيته وصاحبك ماحبّوش. النقاش بدأ يسخن. هتعمل إيه؟',
    comparable: true,
    options: {
      'scene': 'أسأله عن أكتر مشهد ضايقه',
      'swap': 'كل واحد يجرّب يدافع عن رأي التاني',
      'change': 'نغيّر الموضوع ونستمتع بالقعدة',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'weekend',
    title: 'آخر الأسبوع',
    question:
        'إنت وصاحبك فاضيين يوم واحد. إنت محتاج هدوء وهو نفسه يجرّب حاجة جديدة. تقترح تقضّوه إزاي؟',
    comparable: true,
    options: {
      'cafe': 'نجرّب قهوة جديدة في مكان هادي',
      'split': 'نقسّم اليوم بين الراحة والخروج',
      'home': 'نطبخ أكلة جديدة في البيت',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'listening',
    title: 'بعد يوم طويل',
    question: 'صاحبك بيحكيلك عن يوم متعب، وإنت حاسس إن عندك حل. هتبدأ بإيه؟',
    comparable: true,
    options: {
      'listen': 'أسمعه للآخر من غير ما أقاطعه',
      'clarify': 'أسأله لو حابب يسمع اقتراح',
      'return': 'أرجع معاه لأكتر حاجة ضايقته',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'rain',
    title: 'يوم المطرة',
    question:
        'خرجتوا تتمشّوا بعد أسبوع تخطيط، والمطر بدأ أول ما وصلتوا. تقترح إيه؟',
    comparable: true,
    options: {
      'shelter': 'نستنى المطرة تهدى في قهوة قريبة',
      'museum': 'نجرّب نزور المتحف اللي جنبنا',
      'postpone': 'نختار يوم تاني للمشوار',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'recipe',
    title: 'أول طبخة',
    question:
        'إنت وصاحبك بتحضّروا العشا لأول مرة، وكل واحد فاكر الوصفة بطريقة. هتحسموها إزاي؟',
    comparable: true,
    options: {
      'taste': 'ندوق سوا ونظبط الطعم واحدة واحدة',
      'portion': 'نقسّم الكمية ونجرب الطريقتين',
      'remake': 'نختار طريقة، والمرة الجاية نبدّل',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'ride',
    title: 'سكة الرجوع',
    question:
        'راجعين من رحلة حلوة، والكلام خلص ولسه الطريق طويل. تحبوا تكملوا إزاي؟',
    comparable: true,
    options: {
      'quiet': 'نستمتع بالهدوء والمنظر',
      'playlist': 'كل واحد يختار حاجة نسمعها',
      'story': 'نفتكر أحلى لقطة من الرحلة',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'puzzle',
    title: 'آخر لغز',
    question:
        'بتلعبوا لعبة ألغاز، وإنت عرفت الحل وصاحبك لسه بيحاول وطلب مساعدتك. هتعمل إيه؟',
    comparable: true,
    options: {
      'hint': 'أدّيله تلميح صغير',
      'demo': 'أوريه أول خطوة ونكمّل سوا',
      'wait': 'أسأله جرّب إيه وأسيبه يفكّر بصوت عالي',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'surprise',
    title: 'صاحب مسافر',
    question:
        'فاضل يومين وصاحبكم هيسافر سنة. عايزين تودّعوه بحاجة يفتكركم بيها. تقترح إيه؟',
    comparable: true,
    options: {
      'visit': 'نقضي معاه يوم في مكاننا المفضّل',
      'voice': 'كل واحد يسجّل له رسالة يسمعها في الطريق',
      'album': 'نجمع حكاياتنا في كشكول ياخده معاه',
      'other': 'تصرّف تاني',
    },
  ),
  Scenario(
    id: 'garden',
    title: 'الركن الفاضي',
    question:
        'فيه ركن فاضي في جنينة العمارة والجيران اتفقوا يزرعوه سوا. تحب تبدأ بإيه؟',
    comparable: true,
    options: {
      'flowers': 'ورد بألوان يختارها كل بيت',
      'herbs': 'نعناع وريحان للكل',
      'shade': 'شجرة تظلّل القعدة مع الوقت',
      'other': 'تصرّف تاني',
    },
  ),
];

String dayIdFor(DateTime local) => local.toIso8601String().substring(0, 10);

const fortnightStart = '2026-12-24';

int _offset(String dayId) {
  // Use calendar dates, not local durations across daylight saving changes.
  final date = DateTime.parse('${dayId}T00:00:00Z');
  if (dayIdFor(date) != dayId) throw FormatException('Invalid day', dayId);
  return date.difference(DateTime.utc(2026, 12, 17)).inDays;
}

Scenario scenarioForDay(
  String dayId, {
  String fortnightSince = fortnightStart,
}) {
  final days = dayId.compareTo(fortnightSince) < 0 ? 7 : scenarios.length;
  return scenarios[_offset(dayId) % days];
}

Scenario _weekly(String dayId) => scenarios[_offset(dayId) % 7];

/// Only rows written by the original weekly demo lack a prompt ID. Retain
/// their meaning even for 'other', which occurs in every question.
ScenarioAnswer storedScenarioAnswer(Json row) => ScenarioAnswer.fromJson({
  if (!row.containsKey('scenario_id'))
    'scenario_id': _weekly(row['day_id'] as String).id,
  ...row,
});

/// A saved answer may belong to the weekly calendar or today's rotation.
/// Reject an unrelated prompt even when its choice ID happens to match.
Scenario scenarioForAnswer(ScenarioAnswer answer) {
  final scheduled = scenarioForDay(answer.dayId);
  if (answer.scenarioId == null || answer.scenarioId == scheduled.id) {
    return scheduled;
  }
  final original = _weekly(answer.dayId);
  if (answer.scenarioId == original.id) return original;
  throw const FormatException('Unrelated scenario');
}
