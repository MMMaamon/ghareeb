import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// The phone's own share sheet. Computers mostly have none, so they copy.
bool get canSend82 {
  final navigator = web.window.navigator as JSObject;
  return navigator.has('share') && web.window.navigator.maxTouchPoints > 0;
}

/// Opens the sheet with the question and its public link. The person chooses
/// the app and the recipient there. False means it could not open; closing it
/// is a choice, not a failure.
Future<bool> send82(String text) async {
  try {
    await web.window.navigator.share(web.ShareData(text: text)).toDart;
    return true;
  } catch (error) {
    return error.toString().contains('AbortError');
  }
}
