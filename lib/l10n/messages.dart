import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../styles/script_fonts.dart';
import 'catalog.dart';
import 'language.dart';

export 'catalog.dart';

extension LocalizedCopy on BuildContext {
  String tr(String source, [List<Object?> values = const []]) =>
      (Localizations.of<Messages>(this, Messages) ?? displayMessages).format(
        source,
        values,
      );
}

class MessageDelegate extends LocalizationsDelegate<Messages> {
  const MessageDelegate();

  // Nine small, immutable catalogues at most. Only read a language when
  // first requested and reuse its parsed messages on subsequent switches.
  static final _loaded = {'ar': Messages.arabic};
  @override
  bool isSupported(Locale locale) =>
      AppLanguage.parse(locale.languageCode) != null;
  @override
  Future<Messages> load(Locale locale) {
    final existing = _loaded[locale.languageCode];
    if (existing != null) return SynchronousFuture(existing);
    return loadCatalog(locale.languageCode);
  }

  Future<Messages> loadCatalog(String code) async {
    prepareScriptFonts([Locale(code)]);
    final text = await rootBundle.loadString(
      'assets/l10n/$code.json',
      cache: false,
    );
    final data = (jsonDecode(text) as Map).cast<String, String>();
    return _loaded[code] = Messages(code, Map.unmodifiable(data));
  }

  @override
  bool shouldReload(MessageDelegate old) => false;
}
