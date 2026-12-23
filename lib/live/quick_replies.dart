part of 'network.dart';

/// A short, bounded expansion of one card. Keep replies to the visible turn
/// separate from direct answers to the original post. Other branches live in
/// the full discussion, where their parent context can be rendered.
class _QuickReplies extends ConsumerStatefulWidget {
  const _QuickReplies({
    required this.root,
    required this.hidden,
    this.turn,
    this.excluded = const {},
    this.onlyTurn = false,
  });
  final Entry root;
  final Entry? turn;
  final bool hidden, onlyTurn;
  final Set<String> excluded;

  @override
  ConsumerState<_QuickReplies> createState() => _QuickRepliesState();
}

class _QuickRepliesState extends ConsumerState<_QuickReplies> {
  int _limit = 0;
  final _speakers = <String, int>{};
  @override
  void didUpdateWidget(_QuickReplies oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.root.id != widget.root.id) _speakers.clear();
    if (oldWidget.root.id != widget.root.id ||
        oldWidget.turn?.id != widget.turn?.id) {
      _limit = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    final root = board?.entries[widget.root.id];
    if (board == null || root == null || root.parent != null) {
      return const SizedBox.shrink();
    }
    final turn = board.entries[widget.turn?.id];
    final responses = <Entry>[], others = <Entry>[];
    final replies = board.replies[root.id] ?? const <Entry>[];
    for (final reply in replies.reversed) {
      if (reply.replyTargetUnavailable ||
          reply.id == turn?.id ||
          reply.topic != root.topic ||
          widget.excluded.contains(reply.id)) {
        continue;
      }
      if (turn != null &&
          turn.parent == root.id &&
          !turn.replyTargetUnavailable &&
          reply.replyTo == turn.id &&
          reply.created.isAfter(turn.created)) {
        responses.add(reply);
      } else if (!widget.onlyTurn && reply.replyTo == null) {
        others.add(reply);
      }
    }
    final count = responses.length + others.length;
    if (count == 0) return const SizedBox.shrink();
    final palette = Theme.of(context).colorScheme;
    final shown = _limit > 0;
    // Speaker numbers belong to this discussion, not to a public identity.
    // Assign in thread order and leave earlier numbers intact on withdrawal.
    if (shown && widget.hidden) {
      for (final e in replies) {
        if (e.authorId != root.authorId && e.authorId != board.me?.id) {
          _speakers.putIfAbsent(e.authorId, () => _speakers.length + 1);
        }
      }
    }
    String? caption(Entry entry) {
      if (!widget.hidden || entry.authorId == board.me?.id) return null;
      if (entry.authorId == root.authorId) return context.tr('صاحب النقاش');
      final number = MaterialLocalizations.of(
        context,
      ).formatDecimal(_speakers[entry.authorId]!);
      return context.tr('مشارك {0}', [number]);
    }

    Widget heading(String text) => Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 6, 4, 8),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: palette.onSurfaceVariant,
          fontSize: 14,
          height: 1.55,
        ),
      ),
    );
    Widget line(Entry e) => Container(
      key: ValueKey('live-quick-turn-${e.id}'),
      margin: const EdgeInsetsDirectional.only(start: 6, bottom: 14),
      padding: const EdgeInsetsDirectional.only(start: 12),
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(color: palette.primaryContainer, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MemberBar(
            memberId: e.authorId,
            maskedLabel: caption(e),
            time: e.created,
            fromEntry: e,
            hidden: widget.hidden,
          ),
          if (e.outcome case final result?) _OutcomeLabel(result),
          if (e.understanding case final intent?
              when _understandingIndex(board).contains(e.id))
            Text(
              intent.label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: palette.primary,
                height: 1.6,
              ),
            ),
          if (e.publicEffect case final kind?
              when _effectIndex(board).byReply.containsKey(e.id))
            _EffectStamp(kind, small: true),
          if (e.checkIn case final intent?
              when _careIndex(board).contains(e.id))
            _CareTag(intent),
          if (e.passage != null)
            _PassageQuote(e, hidden: widget.hidden, compact: true),
          if (e.move case final move?) _MoveLabel(move),
          if (e.replyStyle case final style?) _StyleLine(style),
          InkWell(
            key: ValueKey('live-quick-read-${e.id}'),
            onTap: () => _thread(context, e.id, hidden: widget.hidden),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: _EntryWords(
                e,
                child: e.heard != null
                    ? _HeardWords(e, compact: true)
                    : e.isVoice
                    ? _VoiceText(e, compact: true)
                    : e.ground != null && _groundIndex(board).contains(e.id)
                    ? _GroundText(e, compact: true)
                    : Text(
                        e.body,
                        textDirection: contentDirection(e.body, null),
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, height: 1.7),
                      ),
              ),
            ),
          ),
          _EntryActions(entryId: e.id, inThread: true, hidden: widget.hidden),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton.icon(
          key: ValueKey('live-quick-${root.id}'),
          onPressed: () => setState(() => _limit = shown ? 0 : 3),
          icon: Icon(
            shown ? Icons.expand_less_rounded : Icons.expand_more_rounded,
          ),
          label: Text(
            shown
                ? context.tr('إخفاء الردود الإضافية')
                : context.tr('شوف ردود أكتر'),
          ),
        ),
        if (shown) ...[
          if (responses.isNotEmpty) ...[
            heading(context.tr('ردود على الكلام ده')),
            for (final reply in responses.take(_limit)) line(reply),
          ],
          if (others.isNotEmpty && _limit > responses.length) ...[
            heading(context.tr('ردود تانية على الموقف')),
            for (final reply in others.take(_limit - responses.length))
              line(reply),
          ],
          if (_limit < count && _limit < 9)
            TextButton(
              key: ValueKey('live-quick-more-${root.id}'),
              onPressed: () => setState(() => _limit += 3),
              child: Text(context.tr('عرض المزيد من الردود')),
            )
          else if (_limit < count ||
              replies.length >
                  count + (turn == null ? 0 : 1) + widget.excluded.length)
            TextButton(
              onPressed: () => _thread(context, root.id, hidden: widget.hidden),
              child: Text(context.tr('شوف باقي النقاش')),
            ),
        ],
      ],
    );
  }
}
