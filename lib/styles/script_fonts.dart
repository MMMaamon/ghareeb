import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';

import '../l10n/language.dart';

const _files = {
  'Han': 'assets/fonts/Han.otf',
  'Hangul': 'assets/fonts/Hangul.otf',
};
final _han = RegExp(r'\p{Script=Han}', unicode: true);
final _hangul = RegExp(r'\p{Script=Hangul}', unicode: true);
final _requested = <String>{};

/// Chinese and Korean fonts are several times larger than the rest of the
/// app's text assets. Fetch one the first time its script is on the screen.
/// Text that is already visible is laid out again as soon as it arrives.
void ensureScriptFonts(String text) {
  if (_requested.length == _files.length) return;
  if (_han.hasMatch(text)) unawaited(_load('Han'));
  if (_hangul.hasMatch(text)) unawaited(_load('Hangul'));
}

/// The reader's own languages, including one used only for typing.
void prepareScriptFonts(Iterable<Locale> locales) {
  for (final locale in locales) {
    switch (AppLanguage.parse(locale.languageCode)) {
      case AppLanguage.chinese:
        unawaited(_load('Han'));
      case AppLanguage.korean:
        unawaited(_load('Hangul'));
      default:
        break;
    }
  }
}

Future<void> _load(String family) async {
  if (!_requested.add(family)) return;
  try {
    final font = FontLoader(family)..addFont(rootBundle.load(_files[family]!));
    await font.load();
  } catch (_) {
    // Offline. A later text or language change can try again.
    _requested.remove(family);
  }
}
