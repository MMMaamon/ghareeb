import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('ghArchive86')
external JSPromise<JSString> _archive(JSString password, JSString text);

/// Hands a finished file to the browser's own downloads.
bool saveFile86(String name, String text) {
  try {
    final blob = web.Blob(
      [text.toJS].toJS,
      web.BlobPropertyBag(type: 'application/octet-stream'),
    );
    final address = web.URL.createObjectURL(blob);
    final anchor = web.HTMLAnchorElement()
      ..href = address
      ..download = name;
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    Future<void>.delayed(
      const Duration(minutes: 1),
      () => web.URL.revokeObjectURL(address),
    );
    return true;
  } catch (_) {
    return false;
  }
}

Future<String> sealFile86(String password, String text) async =>
    (await _archive(password.toJS, text.toJS).toDart).toDart;
