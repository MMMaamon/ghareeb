import '../l10n/language.dart';

final _links = RegExp(
  r'(?:https?://|www\.)\S+|@[\p{L}\p{M}\d_.-]+',
  unicode: true,
  caseSensitive: false,
);
final _letters = RegExp(r'\p{L}', unicode: true);
final _latin = RegExp(r'\p{Script=Latin}', unicode: true);
final _scripts = {
  AppLanguage.arabic: RegExp(r'\p{Script=Arabic}', unicode: true),
  AppLanguage.russian: RegExp(r'\p{Script=Cyrillic}', unicode: true),
  AppLanguage.korean: RegExp(r'\p{Script=Hangul}', unicode: true),
  AppLanguage.chinese: RegExp(r'\p{Script=Han}', unicode: true),
};

/// A local, editable suggestion for the source of a public post or reply.
/// Require a clear majority of letters, including unsupported scripts in the
/// denominator. A quoted word in another script shouldn't decide the pair.
AppLanguage? onlineHint(String text) {
  final plain = text.replaceAll(_links, ' ');
  final letters = _letters.allMatches(plain).map((m) => m[0]!).join();
  if (letters.isEmpty) return null;
  final minimum = (letters.runes.length * .6).ceil();
  for (final entry in _scripts.entries) {
    if (entry.value.allMatches(letters).length >= minimum) return entry.key;
  }
  if (_latin.allMatches(letters).length < minimum) return null;

  final words = plain.replaceAll('İ', 'i').toLowerCase().split(_breaks).toSet();
  AppLanguage? best;
  var high = 1;
  for (final entry in _profiles.entries) {
    final profile = entry.value;
    // Count each word once. One greeting or two supporting words suffice.
    var score = profile.pattern.hasMatch(plain) ? 2 : 0;
    score += profile.distinct.intersection(words).length * 2;
    score += profile.common.intersection(words).length;
    if (score > high) {
      high = score;
      best = entry.key;
    } else if (score == high) {
      best = null;
    }
  }
  return best;
}

final _breaks = RegExp(r'[^\p{Script=Latin}]+', unicode: true);

class _Profile {
  _Profile(String expression, String strong, String weak)
    : pattern = RegExp(expression, caseSensitive: false, unicode: true),
      distinct = strong.split(' ').toSet(),
      common = weak.split(' ').toSet();

  final RegExp pattern;
  final Set<String> distinct, common;
}

final _profiles = {
  AppLanguage.english: _Profile(
    r'\b(?:[a-z]+n[’\x27]t|you[’\x27]re|i[’\x27]m)\b',
    'hi hello hey thanks thank please sorry yes welcome nice wonderful amazing '
        'awesome great really beautiful happy good morning well love today tomorrow '
        'the where what when why which how that this there would could should',
    'i you for is are was have has my your and with on of in to can will it '
        'we do did they their just about from at not so an near under over our',
  ),
  AppLanguage.french: _Profile(
    r'[œàâèêëîïôùû]|\bc[’\x27]est\b',
    'bonjour bonsoir merci salut coucou oui superbes superbe magnifique '
        'beaucoup jamais toujours très génial aussi vraiment avec pour dans vous '
        'aujourd demain comment pourquoi suis félicitations',
    'je le la les une un est des et nous mon ma bien pas avez tu ce que plus '
        'sur il du au tout fait ça cette',
  ),
  AppLanguage.spanish: _Profile(
    '[ñ¡¿]',
    'hola gracias buenos buenas días sí muchas genial increíble hermoso '
        'precioso encanta mañana también mucho quiero hoy está cómo qué dónde '
        'muy realmente siempre nunca soy para porque',
    'yo el la los las una un que de por con es esto me nos hay más bien se '
        'te todo mi gusta este esta y tu',
  ),
  AppLanguage.german: _Profile(
    '[ßä]',
    'hallo danke dank bitte schön tschüss toll wunderbar genau supergut '
        'liebe wirklich einfach heute morgen guten sehr nicht ich für warum '
        'auch aber großartig',
    'du und der das die ist mit den ein eine zu wir sind mein wie gut bin '
        'von auf im so es ja noch was mir haben dir',
  ),
  AppLanguage.turkish: _Profile(
    '[ğışİ]',
    'merhaba selam teşekkürler teşekkür ederim günaydın evet hayır güzel '
        'harika süper kesinlikle gerçekten bence çok değil bugün yarın için '
        'nasıl neden seviyorum herkes',
    'ben bir ve bu sen iyi ile daha var bana ne de mi ama her kadar en gibi',
  ),
};
