import 'dart:ui';

/// A country is a hint for the initial display language, never an identity.
/// Keep codes stable across web, native and temporary guest sessions.
enum AppLanguage {
  arabic('ar', 'العربية'),
  english('en', 'English'),
  french('fr', 'Français'),
  turkish('tr', 'Türkçe'),
  spanish('es', 'Español'),
  german('de', 'Deutsch'),
  russian('ru', 'Русский'),
  chinese('zh', '简体中文'),
  korean('ko', '한국어');

  const AppLanguage(this.code, this.nativeName);
  final String code, nativeName;
  Locale get locale => switch (this) {
    chinese => const Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hans',
      countryCode: 'CN',
    ),
    korean => const Locale('ko', 'KR'),
    _ => Locale(code),
  };

  static final locales = List<Locale>.unmodifiable(values.map((l) => l.locale));
  static AppLanguage? parse(Object? value) =>
      values.where((item) => item.code == value).firstOrNull;
  static AppLanguage fromDevice(List<Locale> locales) {
    for (final locale in locales) {
      final match = parse(locale.languageCode.toLowerCase());
      if (match != null) return match;
    }
    return arabic;
  }
}
