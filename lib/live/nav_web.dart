import 'package:web/web.dart' as web;

void openSite(String path) {
  final anchor = web.HTMLAnchorElement()
    ..href = path
    ..target = '_top'
    ..rel = 'noreferrer';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
}

const _key = 'ghareeb.member.session';
String? readTabSession() {
  try {
    return web.window.sessionStorage.getItem(_key);
  } catch (_) {
    return null;
  }
}

void setTabSession(String? value) {
  try {
    final tab = web.window.sessionStorage;
    if (value == null) {
      tab.removeItem(_key);
    } else {
      tab.setItem(_key, value);
    }
  } catch (_) {
    /* In-memory login remains available in restricted browsers. */
  }
}

void clearSharedRoute() => publicPage94('/');

void publicPage94(String location) {
  try {
    final history = web.window.history;
    history.replaceState(history.state, '', location);
  } catch (_) {
    /* The current page remains usable. */
  }
}

const _vault = 'ghareeb.member.vault';
String? readTabVault() {
  try {
    return web.window.sessionStorage.getItem(_vault);
  } catch (_) {
    return null;
  }
}

void setTabVault(String? value) {
  try {
    final tab = web.window.sessionStorage;
    tab.removeItem(_vault);
    if (value != null) tab.setItem(_vault, value);
  } catch (_) {
    // Do not persist a session that could be paired with the wrong key.
    setTabSession(null);
  }
}
