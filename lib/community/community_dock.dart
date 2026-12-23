part of 'shell_controls.dart';

class CommunityDock extends ConsumerWidget {
  const CommunityDock({
    super.key,
    required this.page,
    required this.select,
    required this.write,
  });
  final int page;
  final ValueChanged<int> select;
  final VoidCallback write;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final unread = unreadActivityCount(ref);
    final selected = CommunityTab.values[page];
    Widget tab(CommunityTab? destination) {
      // Activity opens a separate route. It never changes the current tab.
      final activity = destination == null;
      final item =
          destination?.display ??
          (
            title: context.tr('النشاط'),
            outline: Icons.notifications_none_rounded,
            filled: Icons.notifications_rounded,
          );
      final on = destination == selected;
      void activate() {
        if (destination == null) {
          openActivity(context);
        } else {
          select(destination.index);
        }
      }

      final color = on ? c.primary : c.onSurfaceVariant;
      final icon = destination == CommunityTab.profile
          ? DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: on ? c.primary : Colors.transparent,
                  width: 1.6,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(1),
                child: PersonaAvatar(
                  index: ref.watch(
                    communityProvider.select(
                      (value) => value.value?.me?.avatar ?? 0,
                    ),
                  ),
                  size: 25,
                ),
              ),
            )
          : Icon(on ? item.filled : item.outline, color: color, size: 26);
      final target = Semantics(
        container: true,
        excludeSemantics: true,
        key: ValueKey('dock-${destination?.name ?? 'activity'}'),
        label: item.title,
        value: activity && unread > 0
            ? context.tr('غير المقروءة {0}', [unread])
            : null,
        onTap: activate,
        selected: activity ? null : on,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: activate,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (activity)
                  SizedBox(
                    height: 32,
                    child: Center(
                      child: Badge.count(
                        count: unread,
                        maxCount: 99,
                        isLabelVisible: unread > 0,
                        child: icon,
                      ),
                    ),
                  )
                else
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: on ? c.primaryContainer : Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: SizedBox(
                      width: 48,
                      height: 32,
                      child: Center(child: icon),
                    ),
                  ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      item.title,
                      style: TextStyle(
                        color: color,
                        fontWeight: on ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12,
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return Expanded(
        child: activity
            ? Tooltip(
                message: context.tr('النشاط'),
                excludeFromSemantics: true,
                child: target,
              )
            : target,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.outlineVariant)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080d013d),
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              tab(CommunityTab.home),
              tab(CommunityTab.saved),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: SizedBox.square(
                  dimension: 48,
                  child: IconButton.filled(
                    key: const ValueKey('create'),
                    tooltip: context.tr('مشاركة جديدة'),
                    style: IconButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: write,
                    icon: const Icon(Icons.add_rounded, size: 28),
                  ),
                ),
              ),
              tab(null),
              tab(CommunityTab.profile),
            ],
          ),
        ),
      ),
    );
  }
}
