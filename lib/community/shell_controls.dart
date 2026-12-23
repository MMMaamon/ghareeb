import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coffee/coffee.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../privacy/session_mode.dart';
import '../styles/appearance.dart';
import '../styles/brand.dart';
import 'activity.dart';
import 'activity_state.dart';
import 'navigation.dart';
import 'state.dart';

part 'community_dock.dart';

/// Tab metadata lives beside the controls so navigation state stays UI free.
extension CommunityTabPresentation on CommunityTab {
  ({String title, IconData outline, IconData filled}) get display =>
      switch (this) {
        CommunityTab.home => (
          title: tr('الرئيسية'),
          outline: Icons.home_outlined,
          filled: Icons.home_rounded,
        ),
        CommunityTab.saved => (
          title: tr('المحفوظات'),
          outline: Icons.bookmark_border_rounded,
          filled: Icons.bookmark_rounded,
        ),
        CommunityTab.profile => (
          title: tr('شخصيتي'),
          outline: Icons.person_outline_rounded,
          filled: Icons.person_rounded,
        ),
        CommunityTab.review => (
          title: tr('البلاغات'),
          outline: Icons.outlined_flag_rounded,
          filled: Icons.flag_rounded,
        ),
      };
}

class ShellWordmark extends StatelessWidget {
  const ShellWordmark({
    super.key,
    required this.onTap,
    this.symbolOnly = false,
  });
  final VoidCallback onTap;
  final bool symbolOnly;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: context.tr('غريب، الصفحة الرئيسية'),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: symbolOnly
                ? const GhareebMark(width: 36)
                : MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.1,
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Wordmark(),
                    ),
                  ),
          ),
        ),
      ),
    ),
  );
}

class SessionStatus extends ConsumerWidget {
  const SessionStatus({
    super.key,
    required this.compact,
    this.iconOnly = false,
  });
  final bool compact, iconOnly;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    if (ref.watch(temporarySessionProvider)) {
      // Never scale the touch target down along with the brand artwork.
      return const SessionButton(compact: true);
    }
    return Tooltip(
      message: context.tr('البيانات على الجهاز فقط'),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 13,
              color: c.onSurfaceVariant,
            ),
            if (!iconOnly) ...[
              const SizedBox(width: 4),
              Text(
                compact ? context.tr('محلي') : context.tr('تجربة محلية'),
                style: TextStyle(
                  fontSize: 12,
                  color: c.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class CommunityBar extends ConsumerWidget {
  const CommunityBar({
    super.key,
    required this.page,
    required this.demo,
    required this.searching,
    required this.searchField,
    required this.moderator,
    required this.select,
    required this.onSearch,
    required this.onExplore,
    this.onBack,
  });
  final int page;
  final bool demo, searching, moderator;
  final Widget searchField;
  final ValueChanged<int> select;
  final VoidCallback onSearch, onExplore;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = CommunityTab.values[page];
    final temporary = demo && ref.watch(temporarySessionProvider);
    final scale = MediaQuery.textScalerOf(context).scale(14);
    final compact = MediaQuery.sizeOf(context).width < 405 || scale > 17;
    final review = CommunityTab.review.display;
    final iconReview = scale > 17 || MediaQuery.sizeOf(context).width < 360;
    final actions = [
      if (tab == CommunityTab.home && demo) const CoffeeButton(compact: true),
      if (tab == CommunityTab.home)
        IconButton(
          key: const ValueKey('explore-open'),
          tooltip: context.tr('اكتشف'),
          onPressed: onExplore,
          icon: const Icon(Icons.explore_outlined, size: 25),
        ),
      if (moderator)
        Semantics(
          selected: tab == CommunityTab.review,
          child: iconReview
              ? IconButton(
                  tooltip: review.title,
                  onPressed: () => select(CommunityTab.review.index),
                  icon: Icon(
                    tab == CommunityTab.review ? review.filled : review.outline,
                  ),
                )
              : TextButton(
                  onPressed: () => select(CommunityTab.review.index),
                  child: Text(review.title),
                ),
        ),
      if (tab.supportsSearch)
        IconButton(
          tooltip: context.tr('بحث'),
          onPressed: onSearch,
          icon: const Icon(Icons.search_rounded, size: 26),
        ),
      if (tab != CommunityTab.profile) const AppearanceMenu(iconOnly: true),
    ];
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 5, 6, 5),
        child: searching && tab.supportsSearch
            ? searchField
            : LayoutBuilder(
                builder: (context, bounds) {
                  // Reserve the full toolbar button widths. When a guest cannot
                  // comfortably end the session, move actions to their own row.
                  final available =
                      bounds.maxWidth -
                      (onBack == null ? 0 : kMinInteractiveDimension) -
                      actions.length * kMinInteractiveDimension -
                      (moderator && !iconReview ? 48 : 0);
                  final split = available < (temporary ? 112 + 6 * scale : 64);
                  final latinLogo =
                      Directionality.of(context) == TextDirection.ltr;
                  final useSymbol = split
                      ? temporary && bounds.maxWidth < 380
                      : available <
                            (temporary
                                ? (latinLogo ? 236 : 168) + 6 * scale
                                : demo
                                ? (latinLogo ? 220 : 150)
                                : (latinLogo ? 168 : 94));
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          if (onBack != null) ShellBackButton(onBack!),
                          Expanded(
                            child: Row(
                              children: [
                                ShellWordmark(
                                  onTap: () => select(CommunityTab.home.index),
                                  symbolOnly: useSymbol,
                                ),
                                if (demo) ...[
                                  if (temporary && split)
                                    const Spacer()
                                  else
                                    SizedBox(width: useSymbol ? 2 : 8),
                                  Flexible(
                                    flex: temporary && split ? 6 : 1,
                                    child: SessionStatus(
                                      compact: compact,
                                      iconOnly:
                                          !temporary &&
                                          !split &&
                                          available < 98,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!split) ...actions,
                        ],
                      ),
                      if (split && actions.isNotEmpty)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: actions,
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class ShellBackButton extends StatelessWidget {
  const ShellBackButton(this.onPressed, {super.key});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    key: const ValueKey('shell-back'),
    tooltip: context.tr('رجوع'),
    onPressed: onPressed,
    icon: const BackButtonIcon(),
  );
}

class DiscussionSearchField extends StatelessWidget {
  const DiscussionSearchField({
    super.key,
    required this.controller,
    required this.focus,
    required this.desktop,
    required this.saved,
    required this.onClose,
    required this.onChanged,
    this.onOpen,
  });
  final TextEditingController controller;
  final FocusNode focus;
  final bool desktop, saved;
  final VoidCallback onClose;
  final ValueChanged<String> onChanged;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return TextField(
      key: const ValueKey('search'),
      controller: controller,
      focusNode: focus,
      autofocus: !desktop,
      onChanged: onChanged,
      onTap: onOpen,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(28)),
          borderSide: BorderSide.none,
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(28)),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: c.primary),
        ),
        filled: true,
        fillColor: c.surfaceContainerLow,
        hintText: saved
            ? context.tr('ابحث في المحفوظات')
            : context.tr('بحث في غريب'),
        hintStyle: const TextStyle(fontSize: 14),
        prefixIcon: const Icon(Icons.search_rounded, size: 21),
        contentPadding: const EdgeInsets.symmetric(vertical: 9),
        suffixIcon: controller.text.isNotEmpty || focus.hasFocus || !desktop
            ? IconButton(
                tooltip: context.tr('إغلاق البحث'),
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, size: 18),
              )
            : null,
      ),
    );
  }
}
