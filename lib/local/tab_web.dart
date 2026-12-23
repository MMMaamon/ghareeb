import 'dart:convert';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

const _name = 'ghareeb.playground.v1';
String? readPlayground() {
  try {
    return web.window.sessionStorage.getItem(_name);
  } catch (_) {
    return null;
  }
}

bool writePlayground(String? encoded) {
  try {
    final store = web.window.sessionStorage;
    if (encoded == null) {
      store.removeItem(_name);
    } else {
      store.setItem(_name, encoded);
    }
    return true;
  } catch (_) {
    return false;
  }
}

/// Optional, foreground-origin notifications. No service worker, tracking
/// endpoint, subscription or identifiers, even when permission is granted.
Future<bool> enableLocalAlerts69() async {
  try {
    if (!web.window.isSecureContext) return false;
    if (web.Notification.permission != 'granted') {
      final value = await web.Notification.requestPermission().toDart;
      if (value.toDart != 'granted') return false;
    }
    return web.Notification.permission == 'granted';
  } catch (_) {
    return false;
  }
}

bool localAlert69(String title) {
  try {
    if (web.Notification.permission != 'granted') return false;
    web.Notification(
      title,
      web.NotificationOptions(tag: 'ghareeb-temporary', silent: true),
    );
    return true;
  } catch (_) {
    return false;
  }
}

@JS('ghPush73')
external JSPromise<JSString> _push73(JSString command);

Future<Map<String, dynamic>> browserPush73(Map<String, dynamic> command) async {
  try {
    final result = await _push73(jsonEncode(command).toJS).toDart;
    return jsonDecode(result.toDart) as Map<String, dynamic>;
  } catch (_) {
    // Older web builds can still use foreground notifications.
    return {'mode': 'foreground'};
  }
}

bool liveAlert73(String title) {
  try {
    if (web.Notification.permission != 'granted') return false;
    web.Notification(
      title,
      web.NotificationOptions(tag: 'ghareeb-activity', silent: true),
    );
    return true;
  } catch (_) {
    return false;
  }
}
