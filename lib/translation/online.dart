import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../l10n/language.dart';
import '../privacy/session_mode.dart';
import 'online_segments.dart';
import 'online_stub.dart' if (dart.library.js_interop) 'online_web.dart';

/// Online translations are opt-in on the hosted site. Local bundles and
/// temporary sessions retain the device-only path.
final onlineFactoryProvider = Provider<OnlineRequest Function()?>((ref) {
  if (!kIsWeb ||
      Uri.base.scheme != 'https' ||
      ref.watch(temporarySessionProvider)) {
    return null;
  }
  return createOnlineRequest;
});

class OnlineResult {
  const OnlineResult({this.text, this.limited = false});
  final String? text;
  final bool limited;
}

/// A disposable request per visible text. Nothing is persisted across
/// requests. Identity, surrounding comments and account data stay local.
class OnlineRequest {
  OnlineRequest({
    required Future<http.Response> Function(Uri) get,
    required VoidCallback dispose,
  }) : _get = get,
       _dispose = dispose;
  final Future<http.Response> Function(Uri) _get;
  final VoidCallback _dispose;
  bool _closed = false;

  void close() {
    if (_closed) return;
    _closed = true;
    _dispose();
  }

  static String _code(AppLanguage language) =>
      language == AppLanguage.chinese ? 'zh-CN' : language.code;

  Future<OnlineResult> _translate(String term, String pair) async {
    final uri = Uri.https('api.mymemory.translated.net', '/get', {
      'q': term,
      'langpair': pair,
    });
    final response = await _get(uri).timeout(const Duration(seconds: 15));
    if (_closed) return const OnlineResult();
    if (response.statusCode != 200) {
      return OnlineResult(limited: response.statusCode == 429);
    }
    if (response.bodyBytes.length > 128 * 1024) return const OnlineResult();
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map<String, dynamic>) return const OnlineResult();
    final status = data['responseStatus'].toString();
    final quota = data['quotaFinished'];
    if (status == '429' || const [true, 'true', 1, '1'].contains(quota)) {
      return const OnlineResult(limited: true);
    }
    if (data['responseData'] case {
      'translatedText': final String output,
    } when status == '200') {
      final value = output.trim();
      if (value.toUpperCase().startsWith('MYMEMORY WARNING')) {
        return const OnlineResult(limited: true);
      }
      if (value.isNotEmpty &&
          value.length <= 4096 &&
          !value.toUpperCase().startsWith('MYMEMORY ERROR')) {
        return OnlineResult(text: value);
      }
    }
    return const OnlineResult();
  }

  Future<OnlineResult> run({
    required String text,
    required AppLanguage source,
    required AppLanguage target,
  }) async {
    try {
      if (_closed ||
          source == target ||
          text.trim().isEmpty ||
          text.runes.length > 1200) {
        return const OnlineResult();
      }
      final pair = '${_code(source)}|${_code(target)}';
      final output = StringBuffer();
      final seen = <String, String>{};
      var offset = 0;
      for (final segment in translationSegments(text)) {
        final term = text.substring(segment.start, segment.end);
        if (!seen.containsKey(term)) {
          final response = await _translate(term, pair);
          if (_closed) return const OnlineResult();
          final translated = response.text;
          if (translated == null) return response;
          seen[term] = translated;
        }
        output
          ..write(text.substring(offset, segment.start))
          ..write(seen[term]);
        offset = segment.end;
      }
      output.write(text.substring(offset));
      final translated = output.toString();
      if (translated.trim() != text.trim()) {
        return OnlineResult(text: translated);
      }
    } catch (_) {
      // A browser can reject fetch with a JS error. Never leak its URL or
      // display a partial success when one fragment failed.
    } finally {
      close();
    }
    return const OnlineResult();
  }
}
