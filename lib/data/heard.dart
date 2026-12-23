import '../l10n/catalog.dart';
import 'repository.dart';
import 'text_policy.dart';

/// Two optional, public, separately authored turns. Neither an ordinary
/// response nor a private reaction implies that someone changed their words.
enum Heard {
  note('heardNote', 'وصلني كده'),
  again('heardAgain', 'أقولها بشكل تاني');

  const Heard(this.wire, this._label);
  final String wire, _label;
  String get label => tr(_label);

  static Heard? parse(Object? raw) => switch (raw) {
    'heardNote' => note,
    'heardAgain' => again,
    _ => null,
  };

  static const maxLength = 300;
  static final _break = RegExp(r'[\r\n\u2028\u2029]');
  static final _ftp = RegExp(r'ftp\s*:', caseSensitive: false);
  static final _spaces = RegExp(r'\s+');

  static String _key(String text) => text.trim().replaceAll(_spaces, ' ');

  static String validate(String body) {
    if (body.length > 2400) throw const CommunityError('gh_invalid');
    final parts = body.split('\n\n');
    if (parts.length != 2 ||
        parts.any(_break.hasMatch) ||
        body.runes.any(
          (c) =>
              (c < 32 && c != 9 && c != 10) ||
              c == 127 ||
              (c >= 0xd800 && c <= 0xdfff),
        )) {
      throw const CommunityError('gh_invalid');
    }
    // Screen the whole submission too, e.g. digits split over the two fields.
    if (_ftp.hasMatch(screenDemoText(body))) {
      throw const CommunityError('gh_contact');
    }
    final first = screenDemoText(parts.first),
        second = screenDemoText(parts.last);
    for (final text in [first, second]) {
      final length = text.runes.length;
      if (length < 6 || length > maxLength) {
        throw const CommunityError('gh_invalid');
      }
    }
    if (_key(first) == _key(second)) throw const CommunityError('gh_invalid');
    return '$first\n\n$second';
  }

  static bool copiesSource(String body, String source) {
    final originals = {_key(source), ...source.split(_break).map(_key)};
    return originals.contains(_key(body)) ||
        body.split('\n\n').map(_key).any(originals.contains);
  }

  /// The addressing chain is checked in the feed. Recheck shape and text on
  /// read so a detached or malformed turn never acquires a public label.
  static Heard? read(Json row) {
    final mode = parse(row['intent']);
    final raw = row['body'];
    if (mode == null ||
        row['kind'] != 'reply' ||
        row['parent_id'] is! String ||
        row['reply_to'] is! String ||
        row['reply_to'] == row['id'] ||
        row['reply_to'] == row['parent_id'] ||
        row['quote_id'] != null ||
        row['passage'] != null ||
        row['reply_target_unavailable'] == true ||
        raw is! String) {
      return null;
    }
    try {
      return validate(raw) == raw ? mode : null;
    } on CommunityError {
      return null;
    }
  }
}
