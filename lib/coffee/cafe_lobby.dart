import 'package:flutter/material.dart';

import '../l10n/messages.dart';
import 'cafe_art.dart';
import 'cafe_menu.dart';

class CafeLobby extends StatelessWidget {
  const CafeLobby({
    super.key,
    required this.table,
    required this.consent,
    required this.select,
    required this.onConsent,
    required this.join,
  });
  final int table;
  final bool consent;
  final ValueChanged<int> select;
  final ValueChanged<bool> onConsent;
  final VoidCallback join;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final large = MediaQuery.textScalerOf(context).scale(15) > 19;
    final choice = cafeTables[table];
    final menu = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CafeBanner(),
        const SizedBox(height: 12),
        Text(
          context.tr('اختار ترابيزتك'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        CafeTableChoices(selected: table, select: select),
      ],
    );
    final entry = Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.forum_outlined, size: 19, color: c.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('أول سؤال في «{0}»', [choice.title]),
                    style: TextStyle(
                      color: c.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedSize(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 170),
              alignment: AlignmentDirectional.topStart,
              child: Text(
                choice.topics.first.question,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'الشخصيات خيالية وردودها مكتوبة مسبقًا. مفيش مشاركين حقيقيين أو إشراف مباشر.',
              ),
              style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr(
                'الكلام والبلاغات بينك وبين جهازك، وبيتمسحوا لما تخرج. الحظر بيفضل في الساحة كمان.',
              ),
              style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              key: const ValueKey('coffee-consent'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                context.tr(
                  'عمري ١٨ سنة أو أكتر وموافق أشارك باحترام وأحافظ على الخصوصية.',
                ),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              value: consent,
              onChanged: (v) => onConsent(v == true),
            ),
            const SizedBox(height: 6),
            FilledButton(
              key: const ValueKey('coffee-join'),
              onPressed: consent ? join : null,
              child: Text(
                context.tr('دخول القهوة'),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 2,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(context.tr('قهوة غريب')),
        ),
        actions: [
          if (!large || MediaQuery.sizeOf(context).width >= 560)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 16),
              child: Text(
                context.tr('تجربة محلية'),
                style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 920 && !large;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: wide ? 24 : 14,
                vertical: wide ? 30 : 12,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 1060 : 620),
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: menu),
                            const SizedBox(width: 24),
                            Expanded(flex: 2, child: entry),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [menu, const SizedBox(height: 10), entry],
                        ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The cup stays on the physical left. The text follows Arabic reading order.
class CafeBanner extends StatelessWidget {
  const CafeBanner({super.key, this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final artWidth = (box.maxWidth * .44).clamp(90.0, 270.0);
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            colors: [Color(0xff4b2859), Color(0xff251330)],
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [
              Positioned(
                top: 0,
                bottom: 0,
                left: 0,
                width: artWidth,
                child: const CafeArt(),
              ),
              Container(
                alignment: AlignmentDirectional.centerStart,
                constraints: BoxConstraints(
                  minHeight: compact
                      ? 133
                      : box.maxWidth > 480
                      ? 198
                      : 126,
                ),
                padding: EdgeInsets.fromLTRB(artWidth - 4, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      compact
                          ? context.tr('قهوة غريب')
                          : context.tr('قعدة على مزاجك'),
                      style: TextStyle(
                        fontSize: box.maxWidth >= 460 ? 30 : 19,
                        height: 1.5,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xffffd4a7),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      compact
                          ? context.tr('جلسة محلية مع شخصيات خيالية')
                          : context.tr(
                              '٤ ترابيزات و١٢ سؤال. شارك بطريقتك أو اقعد واسمع.',
                            ),
                      style: TextStyle(
                        fontSize: box.maxWidth >= 460 ? 16 : 13,
                        height: 1.65,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class CafeTableChoices extends StatelessWidget {
  const CafeTableChoices({
    super.key,
    required this.selected,
    required this.select,
    this.rail = false,
    this.progress,
  });
  final int selected;
  final bool rail;
  final ValueChanged<int> select;
  final int Function(CafeTable)? progress;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final two =
          !rail &&
          box.maxWidth >= 340 &&
          MediaQuery.textScalerOf(context).scale(15) <= 18;
      final width = two ? (box.maxWidth - 10) / 2 : box.maxWidth;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final (i, item) in cafeTables.indexed)
            SizedBox(
              width: width,
              child: _TableChoice(
                item: item,
                selected: i == selected,
                tile: two,
                onTap: () => select(i),
                rail: rail,
                count: progress?.call(item) ?? 0,
              ),
            ),
        ],
      );
    },
  );
}

class _TableChoice extends StatelessWidget {
  const _TableChoice({
    required this.item,
    required this.selected,
    required this.tile,
    required this.rail,
    required this.onTap,
    required this.count,
  });
  final CafeTable item;
  final bool selected, tile, rail;
  final VoidCallback onTap;
  final int count;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final color = c.brightness == Brightness.dark
        ? Color.lerp(item.color, Colors.white, .62)!
        : item.color;
    final symbol = DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Icon(item.icon, color: color, size: 22),
      ),
    );
    final check = Icon(
      selected ? Icons.check_circle_rounded : Icons.radio_button_off,
      size: 21,
      color: selected ? color : c.outlineVariant,
    );
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: selected ? color : c.onSurface,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          count > 0
              ? context.tr('شاركت في {0} من {1}', [
                  cafeNumber(count),
                  cafeNumber(item.topics.length),
                ])
              : item.subtitle,
          style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
        ),
      ],
    );
    final radius = BorderRadius.circular(17);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? Color.alphaBlend(color.withValues(alpha: .075), c.surface)
            : c.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: selected ? color : c.outlineVariant,
            width: selected ? 1.6 : 1,
          ),
          borderRadius: radius,
        ),
        child: InkWell(
          key: ValueKey('coffee-${rail ? "rail" : "table"}-${item.id}'),
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(tile ? 9 : 12),
            child: tile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [symbol, check],
                      ),
                      const SizedBox(height: 8),
                      label,
                    ],
                  )
                : Row(
                    children: [
                      symbol,
                      const SizedBox(width: 10),
                      Expanded(child: label),
                      const SizedBox(width: 4),
                      check,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
