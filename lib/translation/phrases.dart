import 'dart:convert';

import 'package:flutter/services.dart';

import '../l10n/language.dart';
import 'patterns.dart';

part 'phrase_options.dart';
part 'sentences.dart';

typedef PhraseMatch = ({AppLanguage source, String text});
typedef PhraseMatcher =
    PhraseMatch? Function(String text, AppLanguage? source, AppLanguage target);
typedef _Row = Map<AppLanguage, String>;

/// Index only the shipped examples, never words or fragments of a post.
/// Full-phrase matching avoids presenting a partial guess as a translation.
class PhraseBook {
  PhraseBook.fromRows(
    Iterable<Map<String, String>> rows, {
    PhraseMatcher? pattern,
  }) : _pattern = pattern {
    final categories = PhraseCategory.values.asNameMap();
    for (final row in rows) {
      final phrases = {
        for (final lang in AppLanguage.values) lang: row[lang.code]!,
      };
      final category = categories[row['category']];
      if (category != null) _options.add(PhraseOption._(phrases, category));
      for (final entry in phrases.entries) {
        final key = _normalize(entry.value);
        _index.putIfAbsent(key, () => []).add((entry.key, phrases));
      }
    }
  }

  final _options = <PhraseOption>[];
  late final List<PhraseOption> options = List.unmodifiable(_options);
  final PhraseMatcher? _pattern;
  final _index = <String, List<(AppLanguage, _Row)>>{};
  static PhraseBook? _bundled;
  static Future<PhraseBook> load() async {
    final available = _bundled;
    if (available != null) return available;
    try {
      final raw = await rootBundle.loadString(
        'assets/translation/phrases.json',
      );
      final rows = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      return _bundled = PhraseBook.fromRows(
        rows.map((row) => row.cast<String, String>()),
        pattern: matchPattern,
      );
    } catch (_) {
      return PhraseBook.fromRows(const [], pattern: matchPattern);
    }
  }

  static final _marks = RegExp(r'[\u0640\u064b-\u065f\u0670]');
  static final _leading = RegExp(r'^[¡¿]+');
  static final _alef = RegExp(r'[إأآٱ]');
  static final _commas = RegExp(r'[,،，]+');
  static final _ending = RegExp(r'[.!?؟。！？…]+$');
  static final _spaces = RegExp(r'\s+');
  static String _normalize(String text) => text
      .trim()
      .replaceAll(_leading, '')
      .replaceAll(_alef, 'ا')
      .replaceAll(_commas, ' ')
      .replaceAll(_ending, '')
      .replaceAll(_spaces, ' ')
      .replaceAll(_marks, '')
      .replaceAll('İ', 'i')
      .replaceAll('’', "'")
      .toLowerCase()
      .trim();

  PhraseMatch? match(String text, AppLanguage? source, AppLanguage target) {
    if (text.length > 4096) return null;
    // Prefer an exact idiom over a sequence of shorter phrases. Newlines
    // always separate sentences, even if a single-line idiom looks similar.
    if (!text.contains('\n') && !text.contains('\r')) {
      final whole = _exact(text, source, target);
      if (whole != null) return whole;
    }
    return _sentences(text, source, target, _exact);
  }

  PhraseMatch? _exact(String text, AppLanguage? source, AppLanguage target) {
    final rows = _index[_normalize(text)];
    if (rows == null) return _pattern?.call(text, source, target);
    final eligible = rows.where((pair) => source == null || source == pair.$1);
    if (eligible.isEmpty) return null;
    final result = eligible.first.$2[target]!;
    if (eligible.any((pair) => pair.$2[target] != result)) return null;
    final from =
        eligible.where((e) => e.$1 == target).firstOrNull ?? eligible.first;
    return (source: from.$1, text: result);
  }
}
