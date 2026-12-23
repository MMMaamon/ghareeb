import 'package:web/web.dart' as web;

bool get externalAvailable => Uri.base.scheme == 'https';

void openExternalTranslation(Uri url) {
  if (!externalAvailable || url.origin != 'https://translate.google.com') {
    return;
  }
  web.HTMLAnchorElement()
    ..href = url.toString()
    ..target = '_blank'
    ..rel = 'noopener noreferrer'
    ..click();
}
