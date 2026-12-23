import 'dart:js_interop';

@JS('document.createElement')
external _Anchor _element(String tag);

extension type _Anchor(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
}

// Only this host carries the computer package.
const _packageHost = 'ghareeb-community.lastinglapis1.chatgpt.site';

// The local viewer and the two self-contained files never link to a host.
bool get packageAvailable =>
    Uri.base.scheme == 'https' &&
    Uri.base.host == _packageHost;

void getPackage() {
  if (!packageAvailable) return;
  _element('a')
    ..href = '/Ghareeb-Local.zip'
    ..download = 'Ghareeb-Local.zip'
    ..click();
}
