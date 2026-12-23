import 'dart:convert';

/// MyMemory accepts one paragraph of at most 500 UTF-8 bytes. Keep the
/// original separators locally and prefer splitting on a word boundary.
final _paragraphs = RegExp(r'[^\r\n\u0085\u2028\u2029]+');
final _boundary = RegExp(r'[\s、。！？،؛؟]');
final _letter = RegExp(r'\p{L}', unicode: true);

typedef Segment = ({int start, int end});

Iterable<Segment> translationSegments(String text) sync* {
  for (final match in _paragraphs.allMatches(text)) {
    var start = match.start;
    while (start < match.end) {
      final remaining = text.substring(start, match.end);
      final end = start + _cut(remaining);
      final chunk = text.substring(start, end);
      final term = chunk.trim();
      if (_letter.hasMatch(term)) {
        final from = start + chunk.indexOf(term);
        yield (start: from, end: from + term.length);
      }
      start = end;
    }
  }
}

int _cut(String value) {
  if (utf8.encode(value).length <= 500) return value.length;
  var offset = 0;
  var bytes = 0;
  var boundary = 0;
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    bytes += utf8.encode(char).length;
    if (bytes > 500) break;
    offset += char.length;
    if (_boundary.hasMatch(char)) boundary = offset;
  }
  return boundary > 0 ? boundary : offset;
}
