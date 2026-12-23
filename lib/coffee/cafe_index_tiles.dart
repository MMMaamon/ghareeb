import 'package:flutter/material.dart';

import '../identity/avatar.dart';
import '../l10n/messages.dart';
import 'cafe_activity.dart';
import 'cafe_menu.dart';

class CafeProgress extends StatelessWidget {
  const CafeProgress({
    super.key,
    required this.activity,
    required this.surprise,
  });
  final CafeActivity activity;
  final VoidCallback surprise;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xffffdab0);
    final large = MediaQuery.textScalerOf(context).scale(14) > 18;
    final caption = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          activity.answered.isEmpty
              ? context.tr('ابدأ بسؤال')
              : context.tr('شاركت في {0} من {1}', [
                  cafeNumber(activity.answered.length),
                  cafeNumber(activity.total),
                ]),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            for (final (i, topic)
                in activity.rows[CafeSection.all]!.indexed) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: activity.answered.contains(topic.topic.id)
                        ? gold
                        : Colors.white24,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
    final button = FilledButton.icon(
      key: const ValueKey('coffee-index-surprise'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        backgroundColor: gold,
        foregroundColor: const Color(0xff351736),
      ),
      onPressed: surprise,
      icon: const Icon(Icons.shuffle_rounded, size: 19),
      label: Text(context.tr('فاجئني'), textAlign: TextAlign.center),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xff622c52), Color(0xff2d183e)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [caption, const SizedBox(height: 12), button],
              )
            : Row(
                children: [
                  Expanded(child: caption),
                  const SizedBox(width: 16),
                  button,
                ],
              ),
      ),
    );
  }
}

class CafeSections extends StatelessWidget {
  const CafeSections({
    super.key,
    required this.activity,
    required this.selected,
    required this.onChanged,
  });
  final CafeActivity activity;
  final CafeSection selected;
  final ValueChanged<CafeSection> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(13);
        final columns = box.maxWidth >= 24 * scale
            ? 4
            : box.maxWidth >= 9 * scale
            ? 2
            : 1;
        final width = (box.maxWidth - 6 * (columns - 1)) / columns;
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final section in CafeSection.values)
              SizedBox(
                width: width,
                child: Semantics(
                  selected: section == selected,
                  child: TextButton(
                    key: ValueKey('coffee-index-${section.id}'),
                    onPressed: () => onChanged(section),
                    style: TextButton.styleFrom(
                      foregroundColor: section == selected
                          ? c.onPrimary
                          : c.onSurfaceVariant,
                      backgroundColor: section == selected
                          ? c.primary
                          : c.surfaceContainerHigh,
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: 7,
                        horizontal: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          cafeNumber(activity.rows[section]!.length),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            height: 1.15,
                          ),
                        ),
                        Text(
                          section.label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class CafeIndexTile extends StatelessWidget {
  const CafeIndexTile({
    super.key,
    required this.row,
    required this.current,
    required this.answered,
    required this.draft,
    required this.onTap,
    required this.onDiscard,
  });
  final CafeRow row;
  final bool current, answered, draft;
  final VoidCallback onTap, onDiscard;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final isQuestion = row.section == CafeSection.all;
    final isDraft = row.section == CafeSection.drafts;
    final here = isQuestion && current;
    final tone = c.brightness == Brightness.dark
        ? Color.lerp(row.table.color, Colors.white, .64)!
        : row.table.color;
    final rounded = BorderRadius.circular(16);
    final avatar = row.person;
    final large = MediaQuery.textScalerOf(context).scale(14) > 19;
    final subtitle = isQuestion
        ? row.table.title
        : '${row.table.title} · ${row.topic.title}';
    final marker = here
        ? context.tr('هنا دلوقتي')
        : draft
        ? context.tr('مسوّدة')
        : answered
        ? context.tr('شاركت')
        : '';
    final open = Semantics(
      container: true,
      button: true,
      child: InkWell(
        key: ValueKey('coffee-index-${row.id}'),
        borderRadius: rounded,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(12, 12, isDraft ? 0 : 12, 12),
          child: Row(
            children: [
              if (!large) ...[
                if (avatar == null)
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: tone.withValues(alpha: .12),
                    child: Icon(row.table.icon, color: tone, size: 20),
                  )
                else
                  PersonaAvatar(index: avatar.avatar, size: 38),
                const SizedBox(width: 11),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: tone,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (isQuestion && marker.isNotEmpty)
                          Text(
                            marker,
                            style: TextStyle(
                              color: c.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                    Text(
                      row.heading,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      row.text,
                      maxLines: large ? 4 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        fontSize: 14,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isDraft)
                Icon(
                  row.section == CafeSection.likes
                      ? Icons.favorite_rounded
                      : Icons.chevron_right_rounded,
                  color: row.section == CafeSection.likes
                      ? tone
                      : c.onSurfaceVariant,
                  size: 21,
                ),
            ],
          ),
        ),
      ),
    );
    // Separate actions keep a draft's open and delete controls independently
    // focusable on web and with a screen reader.
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: here
            ? Color.alphaBlend(tone.withValues(alpha: .055), c.surface)
            : c.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: here ? tone : c.outlineVariant),
          borderRadius: rounded,
        ),
        child: Row(
          children: [
            Expanded(child: open),
            if (isDraft)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 4),
                child: IconButton(
                  key: ValueKey(
                    'coffee-discard-${row.key.topic}-${row.key.target}',
                  ),
                  tooltip: context.tr('مسح المسوّدة'),
                  onPressed: onDiscard,
                  icon: const Icon(Icons.delete_outline_rounded, size: 21),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
