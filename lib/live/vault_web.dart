import 'dart:js_interop';
import 'dart:convert';

@JS('ghVault49')
external JSPromise<JSString> _perform(JSString json);

Future<Map<String, dynamic>> webVault(Map<String, dynamic> command) async {
  final output = await _perform(jsonEncode(command).toJS).toDart;
  return jsonDecode(output.toDart) as Map<String, dynamic>;
}
