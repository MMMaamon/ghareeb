import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../styles/script_fonts.dart';
import 'language.dart';

/// The edge returns only a supported language tag. No IP address, location
/// permission, third-party lookup or persisted network location is needed.
Future<AppLanguage> detectLanguage({
  required Uri origin,
  required List<Locale> device,
  required Future<http.Response> Function(Uri) get,
  Duration timeout = const Duration(milliseconds: 1300),
}) async {
  final fallback = AppLanguage.fromDevice(device);
  if (origin.scheme != 'https' || origin.host.isEmpty) return fallback;
  try {
    final response = await get(
      origin.resolve('/api/display-language'),
    ).timeout(timeout);
    if (response.statusCode == 200) {
      return AppLanguage.parse(response.body.trim()) ?? fallback;
    }
  } on Exception {
    // Offline, captive portal or a deployment without geolocation.
  }
  return fallback;
}

/// Evaluated once during application bootstrap, before building the navigator.
AppLanguage automaticLanguage = AppLanguage.arabic;
Future<void> prepareLanguage() async {
  final locales = PlatformDispatcher.instance.locales;
  prepareScriptFonts(locales);
  automaticLanguage = kIsWeb
      ? await detectLanguage(origin: Uri.base, device: locales, get: http.get)
      : AppLanguage.fromDevice(locales);
}
