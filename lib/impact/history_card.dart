part of 'history.dart';

class _HistoryCard extends StatelessWidget {
  const _HistoryCard(
    this.item, {
    required this.onAuthor,
    required this.onThread,
  });
  final VoidCallback? onAuthor, onThread;
  final _Item item;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final target = item.target;
    final thread = onThread;
    final body = Text(
      item.text,
      style: Theme.of(context).textTheme.bodyLarge,
      maxLines: thread == null ? null : 4,
      overflow: thread == null ? null : TextOverflow.ellipsis,
    );
    return Padding(
      key: ValueKey('impact-history-item-${target.key}'),
      padding: const EdgeInsets.only(top: 12),
      child: Paper(
        padding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Text(
                  item.caption,
                  style: TextStyle(color: c.onSurfaceVariant, fontSize: 14),
                ),
              ),
              if (thread == null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: body,
                )
              else
                Semantics(
                  button: true,
                  hint: context.tr('افتح النقاش'),
                  child: InkWell(
                    key: ValueKey('impact-history-thread-${target.key}'),
                    onTap: thread,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                body,
                                const SizedBox(height: 6),
                                Text(
                                  context.tr('اللقب هيظهر جوّه النقاش'),
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: c.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: c.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    ImpactPicker(
                      key: ValueKey(target.key),
                      target: target,
                      compact: true,
                    ),
                    if (onAuthor != null)
                      TextButton(
                        key: ValueKey('impact-history-author-${target.key}'),
                        onPressed: onAuthor,
                        child: Text(context.tr('اعرض اللقب والمشاركات')),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
