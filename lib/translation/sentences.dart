part of 'phrases.dart';

// A full stop between words may be part of a domain. Do not split it.
// Skip social decorations only at the edges of a sentence, never in a word.
final _boundary = RegExp(r'[.!?؟。！？…]+|[\r\n]+', unicode: true);
final _afterPeriod = RegExp(r'\s|\p{Extended_Pictographic}', unicode: true);
final _token = RegExp(
  r'\s+|@[\p{L}\p{N}_][\p{L}\p{M}\p{N}_]*|'
  r'[\p{Extended_Pictographic}\p{Emoji_Modifier}\p{Regional_Indicator}\uFE0F\u200D]|(.)',
  unicode: true,
);

/// Only produce a result if every sentence can be translated from the
/// same language. All intermediate data is scoped to this one call.
PhraseMatch? _sentences(
  String text,
  AppLanguage? source,
  AppLanguage target,
  PhraseMatcher lookup,
) {
  final output = StringBuffer();
  var start = 0;
  var count = 0;
  bool append(String part, String boundary) {
    var first = -1;
    var last = -1;
    for (final token in _token.allMatches(part)) {
      if (token.group(1) != null) {
        if (first < 0) first = token.start;
        last = token.end;
      } else if (token[0]!.startsWith('@') &&
          token.start != 0 &&
          part[token.start - 1].trim().isNotEmpty) {
        return false;
      }
    }
    if (first < 0) {
      output.write(part);
      output.write(boundary);
      return true;
    }
    if (++count > 64) return false;
    final result = lookup(part.substring(first, last), source, target);
    if (result == null || (source != null && result.source != source)) {
      return false;
    }
    source = result.source;
    final punctuation = boundary.trim().isNotEmpty;
    final suffix = part.substring(last);
    final ending = PhraseBook._ending.firstMatch(result.text);
    final body = ending == null || !punctuation
        ? result.text
        : result.text.substring(0, ending.start).trimRight();
    // Chinese sentences are often written without intervening spaces.
    if (first == 0 &&
        start > 0 &&
        target != AppLanguage.chinese &&
        text[start - 1].trim().isNotEmpty) {
      output.write(' ');
    }
    output.write(part.substring(0, first));
    output.write(body);
    output.write(punctuation ? suffix.trimRight() : suffix);
    output.write(punctuation ? _localMarks(boundary, target) : boundary);
    return true;
  }

  for (final edge in _boundary.allMatches(text)) {
    final mark = edge[0]!;
    if (mark.startsWith('.') &&
        edge.end < text.length &&
        _afterPeriod.matchAsPrefix(text, edge.end) == null) {
      return null;
    }
    if (!append(text.substring(start, edge.start), mark)) return null;
    start = edge.end;
  }
  if (!append(text.substring(start), '') || count == 0) return null;
  return (source: source!, text: output.toString());
}

String _localMarks(String marks, AppLanguage target) {
  final basic = marks
      .replaceAll('؟', '?')
      .replaceAll('？', '?')
      .replaceAll('！', '!')
      .replaceAll('。', '.');
  return switch (target) {
    AppLanguage.arabic => basic.replaceAll('?', '؟'),
    AppLanguage.chinese =>
      basic.replaceAll('?', '？').replaceAll('!', '！').replaceAll('.', '。'),
    AppLanguage.french when basic.startsWith('!') || basic.startsWith('?') =>
      ' $basic',
    _ => basic,
  };
}
