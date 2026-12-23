part of 'phrases.dart';

enum PhraseCategory { greeting, thanks, support, discussion, cafe, plans }

class PhraseOption {
  PhraseOption._(this._row, this.category);
  final _Row _row;
  final PhraseCategory category;

  String text(AppLanguage language) => _row[language]!;

  bool matches(String query, AppLanguage source, AppLanguage target) {
    final normalized = PhraseBook._normalize(query);
    return normalized.isEmpty ||
        PhraseBook._normalize(text(source)).contains(normalized) ||
        PhraseBook._normalize(text(target)).contains(normalized);
  }
}
