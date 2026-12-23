import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'actions.dart';
import 'drafts.dart';

enum DraftChoice { save, discard }

Future<DraftChoice?> confirmDraftExit(
  BuildContext context, {
  required bool saved,
  required bool canSave,
  bool temporary = false,
}) => showPageDialog<DraftChoice>(
  context: context,
  builder: (ctx) => AlertDialog(
    scrollable: true,
    icon: const Icon(Icons.edit_note_rounded, size: 32),
    iconColor: Theme.of(ctx).colorScheme.primary,
    title: Text(tr('عندك تعديلات مش محفوظة')),
    content: Text(
      [
        if (canSave)
          temporary
              ? tr('المسودة هتتمسح مع نهاية الجلسة المؤقتة.')
              : tr(
                  'المسودة بتفضل على الجهاز ده بس. بلاش تحفظها على جهاز مشترك.',
                ),
        if (saved)
          tr('لو تجاهلت التعديلات هتفضل المسودة القديمة زي ما هي.')
        else
          tr('لو تجاهلت التعديلات هتفقد الكلام اللي كتبته.'),
      ].join('\n'),
    ),
    actions: [
      TextButton(
        onPressed: () => closePage<DraftChoice>(ctx),
        child: Text(tr('كمّل الكتابة')),
      ),
      TextButton(
        onPressed: () => closePage<DraftChoice>(ctx, DraftChoice.discard),
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(ctx).colorScheme.error,
        ),
        child: Text(tr('تجاهل التعديلات')),
      ),
      if (canSave)
        FilledButton(
          key: const ValueKey('confirm-save-draft'),
          onPressed: () => closePage<DraftChoice>(ctx, DraftChoice.save),
          child: Text(tr('حفظ مسودة')),
        ),
    ],
  ),
);

Future<bool> confirmDraftDelete(
  BuildContext context, {
  bool all = false,
}) async =>
    await showPageDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: const Icon(Icons.delete_outline_rounded, size: 32),
        iconColor: Theme.of(ctx).colorScheme.error,
        title: Text(all ? tr('حذف كل المسودات؟') : tr('حذف المسودة؟')),
        content: Text(
          all
              ? tr(
                  'هتمسح مسودات حسابك من الجهاز ده، حتى ردودك غير المنشورة في النقاشات اللي مبقتش متاحة. مشاركاتك المنشورة هتفضل زي ما هي.',
                )
              : tr(
                  'هنمسح المسودة من الجهاز ده وأي تعديلات عليها. مش هتقدر ترجعها.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => closePage<bool>(ctx),
            child: Text(tr('إلغاء')),
          ),
          FilledButton(
            key: const ValueKey('confirm-delete-draft'),
            onPressed: () => closePage<bool>(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            child: Text(tr('حذف')),
          ),
        ],
      ),
    ) ??
    false;

class ClearDraftsButton extends ConsumerWidget {
  const ClearDraftsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(draftsProvider.select((items) => items.length));
    if (count == 0) return const SizedBox.shrink();
    return TextButton.icon(
      icon: const Icon(Icons.delete_outline_rounded),
      label: Text(context.tr('حذف مسوداتي من الجهاز ({0})', [count])),
      onPressed: () async {
        final yes = await confirmDraftDelete(context, all: true);
        if (yes && context.mounted) {
          await tryAction(
            context,
            ref.read(draftsProvider.notifier).clear,
            success: tr('اتمسحت مسوداتك من الجهاز.'),
          );
        }
      },
    );
  }
}
