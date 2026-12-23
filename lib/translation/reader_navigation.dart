import 'package:flutter/material.dart';
import '../l10n/messages.dart';

class ReaderNavigation extends StatelessWidget {
  const ReaderNavigation({
    super.key,
    required this.author,
    required this.position,
    required this.count,
    required this.go,
    this.messages = false,
  });
  final bool messages;
  final String author;
  // Last accessible index. Position zero is the root in public discussions.
  final int position, count;
  final ValueChanged<int> go;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = messages
        ? context.tr('الرسالة {0} من {1}', [position + 1, count + 1])
        : position == 0
        ? context.tr('المنشور الأصلي')
        : context.tr('الرد {0} من {1}', [position, count]);
    return Row(
      children: [
        IconButton(
          key: const ValueKey('translation-previous'),
          tooltip: messages
              ? context.tr('الرسالة السابقة')
              : context.tr('المشاركة السابقة'),
          onPressed: position > 0 ? () => go(position - 1) : null,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Column(
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                Text(
                  author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('translation-next'),
          tooltip: messages
              ? context.tr('الرسالة التالية')
              : context.tr('المشاركة التالية'),
          onPressed: position < count ? () => go(position + 1) : null,
          icon: const Icon(Icons.arrow_forward_rounded),
        ),
      ],
    );
  }
}
