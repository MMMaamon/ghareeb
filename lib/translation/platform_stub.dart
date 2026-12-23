import 'platform.dart'
    show DeviceTranslationIssue, DeviceTranslationMode, DeviceTranslator;

DeviceTranslator createDeviceTranslator({
  DeviceTranslationMode mode = DeviceTranslationMode.manual,
}) => const _UnsupportedTranslator();

final class _UnsupportedTranslator implements DeviceTranslator {
  const _UnsupportedTranslator();

  @override
  bool get supported => false;

  @override
  Future<String?> detect(String text) async => null;

  @override
  Future<String> translate({
    required String text,
    required String source,
    required String target,
  }) async => throw DeviceTranslationIssue.unsupported;

  @override
  void dispose() {}
}
