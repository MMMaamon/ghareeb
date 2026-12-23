import 'dart:async';
import 'dart:js_interop';

import 'platform.dart'
    show DeviceTranslationIssue, DeviceTranslationMode, DeviceTranslator;

DeviceTranslator createDeviceTranslator({
  DeviceTranslationMode mode = DeviceTranslationMode.manual,
}) => _BrowserTranslator(mode);

@JS('Translator')
external _Factory<_Translator>? get _translator;

@JS('LanguageDetector')
external _Factory<_Detector>? get _detector;

extension type _Factory<T extends _Session>(JSObject _) implements JSObject {
  @JS('create')
  external JSAny? get createMethod;
  @JS('availability')
  external JSAny? get availabilityMethod;
  external JSPromise<JSString> availability([_Options options]);
  external JSPromise<T> create(_Options options);
}

@JS('AbortController')
extension type _AbortController._(JSObject _) implements JSObject {
  external factory _AbortController();
  external JSObject get signal;
  external void abort();
}

@JS('DOMException')
extension type _BrowserError._(JSObject _) implements JSObject {
  external String get name;
}

DeviceTranslationIssue _browserIssue(Object error) {
  try {
    final value = error as JSAny;
    if (value.isA<_BrowserError>()) {
      return switch ((value as _BrowserError).name) {
        'NotSupportedError' => DeviceTranslationIssue.unsupported,
        'AbortError' => DeviceTranslationIssue.cancelled,
        _ => DeviceTranslationIssue.failed,
      };
    }
  } on TypeError {
    // A Dart-side error (e.g. a timeout) need not have a JS representation.
  }
  return DeviceTranslationIssue.failed;
}

extension type _Options._(JSObject _) implements JSObject {
  external factory _Options({
    String sourceLanguage,
    String targetLanguage,
    JSObject signal,
  });
}

extension type _Session(JSObject _) implements JSObject {
  external void destroy();
}

extension type _Translator(JSObject _) implements _Session {
  external JSPromise<JSString> translate(String text, _Options options);
}

extension type _Detector(JSObject _) implements _Session {
  external JSPromise<JSArray<_Match>> detect(String text, _Options options);
}

extension type _Match(JSObject _) implements JSObject {
  external String get detectedLanguage;
  external double get confidence;
}

// Chrome uses zh for Simplified Chinese and zh-Hant for Traditional Chinese.
const _languages = {'ar', 'en', 'fr', 'tr', 'es', 'de', 'ru', 'zh', 'ko'};

final class _BrowserTranslator implements DeviceTranslator {
  _BrowserTranslator(this._mode);

  final DeviceTranslationMode _mode;
  final _pending = <_Request>{};
  bool _disposed = false;

  @override
  bool get supported =>
      !_disposed &&
      (_translator?.createMethod.typeofEquals('function') ?? false);

  @override
  Future<String?> detect(String text) async {
    if (_disposed) throw DeviceTranslationIssue.cancelled;
    final api = _detector;
    if (text.trim().isEmpty ||
        api == null ||
        !api.availabilityMethod.typeofEquals('function') ||
        !api.createMethod.typeofEquals('function')) {
      return null;
    }
    try {
      // Preserve transient user activation for the translator itself. Never
      // request a detector download or wait for one already in progress.
      return await _run(const Duration(milliseconds: 900), (request) async {
        if ((await api.availability().toDart).toDart != 'available') {
          return null;
        }
        final options = _Options(signal: request.signal);
        final detector = request.attach(await api.create(options).toDart);
        final matches = (await detector.detect(text, options).toDart).toDart;
        final best = matches.firstOrNull;
        if (best == null || !(best.confidence >= 0.7)) return null;
        final code = best.detectedLanguage.toLowerCase().split('-').first;
        return _languages.contains(code) ? code : null;
      });
    } on DeviceTranslationIssue catch (issue) {
      if (issue == DeviceTranslationIssue.cancelled) rethrow;
      return null;
    }
  }

  @override
  Future<String> translate({
    required String text,
    required String source,
    required String target,
  }) async {
    if (_disposed) throw DeviceTranslationIssue.cancelled;
    final api = _translator;
    if (api == null ||
        !supported ||
        !_languages.contains(source) ||
        !_languages.contains(target)) {
      throw DeviceTranslationIssue.unsupported;
    }
    if (source == target || text.trim().isEmpty) return text;
    return _run(_mode.timeout, (request) async {
      final options = _Options(
        sourceLanguage: source,
        targetLanguage: target,
        signal: request.signal,
      );
      String? availability;
      if (api.availabilityMethod.typeofEquals('function')) {
        final state = await api
            .availability(options)
            .toDart
            .timeout(const Duration(milliseconds: 1500));
        availability = state.toDart;
        request.checkActive();
      }
      if (!_mode.permitsCreation(availability)) {
        throw DeviceTranslationIssue.unsupported;
      }
      final translator = request.attach(await api.create(options).toDart);
      final result = await translator.translate(text, options).toDart;
      if (result.toDart.trim().isEmpty) throw DeviceTranslationIssue.failed;
      return result.toDart;
    });
  }

  Future<T> _run<T>(Duration limit, Future<T> Function(_Request) work) async {
    final request = _Request();
    _pending.add(request);
    final timer = Timer(
      limit,
      () => request.abort(DeviceTranslationIssue.failed),
    );
    try {
      // availability() is not abortable. End the Dart wait even when the
      // browser never settles a pending promise.
      final result = await Future.any<T>([
        request.stopped.future,
        work(request),
      ]);
      request.checkActive();
      return result;
    } on DeviceTranslationIssue {
      rethrow;
    } catch (error) {
      // Do not pass browser errors or any input text through to the UI.
      request.checkActive();
      throw _browserIssue(error);
    } finally {
      timer.cancel();
      _pending.remove(request);
      request.release();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final request in _pending) {
      request.abort(DeviceTranslationIssue.cancelled);
    }
  }
}

final class _Request {
  final _controller = _AbortController();
  final stopped = Completer<Never>();
  _Session? _session;
  DeviceTranslationIssue? _issue;

  JSObject get signal {
    checkActive();
    return _controller.signal;
  }

  void checkActive() {
    if (_issue case final issue?) throw issue;
  }

  T attach<T extends _Session>(T session) {
    _session = session;
    // A browser may finish create() after cancellation. Release that session
    // immediately and never submit text to it.
    if (_issue != null) release();
    checkActive();
    return session;
  }

  void abort(DeviceTranslationIssue issue) {
    if (_issue != null) return;
    _issue = issue;
    stopped.completeError(issue);
    _controller.abort();
    release();
  }

  void release() {
    try {
      _session?.destroy();
    } catch (_) {
      // Aborting the controller can itself destroy the session.
    }
    _session = null;
  }
}
