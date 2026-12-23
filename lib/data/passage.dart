/// Stable segmentation for local sentence replies. A reply stores one index
/// into the immutable source, never a second copy of someone's words.
/// Keep closing punctuation attached. Break long turns on word boundaries
/// and preserve whitespace and Unicode graphemes inside each excerpt.
List<String> splitPassages(String body) {
  final lines = <String>[];
  void append(String raw) {
    var part = raw.trim();
    while (part.length > 160) {
      final cut = part.lastIndexOf(_space, 160);
      final stop = cut <= 0 ? part.indexOf(_space, 160) : cut;
      if (stop < 1) break;
      lines.add(part.substring(0, stop).trimRight());
      part = part.substring(stop).trimLeft();
    }
    if (part.isNotEmpty) lines.add(part);
  }

  var from = 0;
  for (final match in _boundary.allMatches(body)) {
    append(body.substring(from, match.end));
    from = match.end;
  }
  append(body.substring(from));
  return List.unmodifiable(lines);
}

final _space = RegExp(r'\s');
final _boundary = RegExp(
  r'''(?:[.!?؟؛;…。！？]+[»”’)"'\]]*(?=\s|$)|[。！？؟؛]+|[\r\n\u2028\u2029]+)''',
  unicode: true,
);
