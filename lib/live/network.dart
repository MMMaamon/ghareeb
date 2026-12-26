import 'dart:ui' as ui75 show ImageByteFormat;
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:qr/qr.dart' as qr75;
import 'image75_stub.dart' if (dart.library.js_interop) 'image75_web.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kReleaseMode, mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../community/state.dart' show localStoreProvider;
import '../local/client.dart';
import '../local/example_readings.dart';
import '../local/world.dart';
import '../local/tab_stub.dart'
    if (dart.library.js_interop) '../local/tab_web.dart';
import '../privacy/demo_boundary.dart';
import '../privacy/trial_store.dart';
import '../community/reading_body.dart' show InlineReader;
import '../community/encounters.dart';
import '../community/circle.dart';
import '../community/role_pairs.dart';
import '../community/people69.dart';
import '../community/home74.dart';
import '../community/evidence74.dart';
import '../community/opinions.dart';
import '../data/effect_story.dart';
import '../data/check_in.dart';
import '../data/ground.dart';
import '../data/heard.dart';
import '../data/highlight.dart';
import '../data/passage.dart';
import '../data/first_move.dart';
import '../data/models.dart';
import '../data/outcome.dart';
import '../data/post_intent.dart';
import '../data/practice.dart';
import '../data/reply_style.dart';
import '../data/repository.dart';
import '../data/text_policy.dart' show screenDemoText;
import '../data/understanding.dart';
import '../data/voice.dart';
import '../identity/avatar.dart';
import '../identity/expression.dart';
import '../identity/fog.dart';
import '../identity/character_line.dart';
import '../identity/character_scene.dart';
import '../identity/display_alias.dart';
import '../identity/look.dart';
import '../identity/welcome.dart' show WelcomeFrame;
import '../impact/impact.dart';
import '../l10n/app_localizations.dart';
import '../l10n/language.dart';
import '../l10n/language_controller.dart';
import '../l10n/language_picker.dart';
import '../l10n/messages.dart';
import '../navigation/back_shortcuts.dart';
import '../navigation/page_actions.dart';
import '../scenarios/catalog.dart';
import '../scenarios/poll_tally.dart';
import '../community/actions.dart' show tryAction;
import '../styles/appearance.dart';
import '../styles/brand.dart';
import '../styles/ghareeb_theme.dart';
import '../styles/palette.dart';
import '../topics/topics.dart';
import '../translation/text_panel.dart' show contentDirection;
import 'keep_stub.dart' if (dart.library.js_interop) 'keep_web.dart';
import 'nav_stub.dart' if (dart.library.js_interop) 'nav_web.dart';

import 'vault_stub.dart' if (dart.library.js_interop) 'vault_web.dart';
import 'send_stub.dart' if (dart.library.js_interop) 'send_web.dart';
import 'file_stub.dart' if (dart.library.js_interop) 'file_web.dart';
import 'version86.dart';
import 'site_mode.dart';

part 'translated_text.dart';
part 'social_state.dart';
part 'pulse72.dart';
part 'manage72.dart';
part 'help75.dart';
part 'reported84.dart';
part 'look85.dart';
part 'exit75.dart';
part 'intro75.dart';
part 'share75.dart';
part 'simple81.dart';
part 'portrait75.dart';
part 'conversation78.dart';
part 'expressions79.dart';
part 'launch75.dart';
part 'push73.dart';
part 'group73.dart';
part 'bridge70.dart';
part 'perspectives71.dart';
part 'watch71.dart';
part 'portrait71.dart';
part 'place71.dart';
part 'post71.dart';
part 'feed71.dart';
part 'alerts70.dart';
part 'portrait70.dart';
part 'post70.dart';
part 'feed70.dart';
part 'feed69.dart';
part 'people69.dart';
part 'home74.dart';
part 'evidence74.dart';
part 'retention74.dart';
part 'dual69.dart';
part 'welcome69.dart';
part 'talk90.dart';
part 'people91.dart';
part 'history92.dart';
part 'voices93.dart';
part 'first90.dart';
part 'place69.dart';
part 'portrait69.dart';
part 'post69.dart';
part 'safety69.dart';
part 'portrait67.dart';
part 'portrait68.dart';
part 'branch68.dart';
part 'inline68.dart';
part 'roles68.dart';
part 'continue68.dart';
part 'safety67.dart';
part 'ties67.dart';
part 'discover67.dart';
part 'interaction67.dart';
part 'daily67.dart';
part 'shell67.dart';
part 'navigation94.dart';
part 'shelf94.dart';
part 'playground.dart';
part 'vault.dart';
part 'recovery.dart';
part 'account.dart';
part 'login.dart';
part 'exchanges.dart';
part 'outcomes.dart';
part 'bridges.dart';
part 'dialogues.dart';
part 'understanding.dart';
part 'understanding_writer.dart';
part 'effect_stories.dart';
part 'effect_writer.dart';
part 'check_ins.dart';
part 'care_writer.dart';
part 'care_cards.dart';
part 'care_hub.dart';
part 'first82.dart';
part 'ground.dart';
part 'heard.dart';
part 'circle_index.dart';
part 'opinions.dart';
part 'opinion_hub.dart';
part 'owner83.dart';
part 'opinion_round.dart';
part 'circle.dart';
part 'circle_discovery.dart';
part 'circle_feed.dart';
part 'heard_hub.dart';
part 'heard_writer.dart';
part 'highlights.dart';
part 'passages.dart';
part 'voice_rounds.dart';
part 'voice_hub.dart';
part 'voice_writer.dart';
part 'passage_picker.dart';
part 'pick_manager.dart';
part 'pick_writer.dart';
part 'story_reader.dart';
part 'story_interactions.dart';
part 'ground_writer.dart';
part 'ground_cards.dart';
part 'moves.dart';
part 'practice.dart';
part 'practice_writer.dart';
part 'practice_picker.dart';
part 'move_cards.dart';
part 'quick_replies.dart';
part 'social_home.dart';
part 'social_actions.dart';
part 'thanks.dart';
part 'profile.dart';
part 'thread.dart';
part 'composer.dart';
part 'chat.dart';
part 'care_offer.dart';
part 'design86.dart';
part 'ready86.dart';
part 'groups87.dart';
part 'room87.dart';
part 'watch87.dart';
part 'meet88.dart';
part 'met88.dart';
part 'mirror89.dart';

class LiveNetwork extends ConsumerStatefulWidget {
  const LiveNetwork({super.key});
  @override
  ConsumerState<LiveNetwork> createState() => _NetworkState();
}

class _NetworkState extends ConsumerState<LiveNetwork> {
  late final AppLifecycleListener lifecycle;
  final _back = BackShortcuts();
  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(
      onStateChange: (value) {
        if (!mounted) return;
        ref
            .read(liveProvider.notifier)
            .active(value == AppLifecycleState.resumed);
      },
    );
  }

  @override
  void dispose() {
    lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = ref.watch(liveProvider.select((s) => s.recoveryCode));
    final key = ref.watch(
      liveProvider.select(
        (s) => (s.signedIn, s.me?.id, s.recoveryCode != null),
      ),
    );
    // Dispose the entire old navigation tree (including editors) on sign out
    // or if a refresh discovers another account in this browser.
    return MaterialApp(
      key: ValueKey(key),
      onGenerateTitle: appTitle,
      builder: (ctx, child) => _CareOffer(
        offer: ref.read(liveProvider.notifier).careOffer,
        child: _back.wrap(ctx, localizedApp(ctx, child)),
      ),
      navigatorObservers: [_back],
      themeMode: ref.watch(appearanceProvider),
      theme: ghareebTheme(false, palette: ref.watch(paletteProvider)),
      darkTheme: ghareebTheme(true, palette: ref.watch(paletteProvider)),
      themeAnimationDuration: Duration.zero,
      debugShowCheckedModeBanner: false,
      supportedLocales: AppLanguage.locales,
      locale: ref.watch(effectiveLanguageProvider).locale,
      localizationsDelegates: appDelegates,
      home: _LocalHome(
        code != null
            ? RecoveryCard(
                code: code,
                onDone: ref.read(liveProvider.notifier).confirmRecovery,
              )
            : key.$2 == null
            ? const _WelcomeNetwork()
            : const _SocialHome(),
      ),
    );
  }
}

class _WelcomeNetwork extends ConsumerStatefulWidget {
  const _WelcomeNetwork();
  @override
  ConsumerState<_WelcomeNetwork> createState() => _WelcomeNetworkState();
}

class _WelcomeNetworkState extends ConsumerState<_WelcomeNetwork> {
  int avatar = 0;
  bool adult = false;
  late final ValueNotifier<int> _played;

  @override
  void initState() {
    super.initState();
    _played = ref.read(_pending75).done..addListener(_again);
  }

  void _again() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _played.removeListener(_again);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final c = Theme.of(context).colorScheme;
    // The form already asked. Do not flash the older page in between.
    final joining = ref.read(liveProvider.notifier)._joining;
    final signed = s.signedIn && !joining;
    final primary = TextStyle(
      fontSize: 16,
      height: 1.6,
      color: c.onSurfaceVariant,
    );
    final pending = ref.watch(_pending75);
    return WelcomeFrame(
      demo: false,
      // A friend's question is the one to answer, not the sample above it.
      question:
          pending.scenario == null &&
          pending.meet == null &&
          pending.played == null,
      taste: ref.watch(_playground) == null ? const _Shape90() : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Preview75(),
          if (signed) ...[
            Text(
              context.tr('اختار رسمة غريب'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 25,
                height: 1.55,
                color: c.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _community72(ref)
                  ? context.tr('لقبك ثابت حتى لو غيّرت الرسمة.')
                  : context.tr('لقبك المرقّم ورسمتك ثابتين. ردودك بتحكي عنك.'),
              style: primary,
            ),

            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, box) {
                final size = (box.maxWidth / 4 - 9).clamp(46.0, 74.0);
                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 4 * (size + 3) + 18),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        for (int i = 0; i < neutralAliases.length; i++)
                          Semantics(
                            button: true,
                            selected: avatar == i,
                            label: context.tr(neutralAliases[i]),
                            enabled: !s.busy,
                            onTap: s.busy
                                ? null
                                : () => setState(() => avatar = i),
                            excludeSemantics: true,
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              key: ValueKey('live-avatar-$i'),
                              onTap: s.busy
                                  ? null
                                  : () => setState(() => avatar = i),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: avatar == i
                                        ? c.primary
                                        : Colors.transparent,
                                    width: 2.4,
                                  ),
                                ),
                                child: Stack(
                                  children: [
                                    PersonaAvatar(index: i, size: size - 8),
                                    if (avatar == i)
                                      PositionedDirectional(
                                        bottom: 0,
                                        end: 0,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: c.surface,
                                          ),
                                          child: Icon(
                                            Icons.check_circle,
                                            size: 21,
                                            color: c.primary,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            CharacterLine(index: avatar, showAlias: true),
            const SizedBox(height: 12),
          ],
          if (signed)
            TextButton(
              key: const ValueKey('welcome75-rules'),
              onPressed: () => _openRules75(context),
              child: Text(context.tr('الخصوصية وقواعد غريب')),
            ),
          if (signed)
            CheckboxListTile(
              key: const ValueKey('live-adult'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: adult,
              onChanged: s.busy
                  ? null
                  : (v) => setState(() => adult = v == true),
              title: Text(
                context.tr('عمري ١٨ سنة أو أكتر، وهحافظ على خصوصية الناس.'),
              ),
            ),
          const SizedBox(height: 16),
          if (s.offline) ...[
            Text(
              _liveError(s.error),
              style: TextStyle(color: c.error, fontSize: 16),
            ),
            OutlinedButton(
              onPressed: () => ref.read(liveProvider.notifier).refresh(),
              child: Text(context.tr('إعادة المحاولة')),
            ),
          ] else if (!s.loaded || joining)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(),
              ),
            )
          else if (!signed)
            const _GhareebLogin()
          else
            FilledButton(
              key: const ValueKey('live-join'),
              onPressed: s.busy || !adult
                  ? null
                  : () => _act(context, ref, 'join', {
                      'avatar': avatar,
                      'adult': adult,
                    }),
              child: Text(
                s.busy
                    ? context.tr('لحظة واحدة…')
                    : context.tr('انضم لمجتمع غريب'),
              ),
            ),
          const SizedBox(height: 6),
          if (ref.watch(_playground) != null)
            Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                context.tr(
                  'حسابات التجربة بتشتغل في التبويب ده بس. استخدم كلمة سر جديدة.',
                ),
                style: primary,
              ),
            )
          else
            TextButton(
              key: const ValueKey('live-demo'),
              onPressed: () => openSite('/?demo=1'),
              child: Text(context.tr('مجتمع تجريبي بشخصيات خيالية')),
            ),
          if (signed)
            TextButton(
              onPressed: s.busy ? null : ref.read(liveProvider.notifier).logout,
              child: Text(context.tr('تسجيل الخروج')),
            ),
        ],
      ),
    );
  }
}
