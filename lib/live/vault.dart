part of 'network.dart';

typedef VaultAction = Future<Json> Function(Json);
final liveVaultProvider = Provider<VaultAction>((ref) => webVault);

/// All bridge calls fail closed. Neither password nor recovery code is part
/// of the transport object. A test double can be injected in widget tests.
Future<Json> _vault(VaultAction action, Json payload) async {
  try {
    return await action(payload);
  } catch (_) {
    throw const CommunityError('gh_vault');
  }
}

class _SessionKeys {
  const _SessionKeys(this.local, this.envelope);
  final String local;
  final Json envelope;

  static _SessionKeys? restore() {
    final raw = readTabVault();
    if (raw == null || readTabSession() == null) return null;
    try {
      final value = jsonDecode(raw) as Json;
      return _SessionKeys(value['local'] as String, value['envelope'] as Json);
    } catch (_) {
      return null;
    }
  }

  String encode() => jsonEncode({'local': local, 'envelope': envelope});
}
