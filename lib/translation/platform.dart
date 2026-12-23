export 'platform_stub.dart'
    if (dart.library.js_interop) 'platform_web.dart'
    show createDeviceTranslator;

enum DeviceTranslationIssue { unsupported, failed, cancelled }

/// Automatic reading must never initiate a download, even on older browsers
/// that provide create() without a way to check language pack availability.
enum DeviceTranslationMode {
  manual(Duration(minutes: 2)),
  reading(Duration(seconds: 4));

  const DeviceTranslationMode(this.timeout);
  final Duration timeout;

  bool permitsCreation(String? availability) => switch (this) {
    manual => availability != 'unavailable',
    reading => availability == 'available',
  };
}

/// An on-device translator scoped to the invoking screen or request.
abstract interface class DeviceTranslator {
  bool get supported;

  /// Returns null if a ready detector cannot confidently identify the source.
  Future<String?> detect(String text);

  /// Manual translation requires a gesture in case a language pack is needed.
  Future<String> translate({
    required String text,
    required String source,
    required String target,
  });

  /// Cancels all pending work and releases the underlying models.
  void dispose();
}
