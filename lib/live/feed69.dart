part of 'network.dart';

/// Replies count only when addressed to the writer's question. A conversation
/// between two other participants doesn't close the question for this reader.
List<Entry> _requests69(Community b, List<Entry> threads) {
  final circle = _circleIndex(b);
  final first = <Entry>[], ongoing = <Entry>[];
  for (final e in threads) {
    if (e.authorId == b.me?.id ||
        !circle.visible(e.id) ||
        !(e.invitesMoves ||
            e.intent == PostIntent.advice ||
            e.intent == PostIntent.perspective)) {
      continue;
    }
    final answers = (b.replies[e.id] ?? const <Entry>[]).where(
      (r) =>
          r.replyTo == null &&
          !r.replyTargetUnavailable &&
          circle.visible(r.id) &&
          r.authorId != e.authorId,
    );
    if (answers.any((r) => r.authorId == b.me?.id)) continue;
    (e.hasPeerReply || answers.isNotEmpty ? ongoing : first).add(e);
  }
  return [...first, ...ongoing];
}

class _FeedTabs69 extends StatelessWidget {
  const _FeedTabs69({
    required this.active,
    required this.choose,
    required this.more,
  });
  final _FeedMode? active;
  final ValueChanged<_FeedMode> choose;
  final VoidCallback more;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final labels = [
      ('live-all', context.tr('ليك'), _FeedMode.all),
      ('live-following', context.tr('بتابعهم'), _FeedMode.following),
      // Two doors are enough for a first look. The rest are listed behind the
      // options button, and the open one keeps its place here.
      if (active == _FeedMode.dialogues)
        ('feed-talks71', context.tr('حوارات'), _FeedMode.dialogues),
      if (active == _FeedMode.advice)
        ('feed-waiting69', context.tr('محتاج رأيك'), _FeedMode.advice),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final large = MediaQuery.textScalerOf(context).scale(14) > 16;
        final roomy = box.maxWidth > 480;
        final small = box.maxWidth < 340;
        final compact =
            large &&
            box.maxWidth < 360 &&
            Localizations.localeOf(context).languageCode == 'ar';
        Widget tab(String id, String text, _FeedMode mode) {
          final selected = active == mode;
          return Semantics(
            key: ValueKey(id),
            button: true,
            selected: selected,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => choose(mode),
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 150),
                curve: Curves.easeOutCubic,
                constraints: BoxConstraints(
                  minHeight: 47,
                  minWidth: 45,
                  maxWidth: compact && mode == _FeedMode.advice
                      ? 66
                      : double.infinity,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: compact
                      ? 5
                      : roomy
                      ? 12
                      : small
                      ? 5
                      : 6,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 3,
                      color: selected ? c.primary : Colors.transparent,
                    ),
                  ),
                ),
                child: Center(
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      fontSize: roomy
                          ? 16
                          : small
                          ? 13
                          : 14,
                      color: selected ? c.primary : c.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Material(
          color: Colors.transparent,
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: math.max(0, box.maxWidth - 48),
                    ),
                    child: Row(
                      mainAxisAlignment: large
                          ? MainAxisAlignment.start
                          : MainAxisAlignment.spaceAround,
                      children: [
                        for (final (id, text, mode) in labels)
                          tab(id, text, mode),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('live-feed-options'),
                tooltip: context.tr('اختار اللي حابب تشوفه'),
                onPressed: more,
                icon: Badge(
                  isLabelVisible: !labels.any((row) => active == row.$3),
                  child: const Icon(Icons.tune_rounded, size: 22),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
