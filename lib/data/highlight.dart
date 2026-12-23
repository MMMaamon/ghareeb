import '../l10n/catalog.dart';

/// Always chosen by the author, never inferred from their writing.
enum HighlightLens {
  everyday('يوم عادي'),
  difference('وقت الخلاف'),
  support('وقت الشدّة'),
  decision('وقت القرار'),
  retry('فرصة تانية');

  const HighlightLens(this._label);
  final String _label;
  String get label => tr(_label);
  static HighlightLens? parse(Object? raw) =>
      values.where((e) => e.name == raw).firstOrNull;
}

/// A link, not a copy. The reader always resolves the current visible entry.
class StoryPick {
  const StoryPick({
    required this.post,
    required this.author,
    required this.note,
    required this.lens,
    required this.created,
  });
  final String post, author, note;
  final HighlightLens lens;
  final DateTime created;
  static StoryPick? parse(Map<String, dynamic> row) {
    final lens = HighlightLens.parse(row['lens']);
    final created = DateTime.tryParse(row['created_at']?.toString() ?? '');
    final post = row['post'], author = row['author'], note = row['note'] ?? '';
    if (lens == null ||
        created == null ||
        post is! String ||
        author is! String ||
        note is! String) {
      return null;
    }
    return StoryPick(
      post: post,
      author: author,
      note: note,
      lens: lens,
      created: created,
    );
  }
}
