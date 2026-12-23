import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';
import '../widgets/common/inline_status.dart';
import 'cards.dart';
import 'dialog.dart';
import 'repository.dart';
import 'state.dart';

/// Available on the profile and the suspended-account screen only when
/// preflight confirmed that the isolated pilot installed the appeals RPCs.
class AppealEntry extends ConsumerWidget {
  const AppealEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(appealAccessProvider);
    if (access == null) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final review in [false, if (access.moderator) true])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: OutlinedButton.icon(
              key: ValueKey(review ? 'open-appeal-queue' : 'my-appeals'),
              onPressed: () =>
                  pushPage<void>(context, (_) => _AppealPage(access, review)),
              icon: Icon(review ? Icons.fact_check_outlined : Icons.balance),
              label: Text(_title(review), textAlign: TextAlign.center),
            ),
          ),
      ],
    );
  }
}

String _title(bool review) =>
    review ? tr('مراجعة الاعتراضات') : tr('قرارات تخصّني');

class _AppealPage extends ConsumerWidget {
  const _AppealPage(this.access, this.review);
  final AppealAccess access;
  final bool review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(appealAccessProvider) == access;
    final provider = appealListProvider(review);
    final items = active ? ref.watch(provider) : null;
    void reload() => ref.invalidate(provider);

    Future<void> open(AppealCase item, [AppealDecision? decision]) async {
      if (ref.read(appealAccessProvider) != access) return;
      final outcome = await showPageDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AppealDialog(access, item, decision),
      );
      if (outcome == null ||
          !context.mounted ||
          ref.read(appealAccessProvider) != access) {
        return;
      }
      reload();
      notice(context, outcome);
    }

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(_title(review))),
        actions: [
          if (active)
            IconButton(
              tooltip: context.tr('تحديث القرارات'),
              onPressed: items!.isLoading ? null : reload,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: items == null
                ? InlineStatus(context.tr('تغيّر الوصول. ارجع للصفحة السابقة.'))
                : items.when(
                    skipLoadingOnRefresh: false,
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, _) => SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          InlineStatus(appealIssue(error), error: true),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: reload,
                            child: Text(context.tr('إعادة المحاولة')),
                          ),
                        ],
                      ),
                    ),
                    data: (rows) => ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: rows.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (_, i) {
                        if (i == 0) {
                          return InlineStatus(
                            review
                                ? rows.isEmpty
                                      ? context.tr(
                                          'مفيش اعتراضات متاحة لك حاليًا.',
                                        )
                                      : context.tr(
                                          'أقدم ٥٠ طلب متاح ليك. راجع المحتوى وسبب الاعتراض قبل تأكيد قرارك.',
                                        )
                                : rows.isEmpty
                                ? context.tr('مفيش قرارات مسجّلة ليك هنا.')
                                : context.tr(
                                    'آخر ٥٠ قرار. تقدر تعترض مرة واحدة على كل قرار. مشرف مختلف هيراجع طلبك.',
                                  ),
                            announce: false,
                          );
                        }
                        final item = rows[i - 1];
                        return AppealCard(
                          item: item,
                          review: review,
                          onAction: (decision) => open(item, decision),
                        );
                      },
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
