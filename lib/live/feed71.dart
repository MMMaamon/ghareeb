part of 'network.dart';

/// Use two exact, visible reply edges. Chronological neighbours and siblings
/// never count. The first return is the one that answered this prompt.
final _feedTurnCache71 = Expando<List<_Dialogue>>();

List<_Dialogue> _visibleTurns71(Community board) =>
    _feedTurnCache71[board] ??= _readTurns71(board);

List<_Dialogue> _readTurns71(Community board) {
  final result = <_Dialogue>[];
  final answered = <String>{};
  for (final root in board.threads) {
    if ((board.replies[root.id]?.length ?? 0) < 2) continue;
    final visible = _BranchIndex68(board, root).entries;
    for (final response in visible.values) {
      final prompt = visible[response.replyTo];
      if (prompt == null || prompt.authorId == response.authorId) continue;
      final source = visible[prompt.replyTo ?? prompt.parent];
      if (source == null ||
          source.authorId != response.authorId ||
          !answered.add(prompt.id)) {
        continue;
      }
      result.add((
        root: root,
        source: source,
        prompt: prompt,
        response: response,
      ));
    }
  }
  result.sort((a, b) {
    final t = b.response.created.compareTo(a.response.created);
    return t == 0 ? a.response.id.compareTo(b.response.id) : t;
  });
  return result;
}

/// One card per discussion. A tap switches between actual chains in that
/// discussion without pretending the last reply addressed another comment.
Map<String, List<_Dialogue>> _groupTurns71(Iterable<_Dialogue> turns) {
  final groups = <String, List<_Dialogue>>{};
  for (final d in turns) {
    (groups[d.root.id] ??= []).add(d);
  }
  return groups;
}

class _PickTalk71 extends StatefulWidget {
  const _PickTalk71({
    required super.key,
    required this.rows,
    required this.builder,
  });
  final List<_Dialogue> rows;
  final Widget Function(_Dialogue row, Widget? picker) builder;

  @override
  State<_PickTalk71> createState() => _PickTalkState71();
}

class _PickTalkState71 extends State<_PickTalk71> {
  String? _target;
  @override
  void didUpdateWidget(_PickTalk71 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.rows.any((item) => item.response.id == _target)) _target = null;
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final index = math.max(0, rows.indexWhere((r) => r.response.id == _target));
    final lang = MaterialLocalizations.of(context);
    final selected = rows[index];
    final next = rows.length < 2
        ? null
        : TextButton.icon(
            key: ValueKey('talks71-more-${selected.root.id}'),
            onPressed: () => setState(
              () => _target = rows[(index + 1) % rows.length].response.id,
            ),
            icon: const Icon(Icons.swap_horiz_rounded, size: 19),
            label: Text(
              context.tr('حوار تاني · {0} من {1}', [
                lang.formatDecimal(index + 1),
                lang.formatDecimal(rows.length),
              ]),
            ),
          );
    return widget.builder(selected, next);
  }
}

class _TalkCard71 extends ConsumerWidget {
  const _TalkCard71({
    required this.row,
    required this.picker,
    required this.hidden,
  });
  final _Dialogue row;
  final Widget? picker;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final c = Theme.of(context).colorScheme;
    final root = row.root;
    final subject = topics[root.topic]!;
    final watching = state.watched.contains(root.id);
    Future<void> watch() async {
      if (!canOpenPage(context)) return;
      final s = ref.read(liveProvider);
      final b = s.board;
      if (s.me?.id != state.me?.id ||
          b == null ||
          s.busy ||
          s.offline ||
          !_circleAnchorMatches(b, root) ||
          s.watched.contains(root.id) != watching) {
        return;
      }
      await _act(
        context,
        ref,
        'watch',
        {'post': root.id, 'enabled': !watching},
        success: watching
            ? null
            : context.tr('هتلاقي الردود الجديدة في «النشاط».'),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Paper(
        key: ValueKey('live-dialogue-card-${row.response.id}'),
        padding: const EdgeInsets.fromLTRB(12, 5, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    subject.label,
                    style: TextStyle(
                      color: topicInk(context, subject),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Semantics(
                    toggled: watching,
                    child: TextButton.icon(
                      key: ValueKey('talks71-watch-${root.id}'),
                      onPressed: state.busy || state.offline ? null : watch,
                      icon: Icon(
                        watching
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_none_rounded,
                        size: 18,
                      ),
                      label: Text(
                        watching
                            ? context.tr('إلغاء متابعة النقاش')
                            : context.tr('تابع النقاش'),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            _Words71(row: row, hidden: hidden),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                TextButton.icon(
                  key: ValueKey('live-dialogue-context-${row.response.id}'),
                  onPressed: () => _thread(context, root.id, hidden: hidden),
                  icon: const Icon(Icons.forum_outlined, size: 18),
                  label: Text(context.tr('اقرأ النقاش كامل')),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                  ),
                ),
                if (picker != null)
                  picker!
                else
                  Text(
                    _age(context, row.response.created),
                    style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Position and colour are assigned within this conversation. In masked mode
/// neither the character nor the captions depend on a member's actual avatar.
class _Words71 extends ConsumerWidget {
  const _Words71({
    required this.row,
    required this.hidden,
    this.compact = false,
  });
  final _Dialogue row;
  final bool hidden, compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final board = state.board;
    if (board == null) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final small =
        MediaQuery.sizeOf(context).width < 365 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    final inset = small
        ? 12.0
        : compact
        ? 20.0
        : 32.0;

    Widget bubble(Entry e, {bool other = false, bool last = false}) {
      final accent = other
          ? (c.brightness == Brightness.light
                ? const Color(0xff126755)
                : const Color(0xff8ae2ca))
          : c.primary;
      final mine = e.authorId == state.me?.id;
      final caption = mine
          ? context.tr('أنت')
          : !hidden
          ? board.members[e.authorId]!.name
          : last
          ? context.tr('ردّ نفس الشخص')
          : other
          ? context.tr('الطرف التاني')
          : context.tr('بداية الكلام');
      final canReply = _canDiscussWith(board, e) && !(last && compact);
      final end = Radius.circular(16);
      final start = Radius.circular(4);
      final side = BorderRadiusDirectional.only(
        topStart: other ? end : start,
        topEnd: other ? start : end,
        bottomStart: end,
        bottomEnd: end,
      );
      void reply() {
        final now = ref.read(liveProvider);
        final b = now.board;
        if (b == null ||
            now.me?.id != state.me?.id ||
            now.busy ||
            now.offline ||
            !_circleAnchorMatches(b, row.root) ||
            !_circleAnchorMatches(b, e) ||
            !_canDiscussWith(b, e)) {
          return;
        }
        _composeLive(
          context,
          parent: row.root.id,
          replyTo: e.parent == null ? null : e.id,
        );
      }

      final key = compact ? 'feed71' : 'talks71';
      return Padding(
        padding: EdgeInsetsDirectional.only(
          start: other ? inset : 0,
          end: other ? 0 : inset,
          bottom: 6,
        ),
        child: Material(
          color: Color.alphaBlend(
            accent.withValues(
              alpha: c.brightness == Brightness.dark ? .12 : .068,
            ),
            c.surface,
          ),
          borderRadius: side,
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: ValueKey('$key-person-${e.id}'),
                      onTap: () => _profile(
                        context,
                        e.authorId,
                        revealed: !hidden,
                        fromEntry: e,
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          10,
                          6,
                          4,
                          4,
                        ),
                        child: Row(
                          children: [
                            if (!hidden || mine)
                              ExcludeSemantics(
                                child: PersonaAvatar(
                                  index: board.members[e.authorId]!.avatar,
                                  size: 28,
                                ),
                              )
                            else
                              ExcludeSemantics(
                                child: CharacterPose(
                                  index: other ? 5 : 1,
                                  size: 29,
                                  fallback: '',
                                ),
                              ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                caption,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 11,
                              color: accent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (canReply)
                    TextButton.icon(
                      key: ValueKey('$key-reply-${e.id}'),
                      onPressed: state.busy || state.offline ? null : reply,
                      icon: const Icon(Icons.reply_rounded, size: 18),
                      label: Text(context.tr('ردّ')),
                      style: TextButton.styleFrom(
                        foregroundColor: accent,
                        minimumSize: const Size(48, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                ],
              ),
              InkWell(
                key: ValueKey('live-dialogue-turn-${e.id}'),
                onTap: () => _thread(context, e.id, hidden: hidden),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: _EntryWords(
                    e,
                    child: Text(
                      e.body,
                      maxLines: compact
                          ? 2
                          : last
                          ? 5
                          : 4,
                      overflow: TextOverflow.ellipsis,
                      textDirection: contentDirection(e.body, null),
                      style: TextStyle(
                        fontSize: compact ? 15 : 16,
                        height: 1.6,
                        color: c.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      key: ValueKey(
        compact
            ? 'feed71-words-${row.root.id}'
            : 'talks71-words-${row.root.id}',
      ),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact || row.source.id != row.root.id) bubble(row.source),
        bubble(row.prompt, other: true),
        bubble(row.response, last: true),
      ],
    );
  }
}

class _TalkFilters71 extends StatelessWidget {
  const _TalkFilters71({required this.children, required this.enhanced});
  final List<Widget> children;
  final bool enhanced;

  @override
  Widget build(BuildContext context) {
    final filters = Wrap(spacing: 6, runSpacing: 4, children: children);
    return enhanced
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: filters,
          )
        : filters;
  }
}
