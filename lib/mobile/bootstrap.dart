import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../appeals/repository.dart';
import '../ghareeb_app.dart';
import '../live/keep_stub.dart'
    if (dart.library.js_interop) '../live/keep_web.dart';
import '../live/network.dart';
import '../live/site_mode.dart';
import '../community/state.dart';
import '../cloud/community.dart';
import '../conversations/repository.dart';
import '../privacy/demo_boundary.dart';
import '../privacy/guest_session.dart';
import 'config.dart';
import 'project_check.dart';
import 'session_storage.dart';
import 'storage_retry.dart';

/// The local preview is a build choice. A network error in a live build
/// must never turn a registered member into a local guest.
Future<Widget> startMobile() async {
  if (ProjectConfig.environment.isolatedDemo && kIsWeb) {
    final params = Uri.base.queryParametersAll;
    if (params['guest']?.contains('1') == true) {
      if (params['pair']?.contains('1') == true) return const GuestSession();
      return const GuestSession(child: LocalPlayground(temporary: true));
    }
    if (params['trial']?.contains('1') == true) {
      return const LocalPlayground(temporary: true);
    }
  }
  late SharedPreferences store;
  Future<bool> openStores() async {
    try {
      store = await SharedPreferences.getInstance();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Widget> launch() async {
    const config = ProjectConfig.environment;
    if (config.isolatedDemo &&
        kIsWeb &&
        isGhareebSite(Uri.base) &&
        Uri.base.queryParametersAll['demo']?.contains('1') != true) {
      await restoreDevice();
      return ProviderScope(
        overrides: [localStoreProvider.overrideWithValue(store)],
        child: const LiveNetwork(),
      );
    }
    if (config.isolatedDemo) {
      if (!kIsWeb ||
          Uri.base.queryParametersAll['pair']?.contains('1') == true) {
        return DemoBoundary(store: store);
      }
      return LocalPlayground(store: store, hosted: isGhareebSite(Uri.base));
    }
    return _ConnectionGate(config: config, store: store);
  }

  if (await openStores()) return launch();
  return StorageRetry(
    openStores: openStores,
    launch: launch,
    trial: ProjectConfig.environment.isolatedDemo
        ? const LocalPlayground(temporary: true)
        : null,
  );
}

class _ConnectionGate extends StatefulWidget {
  const _ConnectionGate({required this.config, required this.store});
  final ProjectConfig config;
  final SharedPreferences store;
  @override
  State<_ConnectionGate> createState() => _ConnectionGateState();
}

class _ConnectionGateState extends State<_ConnectionGate> {
  late Future<SupabaseClient> _connection = _connect();
  bool _appeals = false;

  Future<SupabaseClient> _connect() async {
    final config = widget.config;
    final client = http.Client();
    try {
      final features = await checkProject(
        config,
        debug: kDebugMode,
        client: client,
        forLogin: true,
      );
      _appeals = features.localAppeals;
    } finally {
      client.close();
    }
    final prefix = config.storagePrefix;
    final service = await Supabase.initialize(
      url: config.url,
      publishableKey: config.key,
      authOptions: FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        detectSessionInUri: false,
        localStorage: SharedPreferencesLocalStorage(
          persistSessionKey: '$prefix.session',
        ),
        pkceAsyncStorage: ProjectPkceStorage(widget.store, prefix),
      ),
      debug: false,
    );
    return service.client;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SupabaseClient>(
    future: _connection,
    builder: (_, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(body: Center(child: CircularProgressIndicator())),
        );
      }
      if (snapshot.hasError) {
        final cause = snapshot.error;
        final failure = cause is ProjectCheckException
            ? cause
            : const ProjectCheckException(ProjectProblem.unavailable);
        return ProviderScope(
          child: GhareebApp(
            setupError: failure.message,
            retrySetup:
                failure.issue == ProjectProblem.configuration ||
                    failure.issue == ProjectProblem.smsLocked
                ? null
                : () => setState(() => _connection = _connect()),
          ),
        );
      }
      return AccountBoundary(
        client: snapshot.requireData,
        store: widget.store,
        prefix: widget.config.storagePrefix,
        localPilot: kDebugMode && widget.config.local,
        localAppeals: _appeals,
      );
    },
  );
}

/// Destroy the entire navigator and provider cache on account changes,
/// including any open private dialog or unsent draft.
class AccountBoundary extends StatelessWidget {
  const AccountBoundary({
    super.key,
    required this.client,
    required this.store,
    required this.prefix,
    this.localPilot = false,
    this.localAppeals = false,
  });
  final SupabaseClient client;
  final String prefix;
  final bool localPilot, localAppeals;
  final SharedPreferences store;
  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: client.auth.onAuthStateChange,
    builder: (_, _) {
      final session = client.auth.currentSession;
      final remote = RemoteCommunity(
        client,
        session: session == null
            ? null
            : (
                account: session.user.id,
                current: () => client.auth.currentUser?.id,
              ),
      );
      return ProviderScope(
        key: ValueKey((prefix, session?.user.id)),
        overrides: [
          localStoreProvider.overrideWithValue(store),
          repositoryProvider.overrideWithValue(remote),
          if (kDebugMode && localPilot && session != null)
            conversationsProvider.overrideWithValue(PilotConversations(remote)),
          if (kDebugMode && localPilot && localAppeals && session != null)
            appealsProvider.overrideWithValue(
              PilotAppeals(
                remote,
                session.user.id,
                () => client.auth.currentUser?.id,
              ),
            ),
          memberStoragePrefixProvider.overrideWithValue(prefix),
        ],
        child: GhareebApp(auth: client.auth, authenticated: session != null),
      );
    },
  );
}
