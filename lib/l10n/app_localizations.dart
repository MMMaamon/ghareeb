import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'document.dart' if (dart.library.js_interop) 'document_web.dart';
import 'messages.dart';

const appDelegates = [
  MessageDelegate(),
  ...GlobalMaterialLocalizations.delegates,
];

String appTitle(BuildContext context) => context.tr('غريب');

/// Register the resolved locale only when Material has all delegates ready.
/// This keeps background lookups in sync with widgets during rapid changes.
Widget localizedApp(BuildContext context, Widget? child) {
  final messages = Localizations.of<Messages>(context, Messages)!;
  activateMessages(messages);
  setDocumentLanguage(
    Localizations.localeOf(context).toLanguageTag(),
    Directionality.of(context).name,
  );
  return child!;
}
