import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/messages.dart';
import '../styles/brand.dart';
import '../topics/topics.dart';
import 'actions.dart';
import 'compose.dart';
import 'draft_controls.dart';
import 'drafts.dart';
import 'state.dart';

/// This index deliberately does not render private, unpublished text.
/// Replies can only be resumed when their original discussion is visible.
class MyDrafts extends ConsumerWidget {
  const MyDrafts({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(communityProvider).value;
    if (board?.me == null) return const SizedBox.shrink();
    final drafts = ref.watch(draftsProvider);
    if (drafts.isEmpty) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    return Paper(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        key: const ValueKey('my-drafts'),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(22)),
        ),
        collapsedShape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(22)),
        ),
        tilePadding: const EdgeInsetsDirectional.fromSTEB(20, 6, 14, 6),
        minTileHeight: 54,
        iconColor: c.primary,
        collapsedIconColor: c.onSurfaceVariant,
        leading: Icon(Icons.edit_note_rounded, color: c.primary),
        title: Text(
          context.tr('مسوداتي ({0})', [drafts.length]),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        childrenPadding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 8),
        children: [
          Text(
            context.tr('المسودات على الجهاز ده بس. افتح المسودة عشان تكمّلها.'),
            style: TextStyle(
              color: c.onSurfaceVariant,
              height: 1.6,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),
          const Divider(),
          for (final MapEntry(key: id, value: draft) in drafts.entries)
            _DraftRow(parentId: id, draft: draft),
          const ClearDraftsButton(),
        ],
      ),
    );
  }
}

class _DraftRow extends ConsumerWidget {
  const _DraftRow({required this.parentId, required this.draft});
  final String? parentId;
  final Draft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(communityProvider).value;
    final parent = board?.entries[parentId];
    final hidden =
        parentId != null && (parent == null || parent.parent != null);
    final title = hidden
        ? context.tr('النقاش مش متاح حاليًا')
        : parent?.body.split('\n').first ??
              context.tr('{0} في {1}', [
                draft.kind == 'ask' ? context.tr('سؤال') : context.tr('حكاية'),
                topics[draft.topic]!.label,
              ]);
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 6),
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: hidden
          ? null
          : Text(
              parent == null
                  ? context.tr('كمّل مشاركتك')
                  : context.tr('كمّل ردّك'),
            ),
      trailing: IconButton(
        tooltip: context.tr('حذف المسودة'),
        icon: const Icon(Icons.delete_outline_rounded),
        onPressed: () async {
          if (await confirmDraftDelete(context) && context.mounted) {
            await tryAction(
              context,
              () => ref.read(draftsProvider.notifier).remove(parentId),
            );
          }
        },
      ),
      onTap: hidden
          ? null
          : () async {
              final ok = await compose(context, parent: parent);
              if (ok && context.mounted) {
                notice(
                  context,
                  ref.read(repositoryProvider).demo
                      ? tr('اتحفظت مشاركتك في التجربة المحلية.')
                      : tr('تم نشر مشاركتك.'),
                );
              }
            },
    );
  }
}
