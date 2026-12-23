import 'dart:convert';
import 'dart:js_interop';

import 'nav_web.dart';

@JS('ghKeep80')
external JSPromise<JSString> _perform(JSString json);

Future<Map<String, dynamic>> _run(Map<String, dynamic> command) async {
  try {
    final output = await _perform(
      jsonEncode(command).toJS,
    ).toDart.timeout(const Duration(seconds: 3));
    return jsonDecode(output.toDart) as Map<String, dynamic>;
  } catch (_) {
    // Private windows and restricted browsers keep the ordinary tab session.
    return const {};
  }
}

/// Only called after the member selects this on the sign-in form.
Future<bool> keepDevice(String token, String vault) async =>
    (await _run({'op': 'save', 'token': token, 'vault': vault}))['saved'] ==
    true;

Future<void> forgetDevice(String token) =>
    _run({'op': 'forget', 'token': token});

/// Fill a new tab before the first screen. An existing tab always keeps its
/// own account, and the server still decides whether the session is valid.
Future<void> restoreDevice() async {
  if (readTabSession() != null) return;
  final value = (await _run({'op': 'load'}))['value'];
  if (value is! Map<String, dynamic>) return;
  setTabSession(value['token'] as String);
  setTabVault(value['vault'] as String);
}
