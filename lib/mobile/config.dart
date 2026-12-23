class ProjectConfig {
  const ProjectConfig({
    required this.url,
    required this.key,
    required this.instanceId,
    this.local = false,
    this.demo = false,
    this.enableSms = false,
  });

  static const environment = ProjectConfig(
    url: String.fromEnvironment('GHAREEB_SUPABASE_URL'),
    key: String.fromEnvironment('GHAREEB_SUPABASE_PUBLISHABLE_KEY'),
    instanceId: String.fromEnvironment('GHAREEB_INSTANCE_ID'),
    local: bool.fromEnvironment('GHAREEB_LOCAL'),
    demo: bool.fromEnvironment('GHAREEB_DEMO'),
    enableSms: bool.fromEnvironment('GHAREEB_ENABLE_SMS'),
  );

  final String url, key, instanceId;
  final bool local, demo, enableSms;

  static const localUrl = 'http://127.0.0.1:56321';
  static final _hosted = RegExp(r'^https://[a-z0-9]{20}\.supabase\.co$');
  static final _publishable = RegExp(r'^sb_publishable_[a-zA-Z0-9_-]+$');
  static final _instance = RegExp(
    r'^[\da-f]{8}-[\da-f]{4}-4[\da-f]{3}-[89ab][\da-f]{3}-[\da-f]{12}$',
  );

  bool get isolatedDemo =>
      demo &&
      !local &&
      !enableSms &&
      url.isEmpty &&
      key.isEmpty &&
      instanceId.isEmpty;
  bool valid({required bool debug}) =>
      !demo &&
      (local ? (debug && url == localUrl) : _hosted.hasMatch(url)) &&
      _publishable.hasMatch(key) &&
      _instance.hasMatch(instanceId);

  String get storagePrefix =>
      'ghareeb.${local ? "local" : "cloud"}.${Uri.parse(url).host}.$instanceId';
}
