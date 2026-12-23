import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import 'online.dart';

/// The reader can correct a guessed source without opening a new page.
/// Consent for a typed text never grants permission for the rest of a feed.
class OnlineOffer extends StatefulWidget {
  const OnlineOffer({
    super.key,
    required this.source,
    required this.target,
    required this.submit,
    required this.dismiss,
    required this.error,
    required this.allowSession,
  });

  final AppLanguage? source;
  final AppLanguage target;
  final void Function(AppLanguage source, bool session) submit;
  final VoidCallback dismiss;
  final OnlineResult? error;
  final bool allowSession;

  @override
  State<OnlineOffer> createState() => _OnlineOfferState();
}

class _OnlineOfferState extends State<OnlineOffer> {
  AppLanguage? _chosen;
  bool _session = false;

  @override
  void didUpdateWidget(OnlineOffer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target != widget.target ||
        oldWidget.source != widget.source) {
      _chosen = null;
      _session = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final source = _chosen ?? widget.source;
    final known = source != null && source != widget.target;
    final error = widget.error;
    final detail = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
      fontSize: 13,
      height: 1.55,
    );
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.translate_rounded, color: colors.primary, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('الترجمة عبر الإنترنت'),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: context.tr('إغلاق الترجمة'),
                  icon: const Icon(Icons.close_rounded, size: 19),
                  onPressed: widget.dismiss,
                ),
              ],
            ),
            if (error != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  error.limited
                      ? context.tr('وصلنا للحد المؤقت للترجمة. جرّب لاحقًا.')
                      : context.tr(
                          'تعذّر الاتصال بخدمة الترجمة. جرّب مرة تانية.',
                        ),
                  style: detail?.copyWith(color: colors.error),
                ),
              ),
            Text(
              context.tr(
                'هيرسل متصفحك النص مباشرة إلى MyMemory. الخدمة بتشوف عنوان IP وممكن تحتفظ بالنص. تجنّب النصوص الحساسة.',
              ),
              style: detail,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<AppLanguage>(
              key: const ValueKey('online-source'),
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.tr('لغة النص'),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              initialValue: known ? source : null,
              hint: Text(context.tr('اختار لغة النص')),
              items: [
                for (final language in AppLanguage.values)
                  if (language != widget.target)
                    DropdownMenuItem(
                      value: language,
                      child: Text(language.nativeName),
                    ),
              ],
              onChanged: (value) => setState(() => _chosen = value),
            ),
            if (widget.allowSession)
              CheckboxListTile(
                key: const ValueKey('online-session'),
                value: _session,
                onChanged: (value) => setState(() => _session = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(context.tr('السماح لهذه الجلسة')),
                subtitle: Text(context.tr('عند الضغط على «عرض الترجمة» فقط')),
              )
            else
              const SizedBox(height: 10),
            FilledButton(
              key: const ValueKey('online-submit'),
              onPressed: known
                  ? () => widget.submit(source, widget.allowSession && _session)
                  : null,
              child: Text(
                _session && widget.allowSession
                    ? context.tr('ترجمة إلى {0}', [widget.target.nativeName])
                    : context.tr('ترجمة مرة واحدة'),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
