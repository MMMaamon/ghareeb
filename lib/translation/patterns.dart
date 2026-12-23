import '../l10n/language.dart';

/// Closed vocabulary only. A slot is a complete, reviewed word form, never
/// a fragment copied from the input. Matching is exact after normalization.
({AppLanguage source, String text})? matchPattern(
  String text,
  AppLanguage? source,
  AppLanguage target,
) {
  if (text.length > 160) return null;
  final hit = _index[_key(text)];
  if (hit == null || (source != null && source != hit.source)) return null;
  return (source: hit.source, text: hit.rendered[target]!);
}

final _arabicMarks = RegExp(r'[\u0640\u064b-\u065f\u0670]');
final _leading = RegExp('^[¿¡]');
final _digits = RegExp('[٠-٩]');
final _alef = RegExp('[أإآٱ]');
final _punctuation = RegExp(r'[.!?؟。！？…]+$');
final _spaces = RegExp(r'\s+');
String _key(String text) => text
    .trim()
    .replaceFirst(_leading, '')
    .replaceAllMapped(_digits, (m) => (m[0]!.codeUnitAt(0) - 0x660).toString())
    .replaceAll(_punctuation, '')
    .replaceAll(_arabicMarks, '')
    .replaceAll(_alef, 'ا')
    .replaceAll('’', "'")
    .replaceAll('İ', 'i')
    .replaceAll(_spaces, ' ')
    .toLowerCase()
    .trim();

typedef _Hit = ({AppLanguage source, Map<AppLanguage, String> rendered});

// The optional forms after ~ are input aliases. Each column includes the
// preposition, case ending or particle required by its own language.
const _columns = [
  AppLanguage.arabic,
  AppLanguage.english,
  AppLanguage.french,
  AppLanguage.turkish,
  AppLanguage.spanish,
  AppLanguage.german,
  AppLanguage.russian,
  AppLanguage.chinese,
  AppLanguage.korean,
];

List<List<String>> _parse(String row) {
  final cells = row.split('|');
  if (cells.length != _columns.length) {
    throw const FormatException('Incomplete translation pattern');
  }
  return [for (final cell in cells) cell.split('~')];
}

final _index = _buildIndex();
Map<String, _Hit?> _buildIndex() {
  final index = <String, _Hit?>{};
  void add(List<String> templates, List<String> vocabulary) {
    for (final template in templates.map(_parse)) {
      for (final words in vocabulary.map(_parse)) {
        final rendered = <AppLanguage, String>{};
        for (final (i, language) in _columns.indexed) {
          final hit = (source: language, rendered: rendered);
          for (final frame in template[i]) {
            for (final word in words[i]) {
              final text = frame.replaceAll('#', word);
              rendered.putIfAbsent(language, () => text);
              // Ambiguous aliases must never choose an arbitrary meaning.
              final key = _key(text);
              if (index.containsKey(key) && index[key] != hit) {
                index[key] = null;
              } else {
                index[key] = hit;
              }
            }
          }
        }
      }
    }
  }

  add(_speakingFrames, _languages);
  add(_learningFrames, _learningForms);
  add(_originFrames, _countries);
  add(_interestFrames, _activities);
  add(_planFrames, _times);
  add(_minuteFrames, _minutes);
  return index;
}

// ar | en | fr | tr | es | de | ru | zh | ko
const _speakingFrames = [
  'أنا بتكلم #.~أنا أتكلم #~أتكلم #~بتكلم #~أتحدث #~أنا أتحدث #|I speak #.|Je parle #.|# konuşuyorum.|Hablo #.|Ich spreche #.|Я говорю на # языке.|我会说#。~我说#|저는 #를 해요.~#를 해요',
  'بتتكلم #؟~هل تتكلم #؟~هل تتحدث #؟|Do you speak #?|Tu parles # ?|# konuşuyor musun?|¿Hablas #?|Sprichst du #?|Ты говоришь на # языке?|你会说#吗？|# 하세요?',
];

const _learningFrames = [
  "أنا بتعلم #.~بتعلم #~أتعلم #~أنا أتعلم #|I'm learning #.~I am learning #|J'apprends #.|# öğreniyorum.|Estoy aprendiendo #.|Ich lerne #.|Я учу #.|我在学#。~我在学习#|#를 배우고 있어요.~저는 #를 배우고 있어요",
  'نفسي أتعلم #.~عايز أتعلم #~عايزة أتعلم #~أريد أن أتعلم #~أنا عايز أتعلم #~أنا عايزة أتعلم #|I want to learn #.|Je veux apprendre #.|# öğrenmek istiyorum.|Quiero aprender #.|Ich möchte # lernen.|Я хочу выучить #.|我想学#。|#를 배우고 싶어요.',
];

// Speaking and learning require different articles and grammatical cases.
// Build the two forms separately to keep only valid combinations.
const _languages = [
  'عربي~العربية~اللغة العربية|Arabic|arabe|Arapça|árabe|Arabisch|арабском|阿拉伯语|아랍어',
  'إنجليزي~الإنجليزية~انجليزى~اللغة الإنجليزية|English|anglais|İngilizce|inglés|Englisch|английском|英语~英文|영어',
  'فرنسي~الفرنسية~اللغة الفرنسية|French|français|Fransızca|francés|Französisch|французском|法语|프랑스어',
  'تركي~التركية~اللغة التركية|Turkish|turc|Türkçe|turco|Türkisch|турецком|土耳其语|튀르키예어~터키어',
  'إسباني~الإسبانية~اللغة الإسبانية|Spanish|espagnol|İspanyolca|español|Spanisch|испанском|西班牙语|스페인어',
  'ألماني~الألمانية~اللغة الألمانية|German|allemand|Almanca|alemán|Deutsch|немецком|德语|독일어',
  'روسي~الروسية~اللغة الروسية|Russian|russe|Rusça|ruso|Russisch|русском|俄语|러시아어',
  'صيني~الصينية~اللغة الصينية|Chinese|chinois|Çince|chino|Chinesisch|китайском|中文~汉语|중국어',
  'كوري~الكورية~اللغة الكورية|Korean|coréen|Korece|coreano|Koreanisch|корейском|韩语|한국어',
];

final _learningForms = [for (final row in _languages) _learningForm(row)];

String _learningForm(String row) {
  final words = row.split('|');
  final french = words[2];
  final article = 'aeiou'.contains(french[0]) ? "l'" : 'le ';
  words[2] = '$article$french';
  words[6] = words[6].replaceFirst(RegExp(r'ом$'), 'ий');
  return words.join('|');
}

const _originFrames = [
  "أنا من #.|I'm from #.~I am from #|Je viens #.|#.~Ben #.|Soy de #.|Ich komme aus #.|Я из #.|我来自#。|저는 #에서 왔어요.~#에서 왔어요",
];

const _countries = [
  "مصر|Egypt|d'Égypte|Mısır'danım|Egipto|Ägypten|Египта|埃及|이집트",
  "الأردن|Jordan|de Jordanie|Ürdün'denim|Jordania|Jordanien|Иордании|约旦|요르단",
  "السعودية~المملكة العربية السعودية|Saudi Arabia|d'Arabie saoudite|Suudi Arabistan'danım|Arabia Saudita|Saudi-Arabien|Саудовской Аравии|沙特阿拉伯|사우디아라비아",
  "الإمارات~الإمارات العربية المتحدة|the UAE~the United Arab Emirates|des Émirats arabes unis|Birleşik Arap Emirlikleri'ndenim|Emiratos Árabes Unidos|den Vereinigten Arabischen Emiraten|ОАЭ|阿联酋|아랍에미리트",
  "العراق|Iraq|d'Irak|Irak'tanım|Irak|dem Irak|Ирака|伊拉克|이라크",
  "المغرب|Morocco|du Maroc|Fas'tanım|Marruecos|Marokko|Марокко|摩洛哥|모로코",
  "لبنان|Lebanon|du Liban|Lübnan'danım|Líbano|dem Libanon|Ливана|黎巴嫩|레바논",
  "فلسطين|Palestine|de Palestine|Filistin'denim|Palestina|Palästina|Палестины|巴勒斯坦|팔레스타인",
  "الجزائر|Algeria|d'Algérie|Cezayir'denim|Argelia|Algerien|Алжира|阿尔及利亚|알제리",
  "تونس|Tunisia|de Tunisie|Tunus'tanım|Túnez|Tunesien|Туниса|突尼斯|튀니지",
  "سوريا~سورية|Syria|de Syrie|Suriye'denim|Siria|Syrien|Сирии|叙利亚|시리아",
  "السودان|Sudan|du Soudan|Sudan'danım|Sudán|dem Sudan|Судана|苏丹|수단",
  "تركيا|Turkey~Türkiye|de Turquie|Türkiye'denim|Turquía|der Türkei|Турции|土耳其|튀르키예~터키",
  "فرنسا|France|de France|Fransa'danım|Francia|Frankreich|Франции|法国|프랑스",
  "إسبانيا|Spain|d'Espagne|İspanya'danım|España|Spanien|Испании|西班牙|스페인",
  "ألمانيا|Germany|d'Allemagne|Almanya'danım|Alemania|Deutschland|Германии|德国|독일",
  "روسيا|Russia|de Russie|Rusya'danım|Rusia|Russland|России|俄罗斯|러시아",
  "الصين|China|de Chine|Çin'denim|China|China|Китая|中国|중국",
  "كوريا الجنوبية|South Korea|de Corée du Sud|Güney Kore'denim|Corea del Sur|Südkorea|Южной Кореи|韩国|한국",
  "الولايات المتحدة~أمريكا|the United States~the USA~the US|des États-Unis|ABD'denim|Estados Unidos|den USA|США|美国|미국",
  "بريطانيا|Britain~Great Britain|de Grande-Bretagne|Britanya'danım|Gran Bretaña|Großbritannien|Великобритании|英国|영국",
  "كندا|Canada|du Canada|Kanada'danım|Canadá|Kanada|Канады|加拿大|캐나다",
];

const _interestFrames = [
  "بحب #.~أنا بحب #~أحب #~أنا أحب #|I love #.|J'adore #.|# çok seviyorum.|Me encanta #.|Ich liebe es, #.|Я очень люблю #.|我很喜欢#。|# 정말 좋아해요.",
  "بيعجبني #.~يعجبني #|I like #.|J'aime #.|# seviyorum.|Me gusta #.|Ich mag es, #.|Я люблю #.|我喜欢#。|# 좋아해요.",
];

const _activities = [
  'القراءة~القراية|reading|lire|Okumayı|leer|zu lesen|читать|看书|책 읽는 걸',
  'السفر|traveling~travelling|voyager|Seyahat etmeyi|viajar|zu reisen|путешествовать|旅行|여행하는 걸',
  'الطبخ|cooking|cuisiner|Yemek yapmayı|cocinar|zu kochen|готовить|做饭|요리하는 걸',
  'الرسم|drawing|dessiner|Çizim yapmayı|dibujar|zu zeichnen|рисовать|画画|그림 그리는 걸',
  'السباحة|swimming|nager|Yüzmeyi|nadar|zu schwimmen|плавать|游泳|수영하는 걸',
  'الكتابة|writing|écrire|Yazmayı|escribir|zu schreiben|писать|写作|글 쓰는 걸',
  'الجري|running|courir|Koşmayı|correr|zu laufen|бегать|跑步|달리는 걸',
  'التصوير|taking photos|prendre des photos|Fotoğraf çekmeyi|hacer fotos|zu fotografieren|фотографировать|拍照|사진 찍는 걸',
  'لعب كرة القدم~لعب الكورة|playing football|jouer au foot|Futbol oynamayı|jugar al fútbol|Fußball zu spielen|играть в футбол|踢足球|축구하는 걸',
  'تعلّم اللغات|learning languages|apprendre des langues|Dil öğrenmeyi|aprender idiomas|Sprachen zu lernen|учить языки|学语言|외국어 배우는 걸',
];

const _planFrames = [
  'ممكن نتكلم #؟~هل يمكننا التحدث #؟~نتكلم #؟|Can we talk #?|On peut se parler # ?|# konuşabilir miyiz?|¿Podemos hablar #?|Können wir # reden?|Можем поговорить #?|我们#可以聊聊吗？|# 이야기할 수 있을까요?',
  'ممكن نتقابل #؟~هل يمكننا اللقاء #؟~نتقابل #؟|Can we meet #?|On peut se voir # ?|# buluşabilir miyiz?|¿Podemos vernos #?|Können wir uns # treffen?|Можем встретиться #?|我们#可以见面吗？|# 만날 수 있을까요?',
  'عندك وقت #؟~إنت فاضي #؟~إنت فاضية #؟~فاضي #؟~فاضية #؟~هل أنت متفرغ #؟|Are you free #?|Tu es libre # ?|# müsait misin?|¿Estás libre #?|Hast du # Zeit?|У тебя есть время #?|你#有空吗？|# 시간 있으세요?',
];

const _times = [
  "النهارده~النهاردة~اليوم|today|aujourd'hui|Bugün|hoy|heute|сегодня|今天|오늘",
  'بكرة~بكرا~غدا|tomorrow|demain|Yarın|mañana|morgen|завтра|明天|내일',
  'بعد بكرة~بعد غد|the day after tomorrow|après-demain|Öbür gün|pasado mañana|übermorgen|послезавтра|后天|모레',
  'الليلة~النهارده بالليل|tonight|ce soir|Bu akşam|esta noche|heute Abend|сегодня вечером|今晚|오늘 저녁에',
  'بكرة الصبح~غدا صباحا|tomorrow morning|demain matin|Yarın sabah|mañana por la mañana|morgen früh|завтра утром|明天早上|내일 아침에',
  'بكرة بالليل~غدا مساء|tomorrow evening|demain soir|Yarın akşam|mañana por la noche|morgen Abend|завтра вечером|明天晚上|내일 저녁에',
  'الأسبوع الجاي~الأسبوع القادم|next week|la semaine prochaine|Gelecek hafta|la semana que viene|nächste Woche|на следующей неделе|下周|다음 주에',
];

const _minuteFrames = [
  "هرد بعد #.~سأرد بعد #|I'll reply in #.~I will reply in #|Je répondrai dans #.|# sonra cevap vereceğim.|Responderé en #.|Ich antworte in #.|Я отвечу через #.|我#后回复。|# 후에 답장할게요.",
  'ممكن نتكلم بعد #؟~نتكلم بعد #؟|Can we talk in #?|On peut se parler dans # ?|# sonra konuşabilir miyiz?|¿Podemos hablar en #?|Können wir in # reden?|Можем поговорить через #?|我们#后可以聊聊吗？|# 후에 이야기할 수 있을까요?',
];

final _minutes = [
  for (final n in [5, 10, 15, 20, 30, 45])
    '${n <= 10 ? "$n دقايق~$n دقائق" : "$n دقيقة"}|$n minutes|$n minutes|$n dakika|$n minutos|$n Minuten|$n минут|$n分钟|$n분',
];
