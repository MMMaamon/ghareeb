import 'repository.dart';

String demoBody(Object? raw, int maximum) {
  if (raw is! String ||
      raw.trim().isEmpty ||
      raw.trim().runes.length > maximum) {
    throw const CommunityError('gh_invalid');
  }
  return raw.trim();
}

// Keep demo heuristics in step with gh_private.checked_text. Server-side
// normalization (including NFKC) remains authoritative for real members.
final _invisible = RegExp(r'[\u200b-\u200f\u202a-\u202e\u2060-\u206f\ufeff]');
final _letterOrDigit = RegExp(r'[\p{L}\p{Nd}]', unicode: true);
final _fullWidth = RegExp(r'[\uff01-\uff5e]');
final _contact = RegExp(
  r'@|https?\s*:|www\.|\.(com|net|org|io|me|ly|co|eg|app|dev|info|link|xyz)([^a-z]|$)|(?:\p{Nd}[\s()_.+/-]*){7}',
  unicode: true,
);
final _abuse = RegExp(
  r'كسمك|كسامك|كسمامك|ابنمتناك|متناك|ابنوسخه|ابنالوسخه|ابنشرموطه|شرموط|ياعرص|ياخول|قحبه|ياحمار|ياكلب|ياغبي|يابهيم|يامغفل|ياوسخ|يازباله|ياحقير|ياحيوان|يلعنابوك|يلعنامك|ياعبيط|fuckyou|bitch',
);
final _slur = RegExp(
  r'(^|[^ء-ي])(خول|عرص|غبي|حقير|وسخ|عبيط|بضان|احا|ابن الكلب)([^ء-ي]|$)',
);

String screenDemoText(Object? raw) {
  if (raw is String && raw.runes.length > 1200) {
    throw const CommunityError('gh_invalid');
  }
  final body = demoBody(raw, 1200).replaceAll(_invisible, '').trim();
  const original = '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹أإآٱىؤئةکگپچ';
  const folded = '01234567890123456789اااايويهككبت';
  // Fold full-width ASCII for screening only. Keep the contributor's script
  // and punctuation in the text returned for display and storage.
  final plain = body
      .replaceAllMapped(
        _fullWidth,
        (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xfee0),
      )
      .toLowerCase()
      .replaceAll(RegExp(r'[\u0640\u064b-\u065f\u0670\u06d6-\u06ed]'), '')
      .replaceAllMapped(
        RegExp('[$original]'),
        (m) => folded[original.indexOf(m[0]!)],
      );
  if (!_letterOrDigit.hasMatch(plain)) {
    throw const CommunityError('gh_invalid');
  }
  if (_contact.hasMatch(plain)) throw const CommunityError('gh_contact');
  final compact = plain
      .replaceAll(RegExp('[^ء-يa-z]'), '')
      .replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
  if (_abuse.hasMatch(compact) || _slur.hasMatch(plain)) {
    throw const CommunityError('gh_abuse');
  }
  return body;
}
