import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../community/state.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../identity/avatar.dart';
import '../../l10n/messages.dart';
import '../../navigation/page_actions.dart';
import '../../scenarios/catalog.dart';
import '../../scenarios/scenario.dart';
import '../../widgets/common/character_counter.dart';
import '../../widgets/common/inline_status.dart';

enum _Result { sent, local, duplicate }

Future<void> showPostReport(BuildContext context, Entry post, Member author) =>
    _reportDialog(
      context,
      author,
      id: post.id,
      body: post.body,
      title: post.parent == null ? tr('إبلاغ عن المنشور') : tr('إبلاغ عن الرد'),
    );

Future<void> showScenarioReport(
  BuildContext context,
  ScenarioAnswer answer,
  Member author,
) {
  final label = scenarioForAnswer(answer).options[answer.optionId]!;
  return _reportDialog(
    context,
    author,
    id: answer.id,
    body: [label, if (answer.note.isNotEmpty) answer.note].join(' · '),
    title: tr('إبلاغ عن إجابة'),
    scenario: true,
  );
}

Future<void> _reportDialog(
  BuildContext context,
  Member author, {
  required String id,
  required String body,
  required String title,
  bool scenario = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final result = await showPageDialog<_Result>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ReportDialog(id, author, body, title, scenario),
  );
  if (!messenger.mounted || result == null) return;
  final message = switch (result) {
    _Result.local => tr('اتسجّل البلاغ على جهازك بس في النسخة التجريبية.'),
    _Result.sent => tr('وصل البلاغ لفريق الإشراف.'),
    _Result.duplicate => tr('سجّلنا البلاغ ده قبل كده.'),
  };
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

// The first line of a stored report is a canonical reason. Keep the same
// values across locales so existing reports and the server limit still match.
const _reasons = {
  'abuse': 'إساءة أو تنمّر',
  'pii': 'كشف هوية أو بيانات شخصية',
  'minor': 'اشتباه بوجود قاصر',
  'spam': 'إزعاج أو محتوى متكرر',
  'misleading': 'معلومات مضللة',
  'other': 'سبب آخر',
};

const messageReportReasons = [
  'إساءة أو تنمّر',
  'كشف بيانات شخصية',
  'اشتباه بوجود قاصر',
  'إزعاج أو خداع',
  'سبب آخر',
];

/// Only translate recognized categories, preserving the reporter's own words.
String reportReasonLabel(BuildContext context, String raw) {
  final end = raw.indexOf('\n');
  final reason = end == -1 ? raw : raw.substring(0, end);
  if (!_reasons.containsValue(reason) &&
      !messageReportReasons.contains(reason)) {
    return raw;
  }
  return raw.replaceRange(0, reason.length, context.tr(reason));
}

const _limit = 200;

class _ReportDialog extends ConsumerStatefulWidget {
  const _ReportDialog(
    this.id,
    this.author,
    this.body,
    this.title,
    this.scenario,
  );
  final String id, body, title;
  final bool scenario;
  final Member author;

  @override
  ConsumerState<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends ConsumerState<_ReportDialog> {
  final _note = TextEditingController();
  String? _reason;
  String? _issue;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  // Postgres char_length counts code points, including the separator.
  String get _report => [
    if (_reason != null) _reasons[_reason]!,
    if (_note.text.trim().isNotEmpty) _note.text.trim(),
  ].join('\n');

  Future<void> _send() async {
    if (_busy || _reason == null || _report.runes.length > _limit) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _issue = null;
    });
    final demo = ref.read(repositoryProvider).demo;
    try {
      final controller = ref.read(communityProvider.notifier);
      if (widget.scenario) {
        await controller.reportScenario(widget.id, _report);
      } else {
        await controller.report(widget.id, _report);
      }
      if (mounted) finishPage(context, demo ? _Result.local : _Result.sent);
    } catch (error) {
      if (!mounted) return;
      if (error is CommunityError && error.code == 'gh_duplicate') {
        finishPage(context, _Result.duplicate);
        return;
      }
      setState(() {
        _busy = false;
        _issue = error is CommunityError && error.code == 'gh_limit'
            ? tr('وصلت لحدّ البلاغات خلال آخر ٢٤ ساعة. حاول لاحقًا.')
            : errorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final demo = ref.watch(repositoryProvider).demo;
    return PopScope<_Result>(
      canPop: !_busy,
      child: Dialog(
        insetPadding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 488),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 380 ? 16 : 22,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.outlined_flag_rounded,
                    color: colors.primary,
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        widget.title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('إغلاق البلاغ'),
                    icon: Icon(
                      Icons.close_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                    onPressed: _busy ? null : () => closePage(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PersonaAvatar(index: widget.author.avatar, size: 38),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.author.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.tr('ما سبب البلاغ؟'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              RadioGroup<String>(
                groupValue: _reason,
                onChanged: (value) {
                  if (!_busy) setState(() => _reason = value);
                },
                child: Column(
                  children: [
                    for (final reason in _reasons.entries)
                      RadioListTile<String>(
                        key: ValueKey('report-${reason.key}'),
                        value: reason.key,
                        title: Text(
                          context.tr(reason.value),
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.6,
                            fontWeight: _reason == reason.key
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: _reason == reason.key
                                ? colors.onPrimaryContainer
                                : colors.onSurface,
                          ),
                        ),
                        controlAffinity: ListTileControlAffinity.trailing,
                        enabled: !_busy,
                        selected: _reason == reason.key,
                        selectedTileColor: colors.primaryContainer,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsetsDirectional.only(
                          start: 10,
                          end: 0,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    demo ? Icons.devices_outlined : Icons.lock_outline_rounded,
                    color: colors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      demo
                          ? context.tr(
                              'البلاغ التجريبي بيتسجّل على جهازك بس. تجنّب كتابة أي بيانات شخصية.',
                            )
                          : context.tr(
                              'فريق الإشراف بس هيشوف البلاغ. تجنّب كتابة أي بيانات شخصية.',
                            ),
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        height: 1.55,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder(
                valueListenable: _note,
                builder: (context, _, _) {
                  final length = _report.runes.length;
                  final over = length > _limit;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const ValueKey('report-note'),
                        controller: _note,
                        enabled: !_busy,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: _limit,
                        scrollPadding: const EdgeInsets.only(bottom: 100),
                        onTapOutside: (_) => FocusScope.of(context).unfocus(),
                        decoration: InputDecoration(
                          labelText: context.tr('تفاصيل إضافية (اختياري)'),
                          alignLabelWithHint: true,
                          counter: CharacterCounter(length, _limit),
                          errorText: over
                              ? context.tr(
                                  'السبب والتفاصيل معًا بحد أقصى ٢٠٠ حرف.',
                                )
                              : null,
                          errorMaxLines: 3,
                        ),
                      ),
                      if (_issue != null) InlineStatus(_issue!, error: true),
                      const SizedBox(height: 12),
                      OverflowBar(
                        spacing: 10,
                        overflowSpacing: 8,
                        alignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: _busy ? null : () => closePage(context),
                            child: Text(context.tr('إلغاء')),
                          ),
                          FilledButton(
                            key: const ValueKey('report-submit'),
                            onPressed: _busy || _reason == null || over
                                ? null
                                : _send,
                            child: Text(
                              _busy
                                  ? context.tr('لحظة…')
                                  : demo
                                  ? context.tr('تسجيل البلاغ')
                                  : context.tr('إرسال البلاغ'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
