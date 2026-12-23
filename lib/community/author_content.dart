part of 'author.dart';

class _Selection extends StatelessWidget {
  const _Selection({
    required this.current,
    required this.choose,
    required this.counts,
  });
  final Map<_Filter, int> counts;
  final _Filter current;
  final ValueChanged<_Filter> choose;
  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final filter in _Filter.values)
            Expanded(
              flex: filter == _Filter.posts ? 4 : 3,
              child: _FilterButton(
                filter: filter,
                count: counts[filter]!,
                active: filter == current,
                onPressed: () => choose(filter),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.filter,
    required this.count,
    required this.active,
    required this.onPressed,
  });

  final _Filter filter;
  final int count;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      selected: active,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? c.primary : c.outlineVariant,
              width: active ? 3 : 1,
            ),
          ),
        ),
        child: TextButton(
          key: ValueKey('author-${filter.name}'),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            foregroundColor: active ? c.primary : c.onSurfaceVariant,
          ),
          onPressed: onPressed,
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 3,
            children: [
              Text(
                filter.label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: active ? c.primaryContainer : c.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                child: Text(
                  MaterialLocalizations.of(context).formatDecimal(count),
                  key: ValueKey('author-count-${filter.name}'),
                  style: TextStyle(
                    color: active ? c.onPrimaryContainer : c.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Topics extends StatelessWidget {
  const _Topics(this.available, this.active, this.choose);
  final Set<String> available;
  final String? active;
  final ValueChanged<String?> choose;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Wrap(
        spacing: 6,
        children: [
          for (final id in <String?>[
            null,
            ...topics.keys.where(available.contains),
          ])
            Semantics(
              selected: active == id,
              child: TextButton.icon(
                key: ValueKey(
                  id == null ? 'author-topics-all' : 'author-topic-$id',
                ),
                onPressed: () => choose(id == active ? null : id),
                style: TextButton.styleFrom(
                  backgroundColor: active == id
                      ? c.primary
                      : c.surfaceContainerLow,
                  foregroundColor: active == id ? c.onPrimary : c.onSurface,
                  shape: const StadiumBorder(),
                  minimumSize: const Size(48, 36),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                ),
                icon: Icon(
                  id == null ? Icons.grid_view_rounded : topics[id]!.icon,
                  size: 16,
                  color: id != null && id != active
                      ? topicInk(context, topics[id]!)
                      : null,
                ),
                label: Text(
                  id == null ? context.tr('كل المواضيع') : topics[id]!.label,
                  style: const TextStyle(fontSize: 13, height: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Excerpt extends StatelessWidget {
  const _Excerpt({
    required this.entry,
    required this.avatar,
    required this.parent,
    required this.first,
    required this.last,
    required this.open,
  });
  final Entry entry;
  final int avatar;
  final Entry? parent;
  final bool first, last;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[(parent ?? entry).topic];
    final color = topic == null ? c.primary : topicInk(context, topic);
    final label = parent != null
        ? context.tr('ردّ')
        : entry.kind == 'ask'
        ? context.tr('سؤال')
        : context.tr('حكاية');
    final icon = parent != null
        ? Icons.reply_rounded
        : entry.kind == 'ask'
        ? Icons.help_outline_rounded
        : Icons.edit_note_rounded;
    return Semantics(
      button: true,
      hint: parent == null
          ? context.tr('افتح النقاش')
          : context.tr('شوف الردّ في النقاش'),
      child: InkWell(
        key: ValueKey('author-entry-${entry.id}'),
        onTap: open,
        child: Stack(
          children: [
            if (!first || !last)
              PositionedDirectional(
                start: 31,
                top: first ? 34 : 0,
                bottom: 0,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ColoredBox(
                    color: c.outlineVariant,
                    child: SizedBox(
                      width: 2,
                      height: last ? 34 : double.infinity,
                    ),
                  ),
                ),
              ),
            PositionedDirectional(
              start: 15,
              top: 14,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  shape: BoxShape.circle,
                ),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: .11),
                  ),
                  child: Icon(icon, size: 19, color: color),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(60, 9, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              topic == null
                                  ? label
                                  : context.tr('{0} في {1}', [
                                      label,
                                      topic.label,
                                    ]),
                              style: TextStyle(
                                color: color,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              elapsed(entry.created),
                              style: TextStyle(
                                color: c.onSurfaceVariant,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 15,
                        color: c.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ReadingBody(
                    entry: entry,
                    builder: (value, expanded) => entry.illustrated
                        ? PostArtwork.fromText(
                            avatar: avatar,
                            topic: entry.topic,
                            text: value,
                            maxBodyLines: expanded ? null : 5,
                            compact: true,
                          )
                        : Text(
                            value,
                            maxLines: expanded ? null : 5,
                            overflow: expanded ? null : TextOverflow.ellipsis,
                            style: const TextStyle(height: 1.63, fontSize: 16),
                          ),
                  ),
                  if (parent case final root?) ...[
                    const SizedBox(height: 9),
                    Container(
                      decoration: BoxDecoration(
                        color: c.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Icon(
                              Icons.forum_outlined,
                              size: 16,
                              color: c.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: ReadingBody(
                              entry: root,
                              compact: true,
                              builder: (value, _) => Text(
                                value.split('\n').first,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.onSurfaceVariant,
                                  height: 1.6,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 17),
                  if (!last) const Divider(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
