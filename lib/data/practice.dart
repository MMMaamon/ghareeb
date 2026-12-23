import '../l10n/catalog.dart';

/// The author describes their own experience. The app never infers a result
/// or a personality trait from a reaction or a popular suggestion.
enum PracticeKind {
  didTry('طبّقتها زي ما هي', 'إيه اللي عملته فعلًا عشان تجرّب الخطوة؟'),
  didAdjust('عدّلتها', 'غيّرت إيه في الخطوة عشان تناسب الموقف؟'),
  didRethink('جرّبت وراجعت نفسي', 'إمتى حسّيت إنك محتاج تغيّر طريقتك؟');

  const PracticeKind(this._label, this._hint);
  final String _label, _hint;
  String get label => tr(_label);
  String get hint => tr(_hint);

  static PracticeKind? parse(Object? raw) =>
      values.where((kind) => kind.name == raw).firstOrNull;
}

/// Preserve two readable paragraphs on old clients. The third party's text
/// isn't embedded. An unavailable reference leaves the author's own words.
class Practice {
  const Practice(this.kind, this.action, this.result);
  final PracticeKind kind;
  final String action, result;

  static Practice? parse(Map<String, dynamic> row) {
    if (row['kind'] != 'story' || row['parent_id'] != null) return null;
    final kind = PracticeKind.parse(row['intent']);
    final body = row['body'];
    if (kind == null || body is! String) return null;
    final parts = body.split('\n\n');
    if (parts.length != 2) return null;
    final action = parts.first.trim(), result = parts.last.trim();
    if (action == result) return null;
    for (final line in [action, result]) {
      final n = line.runes.length;
      if (n < 6 || n > 599 || line.contains(RegExp(r'[\r\n]'))) return null;
    }
    return Practice(kind, action, result);
  }
}
