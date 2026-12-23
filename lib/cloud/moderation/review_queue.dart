import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../community/state.dart';
import '../../data/repository.dart';
import '../../l10n/messages.dart';
import '../../navigation/page_actions.dart';
import '../../styles/brand.dart';
import '../../widgets/common/inline_status.dart';
import 'report_dialog.dart' show reportReasonLabel;

enum _Action {
  dismiss('إغلاق البلاغ', 'هيتقفل البلاغ من غير ما يتغيّر ظهور المحتوى.'),
  hide('إخفاء المشاركة', 'المشاركة مش هتظهر للأعضاء بعد تأكيد القرار.'),
  suspend(
    'تعليق الحساب',
    'صاحب الحساب هيفقد الوصول لغريب ومشاركاته هتختفي من المجتمع.',
  );

  const _Action(this._label, this._effect);
  final String _label, _effect;
  String get label => tr(_label);
  String get effect => tr(_effect);

  String confirmationTitle(BuildContext context) =>
      switch (Localizations.localeOf(context).languageCode) {
        'ar' => '$label؟',
        'es' => '¿$label?',
        'fr' => '$label\u202f?',
        'zh' => '$label？',
        _ => '$label?',
      };

  IconData get icon => switch (this) {
    dismiss => Icons.task_alt_rounded,
    hide => Icons.visibility_off_outlined,
    suspend => Icons.person_off_outlined,
  };
}

// Keep a single pending action for the full queue, even when the card scrolls
// out of view. Never re-submit a decision after a failed refresh.
final _pending = NotifierProvider.autoDispose<_Pending, bool>(_Pending.new);

class _Pending extends Notifier<bool> {
  @override
  bool build() => false;

  Future<void> run(Future<void> Function() work) async {
    if (state) throw const CommunityError('gh_busy');
    state = true;
    try {
      await work();
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

class ReviewQueue extends ConsumerWidget {
  const ReviewQueue({super.key});

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      await ref
          .read(_pending.notifier)
          .run(ref.read(communityProvider.notifier).refresh);
    } catch (error) {
      if (context.mounted) notice(context, errorText(error));
    }
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    Json report,
    _Action action,
  ) async {
    final confirmed = await showPageDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.all(16),
        icon: Icon(
          action.icon,
          size: 30,
          color: action == _Action.suspend
              ? Theme.of(dialog).colorScheme.error
              : Theme.of(dialog).colorScheme.primary,
        ),
        title: Text(
          action.confirmationTitle(dialog),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              report['author_name'] as String,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              action.effect,
              style: const TextStyle(height: 1.65, fontSize: 16),
            ),
            const SizedBox(height: 14),
            Text(
              tr('هيتسجّل القرار في سجل المراجعة.'),
              style: TextStyle(
                color: Theme.of(dialog).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actionsOverflowButtonSpacing: 8,
        actions: [
          TextButton(
            onPressed: () => closePage(dialog, false),
            child: Text(tr('إلغاء')),
          ),
          FilledButton(
            key: const ValueKey('review-confirm'),
            style: action == _Action.suspend
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(dialog).colorScheme.error,
                    foregroundColor: Theme.of(dialog).colorScheme.onError,
                  )
                : null,
            onPressed: () => closePage(dialog, true),
            child: Text(action.label),
          ),
        ],
      ),
    );
    if (!context.mounted || confirmed != true) return;
    final current = ref.read(communityProvider).asData?.value;
    if (current == null || !current.moderator) return;
    final id = report['id'] as String;
    if (!current.reports.any((r) => r['id'] == id)) {
      notice(context, tr('البلاغ لم يعد متاحًا للمراجعة.'));
      return;
    }
    try {
      await ref
          .read(_pending.notifier)
          .run(
            () => ref.read(communityProvider.notifier).review(id, action.name),
          );
      if (context.mounted) notice(context, tr('تم تسجيل القرار.'));
    } catch (error) {
      if (!context.mounted) return;
      final stale = error is CommunityError && error.code == 'gh_missing';
      notice(
        context,
        stale ? tr('البلاغ لم يعد متاحًا للمراجعة.') : errorText(error),
      );
      if (stale || (error is CommunityError && error.code == 'gh_forbidden')) {
        ref.invalidate(communityProvider);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(communityProvider);
    final busy = ref.watch(_pending);
    const insets = EdgeInsets.only(top: 18, bottom: 36);
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.hasError) {
      return ListView(
        padding: insets,
        children: [
          InlineStatus(errorText(state.error!), error: true),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => ref.invalidate(communityProvider),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(context.tr('إعادة المحاولة')),
          ),
        ],
      );
    }
    final data = state.requireValue;
    if (!data.moderator) {
      return ListView(
        padding: insets,
        children: [
          InlineStatus(
            context.tr('مراجعة البلاغات متاحة للمشرفين فقط.'),
            icon: Icons.lock_outline_rounded,
          ),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: () => _refresh(context, ref),
      child: ListView.separated(
        padding: insets,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: data.reports.isEmpty ? 2 : data.reports.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (_, index) {
          if (index == 0) {
            return Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('مراجعة البلاغات'),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (busy)
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                IconButton(
                  tooltip: context.tr('تحديث البلاغات'),
                  onPressed: busy ? null : () => _refresh(context, ref),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            );
          }
          if (data.reports.isEmpty) {
            return Paper(
              child: Column(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    color: Theme.of(context).colorScheme.primary,
                    size: 36,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.tr('لا توجد بلاغات بانتظار المراجعة.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            );
          }
          final report = data.reports[index - 1];
          return _ReportCard(
            key: ValueKey(report['id']),
            report: report,
            onDecision: busy
                ? null
                : (action) => _decide(context, ref, report, action),
          );
        },
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({super.key, required this.report, this.onDecision});

  final Json report;
  final ValueChanged<_Action>? onDecision;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final date = DateTime.tryParse(
      report['created_at'] as String? ?? '',
    )?.toLocal();
    final material = MaterialLocalizations.of(context);
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: const Icon(Icons.outlined_flag_rounded),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report['author_name'] as String,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    if (date != null)
                      Text(
                        '${material.formatMediumDate(date)} · ${material.formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            report['body'] as String,
            style: const TextStyle(fontSize: 16, height: 1.65),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('سبب البلاغ'),
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  reportReasonLabel(context, report['reason'] as String),
                  style: const TextStyle(height: 1.6, fontSize: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              for (final action in _Action.values)
                OutlinedButton.icon(
                  icon: Icon(action.icon, size: 19),
                  key: ValueKey('review-${report["id"]}-${action.name}'),
                  style: action == _Action.suspend
                      ? OutlinedButton.styleFrom(foregroundColor: colors.error)
                      : null,
                  onPressed: onDecision == null
                      ? null
                      : () => onDecision!(action),
                  label: Text(action.label),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
