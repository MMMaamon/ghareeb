import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/messages.dart';
import 'actions.dart';
import 'state.dart';

/// The same control survives a toggle in the reader or main feed. In Saved
/// the entire card disappears instead, so the action lives on the scaffold.
class BookmarkButton extends ConsumerWidget {
  const BookmarkButton({
    super.key,
    required this.id,
    required this.controlKey,
    this.offerUndo = true,
    this.onArtwork = false,
    this.canSave,
  });

  final String id;
  final Key controlKey;
  final bool offerUndo, onArtwork;
  final bool Function()? canSave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(savedProvider.select((ids) => ids.contains(id)));
    final session = ref.watch(savedProvider.notifier).session;
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      key: controlKey,
      isSelected: selected,
      tooltip: selected ? context.tr('إزالة من المحفوظات') : context.tr('حفظ'),
      style: IconButton.styleFrom(minimumSize: const Size.square(48)),
      icon: Icon(
        Icons.bookmark_border_rounded,
        size: 24,
        color: onArtwork ? Colors.white : colors.onSurfaceVariant,
      ),
      selectedIcon: Icon(
        Icons.bookmark_rounded,
        size: 24,
        color: onArtwork ? Colors.white : colors.primary,
      ),
      onPressed: () => _press(context, selected, session),
    );
  }

  void _press(BuildContext context, bool selected, Object session) {
    if (!context.mounted || canSave?.call() == false) return;
    final scope = ProviderScope.containerOf(context, listen: false);
    final items = scope.read(savedProvider.notifier);
    final route = ModalRoute.of(context);
    final scaffold = offerUndo && selected ? Scaffold.maybeOf(context) : null;

    bool available() {
      if (items.session != session || route?.isCurrent == false) return false;
      final post = scope.read(communityProvider).asData?.value.entries[id];
      return post != null &&
          post.parent == null &&
          scope.read(savedProvider.notifier).session == session;
    }

    if (!available()) return;
    tryAction(context, () async {
      await items.setSaved(id, !selected);
      if (scaffold == null ||
          !scaffold.mounted ||
          !available() ||
          scope.read(savedProvider).contains(id)) {
        return;
      }
      _showUndo(scaffold.context, () {
        if (scaffold.mounted && available()) {
          tryAction(scaffold.context, () => items.setSaved(id, true));
        }
      });
    });
  }

  void _showUndo(BuildContext context, VoidCallback undo) {
    final width = math.min(380.0, MediaQuery.sizeOf(context).width - 24);
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          width: width,
          duration: const Duration(seconds: 5),
          content: Text(tr('اتشال من المحفوظات')),
          action: SnackBarAction(
            key: const ValueKey('bookmark-undo'),
            label: tr('تراجع'),
            onPressed: undo,
          ),
        ),
      );
  }
}
