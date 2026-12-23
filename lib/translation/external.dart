import '../l10n/language.dart';

export 'external_stub.dart' if (dart.library.js_interop) 'external_web.dart';

/// Only construct this URL after the reader agrees to leave the application.
/// No account identifiers, page addresses, attribution or tracking fields.
Uri externalTranslationUrl(String text, AppLanguage? from, AppLanguage to) {
  String code(AppLanguage lang) =>
      lang == AppLanguage.chinese ? 'zh-CN' : lang.code;
  return Uri.https('translate.google.com', '/', {
    'sl': from == null ? 'auto' : code(from),
    'tl': code(to),
    'text': text,
    'op': 'translate',
  });
}
