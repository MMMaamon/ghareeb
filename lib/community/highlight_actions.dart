part of 'highlights.dart';

class _Step extends StatelessWidget {
  const _Step({
    required super.key,
    required this.icon,
    required this.action,
    required this.label,
  });
  final IconData icon;
  final VoidCallback? action;
  final String label;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    style: IconButton.styleFrom(
      minimumSize: const Size.square(48),
      backgroundColor: Colors.white12,
      foregroundColor: Colors.white,
      disabledForegroundColor: Colors.white30,
    ),
    icon: Icon(icon),
    onPressed: action,
  );
}

class _HighlightActions extends ConsumerStatefulWidget {
  const _HighlightActions({
    required super.key,
    required this.post,
    required this.count,
    required this.available,
    required this.open,
    required this.previous,
    required this.next,
  });

  final Entry post;
  final int count;
  final bool Function() available;
  final VoidCallback open;
  final VoidCallback? previous, next;

  @override
  ConsumerState<_HighlightActions> createState() => _HighlightActionsState();
}

class _HighlightActionsState extends ConsumerState<_HighlightActions> {
  bool editing = false;
  String? confirmation;

  Future<void> reply() async {
    if (!mounted || editing || !widget.available()) return;
    editing = true;
    try {
      if (confirmation != null) setState(() => confirmation = null);
      final sent = await compose(context, parent: widget.post);
      if (!mounted || !sent || !widget.available()) return;
      final scope = ProviderScope.containerOf(context, listen: false);
      setState(() => confirmation = replyConfirmation(scope));
    } finally {
      editing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(
      draftsProvider.select((d) => d.containsKey(widget.post.id)),
    );
    final label = draft ? context.tr('كمّل ردّك') : context.tr('اكتب ردّك');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (confirmation case final status?)
          Semantics(
            // Keep the status separate from the modal and its navigation on web.
            container: true,
            liveRegion: true,
            excludeSemantics: true,
            label: status,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                status,
                key: const ValueKey('highlight-sent'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        Row(
          children: [
            _Step(
              key: const ValueKey('highlight-previous'),
              label: context.tr('الشخصية السابقة'),
              icon: Icons.arrow_back_rounded,
              action: widget.previous,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final compact =
                      box.maxWidth < MediaQuery.textScalerOf(context).scale(85);
                  return FilledButton(
                    key: const ValueKey('highlight-reply'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 50),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 6,
                      ),
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xff251a47),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: reply,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          draft ? Icons.edit_note_rounded : Icons.reply_rounded,
                          size: 23,
                          semanticLabel: compact ? label : null,
                        ),
                        if (!compact) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 6),
            Semantics(
              label: context.tr('افتح النقاش، عدد الردود {0}', [widget.count]),
              excludeSemantics: true,
              button: true,
              onTap: widget.open,
              child: Tooltip(
                message: context.tr('افتح النقاش'),
                child: TextButton(
                  key: const ValueKey('highlight-thread'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(48, 50),
                    backgroundColor: Colors.white12,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: widget.open,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.chat_bubble_outline_rounded, size: 21),
                      if (MediaQuery.textScalerOf(context).scale(14) < 23) ...[
                        const SizedBox(width: 5),
                        Text(
                          widget.count > 99 ? '99+' : '${widget.count}',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            _Step(
              key: const ValueKey('highlight-next'),
              label: context.tr('الشخصية التالية'),
              icon: Icons.arrow_forward_rounded,
              action: widget.next,
            ),
          ],
        ),
      ],
    );
  }
}

class _LatestReply extends StatelessWidget {
  const _LatestReply({
    required this.reply,
    required this.author,
    required this.onTap,
  });
  final Entry reply;
  final Member author;
  final VoidCallback onTap;
  static final whitespace = RegExp(r'\s+');

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        hint: context.tr('افتح الردّ في النقاش'),
        child: InkWell(
          key: ValueKey('highlight-latest-${reply.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: PersonaAvatar(index: author.avatar, size: 36),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('آخر ردّ · {0}', [author.name]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          height: 1.6,
                        ),
                      ),
                      ReadingBody(
                        entry: reply,
                        compact: true,
                        onDark: true,
                        builder: (value, _) => Text(
                          value.replaceAll(whitespace, ' ').trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xffeae6f6),
                            fontSize: 14,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
