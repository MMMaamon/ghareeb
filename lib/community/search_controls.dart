import 'package:flutter/material.dart';

import '../l10n/messages.dart';
import 'search.dart';

class DiscussionControls extends StatelessWidget {
  const DiscussionControls({
    super.key,
    required this.title,
    this.tabs,
    this.followed = false,
    this.saved = false,
    this.onFollowing,
    this.onAll,
    required this.filter,
    required this.order,
    required this.onFilter,
    required this.onOrder,
    required this.onRefresh,
  });
  final Widget? tabs;
  final bool followed, saved;
  final VoidCallback? onFollowing, onAll;
  final String title;
  final DiscussionFilter filter;
  final DiscussionOrder order;
  final ValueChanged<DiscussionFilter> onFilter;
  final ValueChanged<DiscussionOrder> onOrder;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final narrow =
          tabs != null ||
          bounds.maxWidth <
              (onFollowing == null ? 39 : 52) *
                  MediaQuery.textScalerOf(context).scale(14);
      final filtered = filter != DiscussionFilter.all;
      final sorted = order != DiscussionOrder.newest;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child:
                    tabs ??
                    (onFollowing != null
                        ? Row(
                            children: [
                              Expanded(
                                child: _StreamTab(
                                  label: context.tr('ساحة النقاش'),
                                  selected: !followed,
                                  onTap: onAll!,
                                ),
                              ),
                              Expanded(
                                child: _StreamTab(
                                  label: context.tr('مجتمعاتي'),
                                  selected: followed,
                                  onTap: onFollowing!,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          )),
              ),
              if (!narrow || onFollowing != null)
                IconButton(
                  tooltip: context.tr('تحديث النقاشات'),
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh_rounded, size: 21),
                ),
              _Picker(
                tooltip: context.tr('تصفية النقاشات'),
                icon: Icons.tune_rounded,
                options: DiscussionFilter.values,
                current: filter,
                onChanged: onFilter,
                title: (f) => f.label,
                compact: narrow,
              ),
              _Picker(
                tooltip: context.tr('ترتيب النقاشات'),
                icon: Icons.sort_rounded,
                options: saved
                    ? DiscussionOrder.values
                    : DiscussionOrder.publicOrders,
                current: order,
                onChanged: onOrder,
                title: (s) => s.label,
                compact: narrow,
              ),
            ],
          ),
          if (narrow && (filtered || sorted))
            Wrap(
              spacing: 8,
              children: [
                if (filtered)
                  InputChip(
                    label: Text(filter.label),
                    onDeleted: () => onFilter(DiscussionFilter.all),
                    deleteButtonTooltipMessage: context.tr('إلغاء التصفية'),
                  ),
                if (sorted)
                  InputChip(
                    label: Text(order.label),
                    onDeleted: () => onOrder(DiscussionOrder.newest),
                    deleteButtonTooltipMessage: context.tr('الترتيب بالأحدث'),
                  ),
              ],
            ),
        ],
      );
    },
  );
}

class _Picker<T extends Enum> extends StatelessWidget {
  const _Picker({
    required this.tooltip,
    required this.icon,
    required this.options,
    required this.current,
    required this.title,
    required this.onChanged,
    required this.compact,
  });
  final String tooltip;
  final IconData icon;
  final List<T> options;
  final T current;
  final String Function(T) title;
  final ValueChanged<T> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = current == options.first
        ? colors.onSurfaceVariant
        : colors.primary;
    return PopupMenuButton<T>(
      tooltip: tooltip,
      initialValue: current,
      onSelected: onChanged,
      constraints: const BoxConstraints(minWidth: 180, maxWidth: 280),
      itemBuilder: (_) => [
        for (final item in options)
          PopupMenuItem(
            value: item,
            child: Semantics(
              selected: item == current,
              child: Row(
                children: [
                  Expanded(child: Text(title(item))),
                  const SizedBox(width: 8),
                  Icon(
                    item == current ? Icons.check_rounded : null,
                    color: colors.primary,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
      ],
      icon: compact ? Icon(icon, color: color, size: 21) : null,
      child: compact
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20, color: color),
                  const SizedBox(width: 6),
                  Text(
                    title(current),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.expand_more_rounded, size: 16, color: color),
                ],
              ),
            ),
    );
  }
}

class _StreamTab extends StatelessWidget {
  const _StreamTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 54,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: selected ? c.onSurface : c.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: 56,
              height: 3,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: selected ? c.primary : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
