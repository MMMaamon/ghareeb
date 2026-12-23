import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'actions.dart';
import 'state.dart';

class WithdrawEntryButton extends ConsumerWidget {
  const WithdrawEntryButton({super.key, required this.entry});
  final Entry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(repositoryProvider);
    final owner = ref.watch(communityProvider.select((v) => v.value?.me?.id));
    if (!repository.demo || owner != entry.authorId) {
      return const SizedBox.shrink();
    }
    return IconButton(
      key: ValueKey('withdraw-${entry.id}'),
      tooltip: context.tr('سحب مشاركتي'),
      icon: const Icon(Icons.delete_outline_rounded, size: 21),
      onPressed: () async {
        final confirmed = await showPageDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            scrollable: true,
            title: Text(dialog.tr('سحب مشاركتي؟')),
            content: Text(
              entry.parent == null
                  ? dialog.tr(
                      'هيختفي المنشور وردوده من التجربة دي. مش هتقدر ترجعهم.',
                    )
                  : dialog.tr(
                      'هيختفي ردّك وأي اقتباس منه في النقاش. باقي الردود هتفضل موجودة.',
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => closePage(dialog, false),
                child: Text(dialog.tr('إلغاء')),
              ),
              FilledButton(
                key: const ValueKey('confirm-withdraw'),
                onPressed: () => closePage(dialog, true),
                child: Text(dialog.tr('سحب مشاركتي')),
              ),
            ],
          ),
        );
        if (confirmed != true ||
            !context.mounted ||
            !identical(ref.read(repositoryProvider), repository)) {
          return;
        }
        await tryAction(
          context,
          () => ref.read(communityProvider.notifier).withdraw(entry),
        );
      },
    );
  }
}
