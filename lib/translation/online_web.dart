import 'dart:js_interop';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import 'online.dart';

/// Consent is collected in Flutter. Do not forward credentials or a page URL.
/// A translation is a fetch, never a navigation, prefetch or cache entry.
OnlineRequest createOnlineRequest() {
  final controller = web.AbortController();
  Future<http.Response> get(Uri uri) async {
    final response = await web.window
        .fetch(
          uri.toString().toJS,
          web.RequestInit(
            credentials: 'omit',
            referrerPolicy: 'no-referrer',
            cache: 'no-store',
            redirect: 'error',
            signal: controller.signal,
          ),
        )
        .toDart;
    if (response.status != 200) return http.Response('', response.status);
    final json = (await response.text().toDart).toDart;
    return http.Response(
      json,
      200,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  }

  return OnlineRequest(get: get, dispose: () => controller.abort());
}
