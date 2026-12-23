import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../identity/avatar.dart';
import '../identity/portrait_landscape.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../topics/topics.dart';
import 'author.dart';
import 'bookmark_actions.dart';
import 'compose.dart';
import 'drafts.dart';
import 'entry_card.dart';
import 'reading_body.dart';
import 'state.dart';

part 'highlight_actions.dart';
part 'highlight_content.dart';
part 'highlight_seen.dart';
part 'highlight_viewer.dart';

/// Community already orders visible roots newest first. Each character gets
/// one place, even when its author has written several discussions.
List<Entry> _recent(Community board) {
  final seen = <String>{if (board.me case final Member self) self.id};
  return [
    for (final post in board.threads)
      if (seen.add(post.authorId)) post,
  ];
}

typedef _Palette = (Color, Color, Color);

_Palette _palette(int avatar) => const [
  (Color(0xff5361ff), Color(0xffa651f2), Color(0xffff7ba9)),
  (Color(0xffffb54a), Color(0xffff5846), Color(0xffcb338e)),
  (Color(0xff28e0bc), Color(0xff17a7ba), Color(0xff3b61d9)),
  (Color(0xffffce5e), Color(0xfffb8332), Color(0xffce406c)),
  (Color(0xff4ce0e9), Color(0xff447ffc), Color(0xff915aff)),
  (Color(0xffffa78a), Color(0xfffa4a8a), Color(0xff9346eb)),
  (Color(0xffa3dd46), Color(0xff00b98a), Color(0xff127bc1)),
  (Color(0xffff8866), Color(0xffea4067), Color(0xff883fe6)),
][avatar % 8];

/// A shortcut to published conversations. Only this session remembers which
/// preview was opened. The ring never represents online or activity status.
class CommunityHighlights extends ConsumerWidget {
  const CommunityHighlights({super.key, this.leading = const []});

  /// Optional shortcuts share the strip, never the post viewer or its order.
  final List<Widget> leading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(communityProvider).asData?.value;
    if (board == null || board.me == null) return const SizedBox.shrink();
    final recent = _recent(board);
    if (recent.isEmpty && leading.isEmpty) return const SizedBox.shrink();
    final seen = ref.watch(_seenHighlights);
    return _Strip(
      key: ValueKey(board.me!.id),
      leading: leading,
      authors: [
        for (final post in recent)
          (
            author: board.members[post.authorId]!,
            seen: seen[post.authorId] == post.id,
          ),
      ],
    );
  }
}

class _Strip extends StatefulWidget {
  const _Strip({required this.authors, required this.leading, super.key});
  final List<Widget> leading;
  final List<({Member author, bool seen})> authors;

  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  final scroll = ScrollController();
  bool atEnd = false;
  static const gap = 4.0;

  @override
  void initState() {
    super.initState();
    scroll.addListener(sync);
  }

  void sync() {
    if (!mounted || !scroll.hasClients) return;
    final end = scroll.position.extentAfter < 1;
    if (end != atEnd) setState(() => atEnd = end);
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void page() {
    if (!scroll.hasClients) return;
    final p = scroll.position;
    final offset = atEnd
        ? 0.0
        : (p.pixels + p.viewportDimension)
              .clamp(0.0, p.maxScrollExtent)
              .toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(offset);
    } else {
      scroll.animateTo(
        offset,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.leading.length + widget.authors.length;
    final label = MediaQuery.textScalerOf(context).scale(14);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: context.tr('أحدث مشاركة لكل شخصية'),
      child: LayoutBuilder(
        builder: (context, box) {
          final desktop = box.maxWidth >= 480;
          // Keep at least two writers beside the two activity shortcuts.
          final minimumSlots = widget.leading.length >= 2 ? 4 : 3;
          final extra = (label - 14).clamp(0.0, 12.0);
          final preferred = desktop
              ? 82.0 + extra * 5
              : (70.0 + extra * 3)
                    .clamp(
                      64.0,
                      (box.maxWidth / minimumSlots).clamp(64.0, 134.0),
                    )
                    .toDouble();
          final arrow = desktop && count * preferred > box.maxWidth;
          // Give the mouse control its own breathing room. Do not cover
          // the last person's face or cut their name in half on desktop.
          final available = box.maxWidth - (arrow ? 48.0 : 0.0);
          final extent = arrow
              ? available / (available / preferred).floor()
              : preferred;
          final portraitSize = (desktop ? 56.0 : 49.0).clamp(48.0, extent - 8);
          final captionHeight = HighlightPortrait.captionHeight(context);
          final height = portraitSize + captionHeight;

          return SizedBox(
            height: height,
            child: Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: arrow && atEnd ? 48 : 0,
                    end: arrow && !atEnd ? 48 : 0,
                  ),
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: (_) {
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => sync(),
                      );
                      return false;
                    },
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(
                        context,
                      ).copyWith(scrollbars: false),
                      child: ListView.builder(
                        controller: scroll,
                        // Keep horizontal paging separate from the feed offset.
                        key: const PageStorageKey('home-portraits'),
                        scrollDirection: Axis.horizontal,
                        itemCount: count,
                        itemExtent: extent,
                        padding: EdgeInsets.zero,
                        itemBuilder: (_, i) => Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: gap / 2,
                          ),
                          child: i < widget.leading.length
                              ? widget.leading[i]
                              : _HighlightButton(
                                  widget.authors[i - widget.leading.length],
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (arrow)
                  Padding(
                    padding: EdgeInsets.only(bottom: captionHeight),
                    child: Align(
                      alignment: atEnd
                          ? AlignmentDirectional.centerStart
                          : AlignmentDirectional.centerEnd,
                      child: IconButton(
                        key: const ValueKey('highlight-page'),
                        tooltip: atEnd
                            ? context.tr('أول الشخصيات')
                            : context.tr('شخصيات تانية'),
                        onPressed: page,
                        icon: Material(
                          elevation: 1,
                          shadowColor: const Color(0x33000000),
                          color: Theme.of(context).colorScheme.surface,
                          shape: const CircleBorder(),
                          child: SizedBox.square(
                            dimension: 32,
                            child: Icon(
                              atEnd
                                  ? Icons.arrow_back_ios_new_rounded
                                  : Icons.arrow_forward_ios_rounded,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Shortcuts use their own colours. Only a viewed author preview has a thin
/// neutral ring. Preserve the size and colours of the portrait itself.
class HighlightPortrait extends StatelessWidget {
  const HighlightPortrait({
    super.key,
    required this.caption,
    this.seen = false,
    required this.colors,
    required this.illustration,
    required this.onTap,
  });

  final String caption;
  final bool seen;
  final List<Color> colors;
  final Widget illustration;
  final VoidCallback onTap;

  static bool _wrap(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(14) >= 20;

  static double captionHeight(BuildContext context) =>
      6 +
      MediaQuery.textScalerOf(context).scale(14) *
          1.5 *
          (_wrap(context) ? 2 : 1);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wrap = _wrap(context);
    final ring = seen ? 1.0 : 1.6;
    final label = Text(
      caption,
      maxLines: wrap ? 2 : 1,
      textAlign: TextAlign.center,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 14,
        height: 1.5,
        fontWeight: seen ? FontWeight.w500 : FontWeight.w700,
        color: seen ? scheme.onSurfaceVariant : scheme.onSurface,
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: seen ? scheme.outlineVariant : null,
                      gradient: seen
                          ? null
                          : LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: colors,
                            ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(ring),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: scheme.surface,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(6 - ring),
                          child: illustration,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: captionHeight(context),
              child: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: wrap
                    ? label
                    : FittedBox(fit: BoxFit.scaleDown, child: label),
              ),
            ),
          ],
        ),
        Material(
          type: MaterialType.transparency,
          child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(20)),
        ),
      ],
    );
  }
}

class _HighlightButton extends StatelessWidget {
  const _HighlightButton(this.item);
  final ({Member author, bool seen}) item;
  static final suffix = RegExp(r'\s+[0-9٠-٩۰-۹]+$');

  @override
  Widget build(BuildContext context) {
    final (:author, :seen) = item;
    void open() => showHighlights(context, author.id);
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      key: ValueKey('highlight-${author.id}'),
      button: true,
      label: context.tr('أحدث مشاركة من {0}', [author.name]),
      value: seen ? context.tr('شفتها في الجلسة دي') : null,
      excludeSemantics: true,
      onTap: open,
      child: HighlightPortrait(
        caption: author.name.replaceFirst(suffix, ''),
        seen: seen,
        colors: [
          colors.primary.withValues(alpha: .55),
          colors.outlineVariant,
          colors.primary.withValues(alpha: .45),
        ],
        illustration: PersonaAvatar(index: author.avatar),
        onTap: open,
      ),
    );
  }
}
