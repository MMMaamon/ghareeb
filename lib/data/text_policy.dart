import 'repository.dart';

String demoBody(Object? raw, int maximum) {
  if (raw is! String ||
      raw.trim().isEmpty ||
      raw.trim().runes.length > maximum) {
    throw const CommunityError('gh_invalid');
  }
  return raw.trim();
}

// Keep these patterns identical to edge/social.js, which stays authoritative
// for real members. tool/policy_test.cjs compares the two copies. The
// separate Supabase environment still has its earlier list.
final _invisible = RegExp(r'[\u200b-\u200f\u202a-\u202e\u2060-\u206f\ufeff]');
final _letterOrDigit = RegExp(r'[\p{L}\p{Nd}]', unicode: true);
final _fullWidth = RegExp(r'[\uff01-\uff5e]');
final _contact = RegExp(
  r'@|(?:https?|ftp)\s*:|www\.|\.(com|net|org|io|me|ly|co|eg|app|dev|info|link|xyz)([^a-z]|$)|(?:\p{Nd}[\s()_.+/-]*){7}',
  unicode: true,
);

// Remove complete dates, year ranges and grouped amounts before looking for
// a phone number. Digits next to any other digits always stay in place.
final _numeric = RegExp(
  r'(?<!\d[\s()_.+/-]*)(?:'
  r'(?:0?[1-9]|[12]\d|3[01])([./-])(?:0?[1-9]|1[0-2])\1(?:19|20)\d\d'
  r'|(?:19|20)\d\d([./-])(?:0?[1-9]|1[0-2])\2(?:0?[1-9]|[12]\d|3[01])'
  r'|(?:19|20)\d\d\s*[-/]\s*(?:19|20)\d\d'
  r'|[1-9]\d{0,2}([.,])\d{3}(?:\3\d{3})?'
  r')(?![\s()_.+/-]*\d)',
);

// Slurs are refused in any position.
final _slur = RegExp(
  r'(?<= )[وف]?(?:يا ?)?(?:ابن ?)?(?:ال)?(?:'
  r'كس ?(?:ا?م|مام|اخت)(?:ك|كم|ه|ها|هم|ي)|متناك(?:ه|ين)?|شرموط[ء-ي]*|شراميط|قحب(?:ه|ات)'
  r'|م?عرص(?:ين)?|خول(?:ات)?|بضان|احا|يلعن ?(?:دين ?)?(?:ابو|ام)(?:ك|كم)'
  r'|fuck ?(?:yo)?u|bitch(?:es)?)(?= )|(?<= )[وف]?(?:يا ?)?[او]لاد? ?(?:ال)?(?:وسخه?|كلب)(?= )'
  r'|(?<= )[وف]?(?:يا ?)?ابن ?(?:ال)?(?:وسخه?|كلب)(?= )',
);

// These words describe things, feelings and other people too. They are only
// refused when they address the reader, along with first-person threats.
final _addressed = RegExp(
  r'(?<= )(?:[وف]?(?:يا ?|انت[يه]? ?(?:واحده? |مجرد |اصلا |فعلا |بجد )?)'
  r'(?:غبي|حمار|كلب|حيوان|حقير|وسخ|زباله|بهيم|مغفل|عبيط|متخلف|معفن)(?:ه|ين)?'
  r'|[وف]?يا ?(?:عاهره|لبوه|شاذ|فاشل|تافه|حشره)'
  r'|[وف]?(?:[هح]ا?|راح ا)(?:قتل|موت|دبح|فضح|كسر)(?:ك|كي|كم|كو)(?! من (?:ال)?(?:ضحك|هزار|فرحه))'
  r'|[هح]ولع فيك(?:ي|م)?'
  r'|(?:اقتل|موت) نفسك|انتحر ?يا|روح موت|(?:تستاهل|اتمني) ?تموت'
  r'|i ?(?:l|wil|am going to|gona) kil you|kil ?yourself|go die)(?= )',
);

// Someone may need to repeat what was said to them. "I am telling you" is
// not a report, so forms that end by addressing the reader do not count.
final _reported = RegExp(
  r'^(?!.*(?:لك|لكم|لكو)$)(?:.*(?:قال|قول|قلت|قلي|نده|شتم'
  r'|زعق|هدد|وصف|اتهم|بعتل|كتبل|سمعت|كلمه|جمله).*|لو|كاني|كانك|said|says|told|caled|threat.*)$',
);
// Someone giving their own present age as under eighteen. Remembering an
// earlier age, a child's age or years of experience is not a match.
final _underage = RegExp(
  r'(?<![ء-ي])(?<!(?:وانا|لما|كان|كنت|كانت|ايام|زمان|كاني|لو|قال|قالت|بيقول|بتقول) )(?:انا )?'
  r'(?:(?:عندي|عمري|سني|انا) (?:لسه |دلوقتي )?(?:1[0-7]|[6-9]|حداشر|اتناشر|تلا?تاشر|اربعتاشر|خمستاشر|ستاشر|سبعتاشر) (?:سنه|سنين|عام)'
  r'(?! (?:خبره|شغل|جواز|زواج|متجوز|بشتغل|عشره|صداقه|غربه|في|من|وانا|مع|علي)(?![ء-ي]))'
  r'|(?:عمري|سني) (?:لسه |دلوقتي )?(?:1[0-7]|[6-9])(?! ?\d| (?:شهر|شهور|يوم|سنه|سنين|عام)))(?![ء-ي])'
  r'|(?<![a-z])(?<!when )(?:i ?m|i am) (?:only |just |still )?(?:1[0-7]|[6-9]) ?(?:years? old|yrs? old|yo|y o)(?![a-z])',
);

final _notAge = RegExp(r'[^\p{L}\p{Nd}]+', unicode: true);

// Contact details spelled out as words, a spaced web address, or an account
// name on another app.
final _spelledOut = RegExp(
  r'(?:(?<![ء-ي])(?:صفر|واحد|اتنين|تلاته|اربعه|خمسه|سته|سبعه|تمانيه|تمنيه|تسعه)(?![ء-ي])[\s،,./_-]*){7}'
  r'|[a-z\d]\s*\.\s*(?:com|net|org)(?![a-z])'
  r'|(?:تي?لي?جرام|انستا(?:جرام)?|سناب(?:شات)?|ديسكورد|telegram|insta(?:gram)?|snap(?:chat)?|discord)(?![a-z])[^a-zء-ي]{0,4}(?:[ء-ي]+\s+){0,2}[a-z][a-z0-9]*(?:[._][a-z0-9]+|\d[a-z0-9._]*)',
);

final _separator = RegExp(r'[^ء-يa-z]+');
final _inside = RegExp(r'(?<=[ء-يa-z])[^ء-يa-z\s]+(?=[ء-يa-z])');
final _spelled = RegExp(r'(?<![ء-يa-z])[ء-يa-z](?: [ء-يa-z](?![ء-يa-z]))+');
final _stretched = RegExp(r'([ء-يa-z])\1+');

/// Compare whole words, so an ordinary word is never screened because it
/// happens to sit next to another one. Letters written one by one are joined.
String _words(String plain, {bool glue = false}) {
  final joined = (glue ? plain.replaceAll(_inside, '') : plain)
      .replaceAll(_separator, ' ')
      .trim()
      .replaceAllMapped(_spelled, (m) => m[0]!.replaceAll(' ', ''));
  return ' $joined '.replaceAllMapped(_stretched, (m) => m[1]!);
}

bool _abusive(String plain) {
  for (final words in {_words(plain), _words(plain, glue: true)}) {
    if (_slur.hasMatch(words)) return true;
    for (final hit in _addressed.allMatches(words)) {
      final before = words.substring(0, hit.start).trim().split(' ');
      final near = before.skip(before.length > 5 ? before.length - 5 : 0);
      if (!near.any(_reported.hasMatch)) return true;
    }
  }
  return false;
}

String screenDemoText(Object? raw) {
  if (raw is String && raw.runes.length > 1200) {
    throw const CommunityError('gh_invalid');
  }
  final body = demoBody(raw, 1200).replaceAll(_invisible, '').trim();
  const original = '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹أإآٱىیؤئةکگپچ';
  const folded = '01234567890123456789ااااييويهككبت';
  // Fold full-width ASCII for screening only. Keep the contributor's script
  // and punctuation in the text returned for display and storage.
  final plain = body
      .replaceAllMapped(
        _fullWidth,
        (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xfee0),
      )
      .toLowerCase()
      .replaceAll(RegExp(r'[\u0640\u064b-\u065f\u0670\u06d6-\u06ed]'), '')
      .replaceAllMapped(
        RegExp('[$original]'),
        (m) => folded[original.indexOf(m[0]!)],
      );
  if (!_letterOrDigit.hasMatch(plain)) {
    throw const CommunityError('gh_invalid');
  }
  if (_contact.hasMatch(plain.replaceAll(_numeric, ' # '))) {
    throw const CommunityError('gh_contact');
  }
  if (_spelledOut.hasMatch(plain)) throw const CommunityError('gh_contact');
  if (_underage.hasMatch(plain.replaceAll(_notAge, ' ').trim())) {
    throw const CommunityError('gh_minor');
  }
  if (_abusive(plain)) throw const CommunityError('gh_abuse');
  return body;
}
