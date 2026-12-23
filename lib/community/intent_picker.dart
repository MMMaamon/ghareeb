import 'package:flutter/material.dart';

import '../data/post_intent.dart';
import '../l10n/messages.dart';

extension _Icon on PostIntent {
  IconData get icon => switch (this) {
    PostIntent.listen => Icons.hearing_rounded,
    PostIntent.advice => Icons.lightbulb_outline_rounded,
    PostIntent.perspective => Icons.forum_outlined,
    PostIntent.kindness => Icons.favorite_border_rounded,
    PostIntent.confession => Icons.spa_outlined,
    PostIntent.today => Icons.wb_sunny_outlined,
  };
}

/// One unobtrusive menu keeps the six optional labels off the writing surface.
class IntentPicker extends StatelessWidget {
  const IntentPicker({
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final PostIntent? selected;
  final ValueChanged<PostIntent?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final empty = context.tr('بدون وصف');
    final c = Theme.of(context).colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: PopupMenuButton<String>(
        key: const ValueKey('pick-intent'),
        tooltip: context.tr('تحب الناس تردّ إزاي؟'),
        enabled: onChanged != null,
        initialValue: selected?.name ?? '',
        onSelected: (key) => onChanged?.call(PostIntent.parse(key)),
        itemBuilder: (context) => [
          for (final item in <PostIntent?>[null, ...PostIntent.values])
            PopupMenuItem<String>(
              key: ValueKey('intent-${item?.name ?? 'none'}'),
              value: item?.name ?? '',
              child: Row(
                children: [
                  Icon(
                    item?.icon ?? Icons.remove_rounded,
                    size: 19,
                    color: c.primary,
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: Text(item?.label ?? empty)),
                  if (item == selected) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.check_rounded, size: 18, color: c.primary),
                  ],
                ],
              ),
            ),
        ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          decoration: BoxDecoration(
            color: c.primaryContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected?.icon ?? Icons.forum_outlined,
                  size: 19,
                  color: c.onPrimaryContainer,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    selected?.label ??
                        context.tr('تحب الناس تردّ إزاي؟ (اختياري)'),
                    style: TextStyle(
                      fontSize: 14,
                      color: c.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.expand_more_rounded,
                  size: 19,
                  color: c.onPrimaryContainer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class IntentLabel extends StatelessWidget {
  const IntentLabel(this.intent, {super.key});
  final PostIntent intent;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(intent.icon, size: 16, color: c.primary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            intent.label,
            style: TextStyle(
              fontSize: 13,
              color: c.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
