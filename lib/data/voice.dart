import 'repository.dart';
import 'text_policy.dart';

/// Words the writer would say and the writer's own reason. Both stay readable
/// in a regular reply on clients that do not understand this local intent.
final class VoiceLine {
  const VoiceLine._(this.line, this.reason);
  final String line, reason;
  static const wire = 'voiceLine';
  static const maxLine = 240, maxReason = 300;

  static final _break = RegExp(r'[\r\n\u2028\u2029]');
  static final _ftp = RegExp(r'ftp\s*:', caseSensitive: false);

  static VoiceLine _read(String raw) {
    if (raw.length > 2400) throw const CommunityError('gh_invalid');
    final parts = raw.split('\n\n');
    if (parts.length != 2 ||
        parts.any(_break.hasMatch) ||
        raw.runes.any(
          (c) =>
              (c < 32 && c != 9 && c != 10) ||
              c == 127 ||
              (c >= 0xd800 && c <= 0xdfff),
        )) {
      throw const CommunityError('gh_invalid');
    }
    // Catch contact details spread over the separator as well as in a field.
    final whole = screenDemoText(raw);
    if (_ftp.hasMatch(whole)) throw const CommunityError('gh_contact');
    final line = screenDemoText(parts.first),
        reason = screenDemoText(parts.last);
    final n = line.runes.length, m = reason.runes.length;
    if (n < 6 || n > maxLine || m < 6 || m > maxReason || line == reason) {
      throw const CommunityError('gh_invalid');
    }
    return VoiceLine._(line, reason);
  }

  static String validate(String body) {
    final value = _read(body);
    return '${value.line}\n\n${value.reason}';
  }

  static bool copiesSource(String body, String source) {
    final original = {
      source.trim(),
      ...source.split('\n\n').map((s) => s.trim()),
    };
    return original.contains(body) || body.split('\n\n').any(original.contains);
  }

  static VoiceLine? parse(Json row) {
    final raw = row['body'];
    if (row['intent'] != wire ||
        row['kind'] != 'reply' ||
        row['parent_id'] == null ||
        row['quote_id'] != null ||
        row['passage'] != null ||
        row['reply_target_unavailable'] == true ||
        raw is! String) {
      return null;
    }
    try {
      final value = _read(raw);
      return '${value.line}\n\n${value.reason}' == raw ? value : null;
    } on CommunityError {
      return null;
    }
  }
}
