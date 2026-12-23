import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'appeals/entry.dart';
import 'community/home.dart';
import 'community/state.dart';
import 'data/demo.dart';
import 'data/repository.dart';
import 'identity/welcome.dart';
import 'l10n/app_localizations.dart';
import 'l10n/detection.dart';
import 'l10n/language.dart';
import 'l10n/language_controller.dart';
import 'l10n/messages.dart';
import 'live/nav_stub.dart' if (dart.library.js_interop) 'live/nav_web.dart';
import 'live/site_mode.dart';
import 'mobile/day_boundary.dart';
import 'mobile/demo_recovery.dart';
import 'navigation/back_shortcuts.dart';
import 'styles/appearance.dart';
import 'styles/brand.dart';
import 'styles/ghareeb_theme.dart';
import 'styles/palette.dart';

final authProvider = Provider<GoTrueClient?>((_) => null);

class GhareebApp extends ConsumerStatefulWidget {
  const GhareebApp({
    super.key,
    this.auth,
    this.authenticated = true,
    this.embedded = false,
    this.setupError,
    this.retrySetup,
  });
  final GoTrueClient? auth;
  final bool authenticated;
  final bool embedded;
  final String? setupError;
  final VoidCallback? retrySetup;
  @override
  ConsumerState<GhareebApp> createState() => _GhareebAppState();
}

class _GhareebAppState extends ConsumerState<GhareebApp> {
  final _back = BackShortcuts();

  @override
  Widget build(BuildContext context) {
    final setupError = widget.setupError;
    final palette = setupError == null
        ? ref.watch(paletteProvider)
        : AppPalette.violet;
    return ProviderScope(
      overrides: [authProvider.overrideWithValue(widget.auth)],
      child: MaterialApp(
        onGenerateTitle: appTitle,
        builder: (ctx, child) {
          final view = _back.wrap(ctx, localizedApp(ctx, child));
          if (widget.embedded ||
              !isGhareebSite(Uri.base) ||
              Uri.base.queryParameters['demo'] != '1') {
            return view;
          }
          return Column(
            children: [
              Material(
                child: SafeArea(
                  bottom: false,
                  child: Center(
                    child: TextButton.icon(
                      onPressed: () => openSite('/'),
                      icon: const Icon(Icons.people_outline),
                      label: Text(ctx.tr('مجتمع غريب')),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: ctx,
                  removeTop: true,
                  child: view,
                ),
              ),
            ],
          );
        },
        navigatorObservers: [_back],
        themeAnimationDuration: Duration.zero,
        debugShowCheckedModeBanner: false,
        themeMode: setupError == null
            ? ref.watch(appearanceProvider)
            : ThemeMode.system,
        theme: ghareebTheme(false, palette: palette),
        darkTheme: ghareebTheme(true, palette: palette),
        supportedLocales: AppLanguage.locales,
        locale:
            (setupError == null
                    ? ref.watch(effectiveLanguageProvider)
                    : automaticLanguage)
                .locale,
        localizationsDelegates: appDelegates,
        home: setupError != null
            ? _Failure(setupError, onRetry: widget.retrySetup)
            : !widget.authenticated
            ? Welcome(login: widget.auth)
            : const _Gate(),
      ),
    );
  }
}

class _Gate extends ConsumerWidget {
  const _Gate();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(communityProvider);
    return state.when(
      error: (error, _) {
        if (error is CommunityError && error.code == 'gh_corrupt') {
          final repository = ref.read(repositoryProvider);
          if (repository is DemoRepository) return DemoRecovery(repository);
        }
        return _Failure(
          errorText(error),
          suspended: error is CommunityError && error.code == 'gh_suspended',
          onRetry: () => ref.invalidate(communityProvider),
        );
      },
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      data: (data) {
        final me = data.me;
        if (me == null) return const Welcome();
        final home = Home(
          key: ValueKey((ref.watch(repositoryProvider), me.id)),
        );
        return data.scenario == null ? home : DayBoundary(child: home);
      },
    );
  }
}

class _Failure extends ConsumerWidget {
  const _Failure(this.message, {this.onRetry, this.suspended = false});
  final bool suspended;
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const GhareebMark(width: 68),
            const SizedBox(height: 20),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 18),
            if (suspended) const AppealEntry(),
            if (onRetry != null)
              FilledButton(
                onPressed: onRetry,
                child: Text(context.tr('إعادة المحاولة')),
              ),
            if (ref.watch(authProvider) != null) const LogoutButton(),
          ],
        ),
      ),
    ),
  );
}

class LogoutButton extends ConsumerWidget {
  const LogoutButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton.icon(
    icon: const Icon(Icons.logout_rounded),
    label: Text(context.tr('تسجيل الخروج')),
    onPressed: () async {
      try {
        await ref.read(authProvider)?.signOut(scope: SignOutScope.local);
      } catch (_) {
        if (context.mounted) {
          notice(context, tr('تعذّر تسجيل الخروج. حاول من جديد.'));
        }
      }
    },
  );
}
