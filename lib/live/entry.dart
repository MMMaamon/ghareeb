import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../privacy/session_mode.dart';
import '../scenarios/scenario.dart';
import '../styles/brand.dart';
import 'download.dart' if (dart.library.js_interop) 'download_web.dart';
import 'page.dart';
import 'session.dart';
import 'wire.dart';

const liveEnabled =
    bool.fromEnvironment('GHAREEB_LIVE', defaultValue: true) &&
    bool.fromEnvironment('GHAREEB_RELAY', defaultValue: true);

typedef WireFactory = PairWire Function();
final wireFactoryProvider = Provider<WireFactory?>((ref) {
  if (!kIsWeb || !liveEnabled) return null;
  final uri = Uri.base;
  return HttpPairWire.supports(uri) ? () => HttpPairWire(uri) : null;
});

WireFactory? _available(WidgetRef ref) {
  if (!liveEnabled ||
      !ref.watch(repositoryProvider).demo ||
      ref.watch(sessionControlsProvider)?.trialOnly != true) {
    return null;
  }
  return ref.watch(wireFactoryProvider);
}

void _play(BuildContext context, LiveSession Function() create) {
  // Allocate exactly one client, even if the launch button fires twice.
  if (!canOpenPage(context)) return;
  final session = create();
  pushPage<void>(context, (_) => LivePage(session: session), private: true);
}

class LiveJoin extends ConsumerWidget {
  const LiveJoin({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final factory = _available(ref);
    if (factory == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FilledButton.tonalIcon(
        key: const ValueKey('live-join'),
        onPressed: () => _play(context, () => LiveSession.guest(factory())),
        icon: const Icon(Icons.wifi_rounded),
        label: Text(
          context.tr('انضم لجولة مباشرة'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class LiveHost extends ConsumerWidget {
  const LiveHost({
    super.key,
    required this.question,
    required this.option,
    this.quick = false,
  });
  final bool quick;
  final Scenario question;
  final String option;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!liveEnabled ||
        !ref.watch(repositoryProvider).demo ||
        (!quick && ref.watch(communityProvider).asData?.value.me == null)) {
      return const SizedBox.shrink();
    }
    final factory = _available(ref);
    if (factory == null) return const LiveHelp();
    return FilledButton.icon(
      key: const ValueKey('live-host'),
      icon: const Icon(Icons.wifi_rounded),
      label: Text(context.tr('العب مباشر')),
      onPressed: () =>
          _play(context, () => LiveSession.host(factory(), question, option)),
    );
  }
}

class LiveHelp extends StatelessWidget {
  const LiveHelp({super.key});

  @override
  Widget build(BuildContext context) => TextButton.icon(
    key: const ValueKey('live-info'),
    onPressed: () => showPageSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const _Guide(),
    ),
    icon: const Icon(Icons.wifi_rounded, size: 20),
    label: Text(context.tr('إزاي ألعب مباشر؟')),
  );
}

class _Guide extends StatelessWidget {
  const _Guide();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    Widget step(String number, String title, String description) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          backgroundColor: c.primaryContainer,
          foregroundColor: c.onPrimaryContainer,
          radius: 17,
          child: Text(number),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(description, style: const TextStyle(height: 1.65)),
            ],
          ),
        ),
      ],
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Text(
              context.tr('جولة على نفس الواي فاي'),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              context.tr(
                'جهازين ورمز واحد. صاحبك يخمّن، وإنت تقرّر لو تحب تكشف اختيارك. من غير حسابات أو إنترنت بعد التنزيل.',
              ),
            ),
            step(
              displayMessages.code == 'ar' ? '١' : '1',
              context.tr('جهّز الكمبيوتر'),
              context.tr(
                'فك ضغط Ghareeb-Local.zip وافتح Pair.command على الماك أو Pair.cmd على ويندوز. هتحتاج Python 3.9 أو أحدث. التفاصيل في Live.html.',
              ),
            ),
            step(
              displayMessages.code == 'ar' ? '٢' : '2',
              context.tr('افتحوا عنوان الجولة'),
              context.tr(
                'افتح العنوان اللي هيظهر على الكمبيوتر. اختار «جولة سريعة»، ثبّت إجابتك، واضغط «العب مباشر». الجلسة دي مؤقتة.',
              ),
            ),
            step(
              displayMessages.code == 'ar' ? '٣' : '3',
              context.tr('شارك الرمز مع صاحبك'),
              context.tr(
                'من «افتح على الموبايل» خلّي صاحبك يمسح رمز QR أو يكتب العنوان. يختار «انضم لجولة مباشرة» ويكتب الست أرقام اللي هتقوله عليها.',
              ),
            ),
            Paper(
              color: c.primaryContainer,
              child: Text(
                context.tr(
                  'الاتصال المحلي غير مشفّر. استخدموا شبكة خاصة موثوقة مع شخص بالغ تعرفه. لو الشبكة عامة، اختاروا تبادل الأكواد يدويًا.',
                ),
                style: TextStyle(color: c.onPrimaryContainer, height: 1.6),
              ),
            ),
            if (packageAvailable)
              FilledButton.icon(
                onPressed: getPackage,
                icon: const Icon(Icons.download_rounded),
                label: Text(context.tr('نزّل حزمة الكمبيوتر')),
              ),
            OutlinedButton(
              key: const ValueKey('live-help-done'),
              onPressed: () => closePage(context),
              child: Text(context.tr('رجوع')),
            ),
          ],
        ),
      ),
    );
  }
}
