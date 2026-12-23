part of 'network.dart';

/// Manual, bounded reading. Remember just the post identifier. A withdrawal,
/// block or change in the author's ordering must never swap in another turn.
class _StoryReader extends ConsumerStatefulWidget {
  const _StoryReader({required this.person, required this.hidden, this.start});
  final String person;
  final bool hidden;
  final String? start;

  @override
  ConsumerState<_StoryReader> createState() => _StoryReaderState();
}

class _StoryReaderState extends ConsumerState<_StoryReader> {
  late final String? viewer = ref.read(liveProvider).me?.id;
  late bool hidden = widget.hidden;
  late String? current =
      widget.start ??
      _picksFor(ref.read(liveProvider), widget.person).firstOrNull?.post;
  bool revoked = false;
  double drag = 0;

  bool available(LiveState s) {
    if (viewer == null ||
        s.me?.id != viewer ||
        s.board?.members[widget.person] == null ||
        !_picksFor(s, widget.person).any((p) => p.post == current)) {
      revoked = true;
    }
    return !revoked;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveProvider, (_, next) {
      available(next);
    });
    final state = ref.watch(liveProvider);
    final board = state.board;
    final author = board?.members[widget.person];
    final entry = board?.entries[current];
    final back = BackButton(
      key: const ValueKey('story-back'),
      onPressed: () => closePage<void>(context),
    );
    if (!_community72(ref) ||
        !available(state) ||
        board == null ||
        author == null ||
        entry == null ||
        entry.authorId != widget.person) {
      return Scaffold(
        appBar: AppBar(leading: back),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(context.tr('المشاركة دي مبقتش متاحة.')),
            ),
          ),
        ),
      );
    }
    final picks = _picksFor(state, widget.person);
    final index = picks.indexWhere((p) => p.post == entry.id);
    final selected = picks[index];
    final own = viewer == author.id;
    final c = Theme.of(context).colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    void step(int delta) {
      final i = index + delta;
      if (!canOpenPage(context) ||
          i < 0 ||
          i >= picks.length ||
          current != entry.id ||
          !available(ref.read(liveProvider))) {
        return;
      }
      final next = picks[i].post;
      if (_picksFor(
        ref.read(liveProvider),
        author.id,
      ).any((p) => p.post == next)) {
        setState(() => current = next);
      }
    }

    return Scaffold(
      key: const ValueKey('story-reader'),
      appBar: AppBar(
        leading: back,
        titleSpacing: 0,
        title: hidden
            ? Text(
                context.tr('من مواقفه'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              )
            : InkWell(
                key: const ValueKey('story-profile'),
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  if (available(ref.read(liveProvider))) {
                    _profile(context, author.id, revealed: true);
                  }
                },
                child: SizedBox(
                  height: 48,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PersonaAvatar(index: author.avatar, size: 34),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          author.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
        actions: [
          if (!own || hidden)
            IconButton(
              key: const ValueKey('story-reveal'),
              tooltip: hidden
                  ? context.tr('إظهار اللقب')
                  : context.tr('إخفاء اللقب'),
              icon: Icon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () => setState(() => hidden = !hidden),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 630),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (_) => drag = 0,
              onHorizontalDragUpdate: (d) => drag += d.delta.dx,
              onHorizontalDragEnd: (d) {
                final speed = d.velocity.pixelsPerSecond.dx;
                if (drag.abs() < 45 && speed.abs() < 320) return;
                final forward = drag.abs() >= 45 ? drag > 0 : speed > 0;
                step(forward == rtl ? 1 : -1);
              },
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    child: Row(
                      children: [
                        for (var i = 0; i < picks.length; i++)
                          Expanded(
                            child: Container(
                              height: 5,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: i == index
                                    ? c.primary
                                    : c.outlineVariant,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey('story-scroll-${entry.id}'),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: _StoryPage(
                        entry: entry,
                        source:
                            board.entries[entry.replyTo ??
                                entry.parent ??
                                entry.quoteId],
                        pick: selected,
                        hidden: hidden,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 14,
                    ),
                    child: Row(
                      children: [
                        IconButton.filledTonal(
                          key: const ValueKey('story-prev'),
                          tooltip: context.tr('الموقف السابق'),
                          icon: const Icon(Icons.arrow_back_rounded),
                          onPressed: index == 0 ? null : () => step(-1),
                        ),
                        Expanded(
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              context.tr('موقف {0} من {1}', [
                                index + 1,
                                picks.length,
                              ]),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: c.onSurfaceVariant,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          key: const ValueKey('story-next'),
                          tooltip: context.tr('الموقف التالي'),
                          icon: const Icon(Icons.arrow_forward_rounded),
                          onPressed: index == picks.length - 1
                              ? null
                              : () => step(1),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StoryPage extends StatelessWidget {
  const _StoryPage({
    required this.entry,
    required this.source,
    required this.pick,
    required this.hidden,
  });
  final Entry entry;
  final Entry? source;
  final StoryPick pick;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final compact =
        MediaQuery.textScalerOf(context).scale(16) > 19 ||
        MediaQuery.sizeOf(context).width < 360;
    Widget inset(String label, String body, {bool quote = false}) => Container(
      decoration: BoxDecoration(
        color: quote
            ? c.surfaceContainerLow
            : c.primaryContainer.withValues(alpha: .46),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              color: c.primary,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            textDirection: contentDirection(body, null),
            maxLines: quote ? 4 : null,
            overflow: quote ? TextOverflow.ellipsis : null,
            style: TextStyle(
              fontSize: 16,
              color: c.onSurfaceVariant,
              height: 1.65,
            ),
          ),
        ],
      ),
    );
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: [c.surface, c.primaryContainer.withValues(alpha: .75)],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.parent == null
                            ? context.tr('منشور')
                            : context.tr('الردّ'),
                        style: TextStyle(color: c.onSurfaceVariant),
                      ),
                      Text(
                        pick.lens.label,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: c.primary,
                          fontSize: compact ? 21 : 24,
                        ),
                      ),
                      Text(
                        _age(context, entry.created),
                        style: TextStyle(
                          fontSize: 13,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: compact ? 70 : 122,
                  height: compact ? 60 : 84,
                  child: _lensScene(pick.lens),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (entry.passage != null)
                  _PassageQuote(entry, hidden: hidden)
                else if (source case final previous?) ...[
                  inset(
                    entry.parent == null
                        ? context.tr('منشور')
                        : context.tr('سياق الردّ'),
                    previous.body,
                    quote: true,
                  ),
                  const SizedBox(height: 8),
                ],
                _EntryWords(
                  entry,
                  child: Text(
                    entry.body,
                    key: ValueKey('story-body-${entry.id}'),
                    textDirection: contentDirection(entry.body, null),
                    style: TextStyle(
                      fontSize: compact ? 17 : 19,
                      height: 1.75,
                      color: c.onSurface,
                    ),
                  ),
                ),
                if (pick.note.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  inset(context.tr('سبب اختياري'), pick.note),
                ],
                const Divider(height: 28),
                _StoryInteractions(entry: entry, hidden: hidden),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
