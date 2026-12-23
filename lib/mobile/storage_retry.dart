import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/detection.dart';
import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../styles/brand.dart';
import '../styles/ghareeb_theme.dart';

/// This screen lives outside account scopes. Use the system locale and theme
/// until stored preferences are safe to read.
class StorageRetry extends StatefulWidget {
  const StorageRetry({
    super.key,
    required this.openStores,
    required this.launch,
    this.trial,
  });

  final Future<bool> Function() openStores;
  final Future<Widget> Function() launch;
  final Widget? trial;

  @override
  State<StorageRetry> createState() => _StorageRetryState();
}

class _StorageRetryState extends State<StorageRetry> {
  bool _busy = false;
  Widget? _app;

  Future<void> _retry() async {
    if (_busy) return;
    setState(() => _busy = true);
    final ready = await widget.openStores();
    if (!mounted) return;
    if (!ready) {
      setState(() => _busy = false);
      return;
    }
    final app = await widget.launch();
    if (mounted) setState(() => _app = app);
  }

  @override
  Widget build(BuildContext context) =>
      _app ??
      MaterialApp(
        onGenerateTitle: appTitle,
        debugShowCheckedModeBanner: false,
        locale: automaticLanguage.locale,
        supportedLocales: AppLanguage.locales,
        localizationsDelegates: appDelegates,
        builder: localizedApp,
        theme: ghareebTheme(false),
        darkTheme: ghareebTheme(true),
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: _StorageMessage(
                    onRetry: _busy ? null : _retry,
                    onTrial: _busy || widget.trial == null
                        ? null
                        : () => setState(() => _app = widget.trial),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _StorageMessage extends StatelessWidget {
  const _StorageMessage({required this.onRetry, required this.onTrial});
  final VoidCallback? onTrial;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const GhareebMark(width: 106),
        const SizedBox(height: 28),
        Text(
          context.tr('تعذّر فتح ملفات التطبيق'),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          context.tr('تأكّد من توفّر مساحة على جهازك، ثم أعد المحاولة.'),
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: onRetry,
          child: onRetry == null
              ? SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: context.tr('جارٍ فتح الملفات'),
                  ),
                )
              : Text(context.tr('إعادة المحاولة'), textAlign: TextAlign.center),
        ),
        if (onTrial != null)
          TextButton(
            key: const ValueKey('storage-trial'),
            onPressed: onTrial,
            child: Text(context.tr('تجربة من غير حفظ')),
          ),
      ],
    );
  }
}
