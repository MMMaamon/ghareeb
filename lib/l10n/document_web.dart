import 'package:web/web.dart' as web;

void setDocumentLanguage(String tag, String direction) {
  final root = web.document.documentElement;
  root?.setAttribute('lang', tag);
  root?.setAttribute('dir', direction);
}
