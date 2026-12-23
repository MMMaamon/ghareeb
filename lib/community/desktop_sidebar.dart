import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../styles/appearance.dart';
import '../topics/topics.dart';
import 'activity.dart';
import 'following.dart';
import 'navigation.dart';
import 'shell_controls.dart';

class DesktopSidebar extends ConsumerWidget {
  const DesktopSidebar({
    super.key,
    required this.selected,
    required this.board,
    required this.demo,
    required this.searchField,
    required this.onBack,
    required this.searching,
    required this.onTab,
    required this.onHome,
    required this.onExplore,
    required this.onWrite,
    required this.onManage,
    required this.onFollowed,
    required this.onTopic,
  });
  final TabSelection selected;
  final Community board;
  final bool demo, searching;
  final Widget searchField;
  final VoidCallback? onBack;
  final ValueChanged<int> onTab;
  final ValueChanged<String?> onTopic;
  final VoidCallback onHome, onExplore, onWrite, onManage, onFollowed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final nav = CommunityTab.values.where(
      (tab) => tab != CommunityTab.review || board.moderator,
    );
    final me = board.me!;
    final followedCount = ref.watch(
      followedProvider.select((ids) => ids.length),
    );
    final account = <Widget>[
      const Divider(indent: 14, endIndent: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: [
            Tooltip(
              message: context.tr('فتح شخصيتي'),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => onTab(CommunityTab.profile.index),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: PersonaAvatar(index: me.avatar, size: 40),
                ),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    me.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  if (demo) const SessionStatus(compact: false),
                ],
              ),
            ),
          ],
        ),
      ),
    ];
    return Material(
      color: c.surface,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final short =
              bounds.maxHeight <
              320 + 5 * MediaQuery.textScalerOf(context).scale(16);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 10),
                child: Row(
                  children: [
                    if (onBack != null) ShellBackButton(onBack!),
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: ShellWordmark(onTap: onHome),
                      ),
                    ),
                    if (selected.tab != CommunityTab.profile)
                      const AppearanceMenu(iconOnly: true),
                  ],
                ),
              ),
              if (selected.tab.supportsSearch)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: searchField,
                ),
              Expanded(
                child: ListView(
                  key: const ValueKey('rail-scroller'),
                  primary: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  children: [
                    for (final tab in nav) ...[
                      _tab(tab),
                      if (tab == CommunityTab.home) ...[
                        _RailItem(
                          key: const ValueKey('explore-open'),
                          label: context.tr('اكتشف'),
                          icon: Icons.explore_outlined,
                          active: false,
                          onTap: onExplore,
                        ),
                        const ActivityButton(),
                      ],
                    ],
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 12, 4, 20),
                      child: FilledButton.icon(
                        key: const ValueKey('create'),
                        onPressed: onWrite,
                        icon: const Icon(Icons.add_rounded, size: 23),
                        style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 12,
                          ),
                          minimumSize: const Size(48, 50),
                        ),
                        label: Text(
                          context.tr('مشاركة جديدة'),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const Divider(indent: 8, endIndent: 8),
                    ..._communities(context, followedCount),
                    if (short) ...account,
                  ],
                ),
              ),
              if (!short) ...account,
            ],
          );
        },
      ),
    );
  }

  Widget _tab(CommunityTab tab) {
    final active = tab == CommunityTab.home
        ? selected.atRoot
        : selected.tab == tab;
    final item = tab.display;
    return _RailItem(
      key: ValueKey('rail-${tab.name}'),
      label: item.title,
      icon: active ? item.filled : item.outline,
      active: active,
      onTap: () => onTab(tab.index),
    );
  }

  List<Widget> _communities(BuildContext context, int followedCount) {
    final c = Theme.of(context).colorScheme;
    final topic = selected.topic;
    final following = selected.following;
    return [
      Padding(
        padding: const EdgeInsetsDirectional.only(start: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr('المجتمعات'),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: c.onSurfaceVariant,
                ),
              ),
            ),
            IconButton(
              tooltip: tr('إدارة المجتمعات'),
              onPressed: onManage,
              icon: const Icon(Icons.dashboard_customize_outlined, size: 20),
            ),
          ],
        ),
      ),
      if (!selected.atRoot || searching)
        _RailItem(
          key: const ValueKey('rail-following'),
          label: tr('مجتمعاتي'),
          icon: Icons.star_border_rounded,
          count: followedCount,
          active: selected.tab == CommunityTab.home && following,
          onTap: onFollowed,
        ),
      for (final t in topics.entries)
        _RailItem(
          key: ValueKey('rail-topic-${t.key}'),
          label: t.value.label,
          icon: t.value.icon,
          tint: topicInk(context, t.value),
          count: board.topicCounts[t.key] ?? 0,
          active: selected.tab == CommunityTab.home && topic == t.key,
          onTap: () => onTopic(
            selected.tab == CommunityTab.home && topic == t.key ? null : t.key,
          ),
        ),
    ];
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    super.key,
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.count,
    this.tint,
  });
  final String label;
  final IconData icon;
  final int? count;
  final Color? tint;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: active ? c.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          selected: active,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          minTileHeight: 48,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          onTap: onTap,
          horizontalTitleGap: 10,
          minLeadingWidth: 24,
          leading: tint == null
              ? Icon(
                  icon,
                  size: 25,
                  color: active ? c.primary : c.onSurfaceVariant,
                )
              : Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: tint!.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 19, color: tint),
                ),
          title: Text(
            label,
            style: TextStyle(
              fontSize: tint == null ? 16 : 14,
              fontWeight: active || tint == null
                  ? FontWeight.bold
                  : FontWeight.w500,
            ),
          ),
          trailing: count == null
              ? null
              : Text(
                  '$count',
                  style: TextStyle(
                    color: active ? c.primary : c.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
        ),
      ),
    );
  }
}
