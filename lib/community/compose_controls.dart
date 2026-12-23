part of 'compose.dart';

/// Route every exit through the live editor state. A keystroke or save may
/// arrive in the same frame as Back, before a new canPop value can be built.
class _EditorBack extends StatelessWidget {
  const _EditorBack({
    required this.focus,
    required this.onClose,
    required this.child,
  });

  final FocusNode focus;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<bool>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) onClose();
    },
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false):
            onClose,
      },
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        focusNode: focus,
        child: child,
      ),
    ),
  );
}

class _ReplyQuote extends StatelessWidget {
  const _ReplyQuote({required this.author, required this.message});

  final String? author;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(color: colors.primary, width: 3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (author != null)
              Text(
                author!,
                style: TextStyle(
                  color: colors.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            Text(
              message,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                height: 1.65,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorActions extends ConsumerWidget {
  const _EditorActions({
    required this.onPublish,
    required this.onSave,
    required this.showDraft,
    required this.saved,
    required this.publishLabel,
  });

  final VoidCallback? onPublish, onSave;
  final bool saved, showDraft;
  final String publishLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final publish = FilledButton.icon(
      key: const ValueKey('publish'),
      onPressed: onPublish,
      icon: const Icon(Icons.send_rounded, size: 19),
      label: Text(publishLabel),
    );
    if (!showDraft) return publish;
    final save = TextButton.icon(
      key: const ValueKey('save-draft'),
      onPressed: onSave,
      icon: const Icon(Icons.edit_note_rounded),
      label: Text(
        ref.watch(temporarySessionProvider)
            ? (saved
                  ? context.tr('تحديث المسودة المؤقتة')
                  : context.tr('حفظ مسودة مؤقتة'))
            : saved
            ? context.tr('تحديث المسودة على الجهاز')
            : context.tr('حفظ مسودة على الجهاز'),
        textAlign: TextAlign.center,
      ),
    );
    return LayoutBuilder(
      builder: (context, limits) {
        if (limits.maxWidth < 31 * MediaQuery.textScalerOf(context).scale(14)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [publish, const SizedBox(height: 6), save],
          );
        }
        return Row(
          children: [
            Expanded(child: publish),
            const SizedBox(width: 12),
            Expanded(child: save),
          ],
        );
      },
    );
  }
}

Future<void> _warnAboutRemainingDraft(BuildContext context) async {
  await showPageDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(tr('اتنشرت مشاركتك')),
      content: Text(
        tr('تعذّر حذف المسودة من الجهاز. افتحها واحذفها من غير ما تنشر تاني.'),
      ),
      actions: [
        TextButton(
          onPressed: () => closePage<void>(ctx),
          child: Text(tr('تمام')),
        ),
      ],
    ),
  );
}
