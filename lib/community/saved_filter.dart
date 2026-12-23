part of 'feed.dart';

class _UnreadFilter extends StatelessWidget {
  const _UnreadFilter({
    required this.active,
    required this.count,
    required this.onToggle,
  });
  final bool active;
  final int count;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return IconButton(
      key: const ValueKey('saved-unread'),
      tooltip: active
          ? context.tr('إلغاء تصفية الردود الجديدة')
          : context.tr('نقاشات فيها ردود جديدة'),
      isSelected: active,
      onPressed: onToggle,
      style: IconButton.styleFrom(
        foregroundColor: active ? c.onPrimary : c.primary,
        backgroundColor: active ? c.primary : null,
      ),
      icon: Badge.count(
        count: count,
        isLabelVisible: count > 0,
        backgroundColor: c.error,
        textColor: c.onError,
        child: const Icon(Icons.mark_unread_chat_alt_outlined, size: 21),
      ),
    );
  }
}
