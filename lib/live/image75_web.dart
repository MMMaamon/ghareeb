import 'package:web/web.dart' as web;

bool get canSaveCard75 => true;
void saveCard75(String png) {
  final link = web.HTMLAnchorElement()
    ..download = 'Ghareeb.png'
    ..href = 'data:image/png;base64,$png';
  web.document.body?.append(link);
  try {
    link.click();
  } finally {
    link.remove();
  }
}
