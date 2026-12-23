import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../widgets/common/character_counter.dart';
import '../widgets/common/inline_status.dart';
import 'cards.dart';
import 'repository.dart';
import 'state.dart';

class AppealDialog extends ConsumerStatefulWidget {
  const AppealDialog(this.access, this.item, this.decision, {super.key});
  final AppealAccess access;
  final AppealCase item;
  final AppealDecision? decision;

  @override
  ConsumerState<AppealDialog> createState() => _AppealDialogState();
}

class _AppealDialogState extends ConsumerState<AppealDialog> {
  final _reason = TextEditingController();
  String? _issue;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final decision = widget.decision;
    final reason = _reason.text.trim();
    if (_busy || (decision == null && !validAppealReason(reason))) return;
    if (ref.read(appealAccessProvider) != widget.access) return;
    final current = ref.read(appealListProvider(decision != null));
    if (current.isLoading ||
        current.asData?.value.contains(widget.item) != true) {
      closePage(context, tr('اتغيّرت القائمة. راجع القرار من جديد.'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _issue = null;
    });
    try {
      if (decision == null) {
        await widget.access.client.submit(widget.item.id, reason);
      } else {
        await widget.access.client.decide(widget.item.id, decision);
      }
      if (!mounted) return;
      finishPage(
        context,
        decision == null ? tr('اتسجّل اعتراضك.') : tr('اتسجّل قرار المراجعة.'),
      );
    } catch (error) {
      if (!mounted) return;
      if (decision == null &&
          error is CommunityError &&
          const {'gh_invalid', 'gh_contact', 'gh_abuse'}.contains(error.code)) {
        setState(() {
          _busy = false;
          _issue = appealIssue(error);
        });
        return;
      }
      // If the server may already have committed a request, refresh the
      // list before allowing another action. Never automatically replay it.
      finishPage(context, appealIssue(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(appealAccessProvider) == widget.access;
    final decision = widget.decision;
    final count = _reason.text.trim().runes.length;
    final over = count > appealReasonLimit;
    final instruction = switch (decision) {
      null => context.tr(
        'اشرح ليه شايف إن القرار محتاج مراجعة. عندك فرصة واحدة. تجنّب الأسماء وبيانات التواصل.',
      ),
      AppealDecision.uphold => context.tr(
        'هيفضل الإجراء ساري، وهيظهر لصاحب الاعتراض إن القرار اتأيّد.',
      ),
      AppealDecision.overturn => context.tr(
        'هيلغى الإجراء ده وحده. القيود التانية هتفضل زي ما هي، والمحادثات المقفولة مش هتتفتح تاني.',
      ),
    };
    return PopScope<String>(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.all(12),
        title: Text(decision?.label ?? context.tr('تقديم اعتراض')),
        content: !active
            ? Text(context.tr('تغيّر الوصول. ارجع للصفحة السابقة.'))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.item.label,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(instruction),
                  if (decision == null) ...[
                    const SizedBox(height: 16),
                    TextField(
                      key: const ValueKey('appeal-reason'),
                      controller: _reason,
                      enabled: !_busy,
                      minLines: 2,
                      maxLines: 5,
                      maxLength: appealReasonLimit,
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (_) => setState(() => _issue = null),
                      decoration: InputDecoration(
                        labelText: context.tr('سبب الاعتراض'),
                        counter: CharacterCounter(count, appealReasonLimit),
                        errorText: over
                            ? context.tr('الحد الأقصى ٢٨٠ حرف.')
                            : null,
                        errorMaxLines: 2,
                      ),
                    ),
                    if (_issue != null) InlineStatus(_issue!, error: true),
                  ],
                ],
              ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => closePage(context),
            child: Text(context.tr('رجوع')),
          ),
          if (active)
            FilledButton(
              key: const ValueKey('appeal-confirm'),
              onPressed: _busy || (decision == null && (over || count == 0))
                  ? null
                  : _confirm,
              child: Text(
                _busy
                    ? context.tr('لحظة…')
                    : decision == null
                    ? context.tr('إرسال الاعتراض')
                    : context.tr('تأكيد القرار'),
              ),
            ),
        ],
      ),
    );
  }
}
