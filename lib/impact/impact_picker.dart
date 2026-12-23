import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/actions.dart';
import '../community/state.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'impact.dart';
import '../identity/expression.dart';

/// Dismissing the sheet returns null. An explicit removal returns (kind: null).
typedef _Selection = ({ImpactKind? kind});

// A content ID may be reused by another repository, member or discussion.
// Keep only the identities needed to authorize the open sheet, never the text.
typedef _Recipient = ({String owner, String author, String? contextId});

_Recipient? _recipient(Community? board, ContentRef target, bool demo) {
  final owner = board?.me?.id;
  if (board == null || owner == null || (!demo && board.scenario == null)) {
    return null;
  }
  if (target.type == ContentType.scenario) {
    final day = board.scenario;
    if (day == null || day.mine == null) return null;
    for (final answer in day.others) {
      if (answer.id == target.id &&
          answer.dayId == day.dayId &&
          (answer.scenarioId == null || answer.scenarioId == day.scenario.id) &&
          answer.authorId != owner &&
          board.members.containsKey(answer.authorId)) {
        return (
          owner: owner,
          author: answer.authorId,
          contextId: day.scenario.id,
        );
      }
    }
    return null;
  }
  final entry = board.entries[target.id];
  if (entry == null ||
      entry.authorId == owner ||
      !board.members.containsKey(entry.authorId) ||
      (entry.parent == null) != (target.type == ContentType.post) ||
      (entry.parent != null && !board.entries.containsKey(entry.parent))) {
    return null;
  }
  return (owner: owner, author: entry.authorId, contextId: entry.parent);
}

final class _SheetAccess {
  _SheetAccess(this.repository, this.target, this.recipient);

  final CommunityRepository repository;
  final ContentRef target;
  final _Recipient recipient;
  bool _revoked = false;

  // A blocked then unblocked author requires a fresh tap, even if both
  // updates arrive before the sheet's next frame.
  bool check(CommunityRepository source, AsyncValue<Community> state) {
    if (!identical(repository, source) ||
        state.isLoading ||
        _recipient(state.asData?.value, target, source.demo) != recipient) {
      _revoked = true;
    }
    return !_revoked;
  }

  bool canWrite(WidgetRef ref) =>
      check(ref.read(repositoryProvider), ref.read(communityProvider));
}

class ImpactPicker extends ConsumerWidget {
  const ImpactPicker({super.key, required this.target, this.compact = false});
  final bool compact;
  final ContentRef target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(repositoryProvider);
    final state = ref.watch(communityProvider);
    final board = state.asData?.value;
    final recipient = _recipient(board, target, repository.demo);
    if (board == null || state.isLoading || recipient == null) {
      return const SizedBox.shrink();
    }
    final current = board.myImpacts[target.key];
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: current != null,
      hint: current == null
          ? context.tr('اختار معنى واحد')
          : context.tr('تغيير أو إلغاء التقدير'),
      child: TextButton.icon(
        key: ValueKey('impact-${target.key}'),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8),
          backgroundColor: current != null && compact
              ? colors.primaryContainer
              : null,
          foregroundColor: current == null
              ? colors.onSurfaceVariant
              : colors.primary,
        ),
        icon: ExpressionFace(
          current?.expression ?? Expression.wave,
          size: compact ? 29 : 34,
          active: current != null,
        ),
        label: Text(
          current?.label ??
              (compact ? context.tr('أثّر فيّ') : context.tr('كلامك أثّر فيّ')),
          semanticsLabel: current?.label ?? context.tr('كلامك أثّر فيّ'),
        ),
        onPressed: () async {
          final access = _SheetAccess(repository, target, recipient);
          if (!context.mounted || !access.canWrite(ref)) return;
          final result = await showPageSheet<_Selection>(
            context: context,
            constraints: const BoxConstraints(maxWidth: 460),
            builder: (_) => _ImpactSheet(access),
          );
          if (!context.mounted || result == null || !access.canWrite(ref)) {
            return;
          }
          // Show only persisted choices. Errors leave the previous label intact.
          await tryAction(
            context,
            () => ref
                .read(communityProvider.notifier)
                .setImpact(target, result.kind),
          );
        },
      ),
    );
  }
}

class _ImpactSheet extends ConsumerWidget {
  const _ImpactSheet(this.access);
  final _SheetAccess access;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(repositoryProvider);
    final state = ref.watch(communityProvider);
    ref.listen(communityProvider, (_, next) => access.check(repository, next));
    ref.listen(repositoryProvider, (_, next) => access.check(next, state));
    final allowed = access.check(repository, state);
    final current = allowed
        ? state.requireValue.myImpacts[access.target.key]
        : null;
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      context.tr('الكلام ده أثّر فيك إزاي؟'),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.tr('إغلاق'),
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => closePage(context),
                ),
              ],
            ),
            if (!allowed)
              Text(context.tr('المشاركة لم تعد متاحة.'))
            else ...[
              Text(
                repository.demo
                    ? context.tr(
                        'اختار معنى واحد. اختيارك محفوظ على جهازك بس، وتقدر تغيّره أو تلغيه.',
                      )
                    : context.tr(
                        'اختار معنى واحد. اسمك مش هيظهر، وتقدر تغيّر اختيارك أو تلغيه.',
                      ),
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  height: 1.65,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 12),
              for (final kind in ImpactKind.values)
                Semantics(
                  selected: current == kind,
                  child: TextButton(
                    key: ValueKey('impact-choice-${kind.name}'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 58),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      backgroundColor: current == kind
                          ? colors.primaryContainer
                          : null,
                    ),
                    onPressed: () =>
                        closePage<_Selection>(context, (kind: kind)),
                    child: Row(
                      children: [
                        ExpressionFace(
                          kind.expression,
                          size: 42,
                          active: kind == current,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            kind.label,
                            style: TextStyle(
                              color: current == kind
                                  ? colors.onPrimaryContainer
                                  : colors.onSurface,
                              fontSize: 16,
                              height: 1.5,
                            ),
                          ),
                        ),
                        if (current == kind)
                          Icon(
                            Icons.check_circle_rounded,
                            color: colors.primary,
                            size: 20,
                          ),
                      ],
                    ),
                  ),
                ),
              if (current != null) ...[
                const SizedBox(height: 8),
                const Divider(),
                TextButton(
                  key: const ValueKey('impact-remove'),
                  onPressed: () => closePage<_Selection>(context, (kind: null)),
                  child: Text(context.tr('إلغاء التقدير')),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
