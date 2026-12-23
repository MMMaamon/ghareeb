import 'package:flutter/material.dart';

import '../data/topic_ids.dart';
import '../l10n/messages.dart';

typedef Topic = ({String label, IconData icon, Color color});
final _topicsLookup = LocalizedMenu<Map<String, Topic>>(
  () => <String, Topic>{
    TopicId.work: (
      label: tr('الشغل'),
      icon: Icons.work_outline_rounded,
      color: Color(0xff6751bd),
    ),
    TopicId.relations: (
      label: tr('العلاقات'),
      icon: Icons.favorite_border_rounded,
      color: Color(0xffbf4b72),
    ),
    TopicId.mind: (
      label: tr('الصحة النفسية'),
      icon: Icons.spa_outlined,
      color: Color(0xff16796b),
    ),
    TopicId.money: (
      label: tr('الفلوس'),
      icon: Icons.account_balance_wallet_outlined,
      color: Color(0xffab5e13),
    ),
    TopicId.life: (
      label: tr('الحياة اليومية'),
      icon: Icons.wb_sunny_outlined,
      color: Color(0xff286fa9),
    ),
  },
);
Map<String, Topic> get topics => _topicsLookup.value;

Color topicInk(BuildContext context, Topic topic) =>
    Theme.of(context).brightness == Brightness.dark
    ? Color.lerp(topic.color, Colors.white, .45)!
    : topic.color;

class TopicPill extends StatelessWidget {
  const TopicPill(this.topic, {super.key});
  final String topic;
  @override
  Widget build(BuildContext context) {
    final t = topics[topic]!;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = topicInk(context, t);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.color.withValues(alpha: dark ? .23 : .09),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(t.icon, size: 16, color: color),
            const SizedBox(width: 5),
            Text(
              t.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TopicChips extends StatelessWidget {
  const TopicChips({
    super.key,
    required this.selected,
    this.headline = false,
    required this.onChange,
    this.following = false,
    this.onFollowed,
    this.onManage,
  });
  final String? selected;
  final bool following, headline;
  final VoidCallback? onFollowed, onManage;
  final ValueChanged<String?> onChange;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelLarge!;
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      textScaler: scaler,
      textDirection: Directionality.of(context),
      locale: Localizations.maybeLocaleOf(context),
    );

    // Measure once per label, not on scroll. Keep complete topics together
    // even with a larger Arabic font or browser zoom.
    final chips = <({Widget child, double width, bool selected})>[];
    void add(
      String id,
      String label,
      bool active,
      VoidCallback tap, {
      IconData? icon,
      Color? color,
    }) {
      painter.text = TextSpan(text: label, style: style);
      painter.layout();
      final width =
          (painter.width.ceilToDouble() +
                  (headline ? 10 : 20) +
                  (icon == null ? 0 : 22))
              .clamp(48.0, double.infinity)
              .toDouble();
      chips.add((
        width: width,
        selected: active,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 3,
                color: active ? c.primary : Colors.transparent,
              ),
            ),
          ),
          child: Center(
            child: ChoiceChip(
              key: ValueKey('topic-chip-$id'),
              showCheckmark: false,
              selected: active,
              onSelected: (_) => tap(),
              selectedColor: c.surface,
              backgroundColor: c.surface,
              side: BorderSide.none,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              padding: EdgeInsets.symmetric(
                horizontal: headline ? 4 : 8,
                vertical: 6,
              ),
              labelPadding: EdgeInsets.zero,
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 17, color: active ? c.primary : color),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      label,
                      style: style.copyWith(
                        color: active ? c.primary : c.onSurfaceVariant,
                        fontWeight: active ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ));
    }

    add(
      'all',
      headline ? context.tr('ساحة النقاش') : context.tr('الكل'),
      selected == null && !following,
      () => onChange(null),
    );
    if (onFollowed != null) {
      add(
        'following',
        context.tr('مجتمعاتي'),
        following,
        following ? () => onChange(null) : onFollowed!,
        icon: headline ? null : Icons.star_rounded,
        color: c.primary,
      );
    }
    for (final MapEntry(key: id, value: topic) in topics.entries) {
      add(
        id,
        topic.label,
        selected == id,
        () => onChange(selected == id ? null : id),
        icon: topic.icon,
        color: topicInk(context, topic),
      );
    }
    painter.dispose();

    return SizedBox(
      height: 52.0 + (scaler.scale(14) - 14).clamp(0, 36),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, bounds) {
                const gap = 6.0;
                final total =
                    chips.fold<double>(0, (sum, item) => sum + item.width) +
                    gap * (chips.length - 1);
                final available = total <= bounds.maxWidth
                    ? bounds.maxWidth
                    : (bounds.maxWidth - 48)
                          .clamp(0.0, double.infinity)
                          .toDouble();
                final pages = <List<Widget>>[[]];
                var used = 0.0;
                var selectedPage = 0;
                for (final chip in chips) {
                  final width = chip.width > available ? available : chip.width;
                  if (pages.last.isNotEmpty && used + gap + width > available) {
                    pages.add([]);
                    used = 0;
                  }
                  if (pages.last.isNotEmpty) used += gap;
                  if (chip.selected) selectedPage = pages.length - 1;
                  pages.last.add(SizedBox(width: width, child: chip.child));
                  used += width;
                }
                final rows = [
                  for (final page in pages) Row(spacing: gap, children: page),
                ];
                if (rows.length == 1) return rows.single;
                return _TopicPages(
                  key: ValueKey((selectedPage, rows.length, bounds.maxWidth)),
                  initialPage: selectedPage,
                  pages: rows,
                );
              },
            ),
          ),
          if (onManage != null)
            IconButton(
              tooltip: context.tr('إدارة المجتمعات'),
              onPressed: onManage,
              icon: const Icon(Icons.dashboard_customize_outlined),
            ),
        ],
      ),
    );
  }
}

/// Native horizontal swipes follow the app's direction. The arrow gives
/// keyboard and mouse users access to every page without a horizontal drag.
class _TopicPages extends StatefulWidget {
  const _TopicPages({
    super.key,
    required this.initialPage,
    required this.pages,
  });
  final int initialPage;
  final List<Widget> pages;
  @override
  State<_TopicPages> createState() => _TopicPagesState();
}

class _TopicPagesState extends State<_TopicPages> {
  late int current = widget.initialPage;
  late final controller = PageController(initialPage: current, keepPage: false);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = current == widget.pages.length - 1;
    return Row(
      children: [
        Expanded(
          child: PageView(
            controller: controller,
            onPageChanged: (page) => setState(() => current = page),
            children: widget.pages,
          ),
        ),
        SizedBox.square(
          dimension: 48,
          child: IconButton(
            key: const ValueKey('topic-page'),
            tooltip: last
                ? context.tr('الرجوع لأول المجتمعات')
                : context.tr('المجتمعات التالية'),
            icon: Icon(
              last ? Icons.first_page_rounded : Icons.arrow_forward_ios_rounded,
              size: 18,
            ),
            onPressed: () {
              final next = last ? 0 : current + 1;
              if (MediaQuery.disableAnimationsOf(context)) {
                controller.jumpToPage(next);
              } else {
                controller.animateToPage(
                  next,
                  duration: const Duration(milliseconds: 230),
                  curve: Curves.easeOutCubic,
                );
              }
            },
          ),
        ),
      ],
    );
  }
}
