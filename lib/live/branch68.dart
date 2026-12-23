part of 'network.dart';

/// Follow a single chain of direct replies. Siblings never read as replies
/// to one another. Keep a reader's explicit choice across snapshot refreshes.
class _BranchIndex68 {
  _BranchIndex68(this.board, this.root) {
    final visible = _circleIndex(board);
    if (!visible.visible(root.id) || root.parent != null) return;
    final view = _LiveDiscussion(board, root, {});
    entries[root.id] = root;
    // Board replies are oldest first. A hidden/malformed intermediate turn
    // also removes its descendants, including from the fork picker.
    for (final row in view.turns) {
      final target = row.replyTo == null ? root : view.parents[row.id];
      if (target == null ||
          !entries.containsKey(target.id) ||
          !visible.visible(row.id) ||
          view.lostUnderstanding(row) ||
          view.lostGround(row) ||
          view.lostCare(row) ||
          view.lostEffect(row)) {
        continue;
      }
      entries[row.id] = row;
      (children[target.id] ??= []).add(row);
    }
  }

  final Community board;
  final Entry root;
  final entries = <String, Entry>{};
  final children = <String, List<Entry>>{};

  List<Entry> through(Entry focus) {
    if (!entries.containsKey(focus.id) || !_circleAnchorMatches(board, focus)) {
      return const [];
    }
    final upward = [entries[focus.id]!];
    while (upward.last.parent != null) {
      upward.add(entries[upward.last.replyTo ?? root.id]!);
    }
    final path = upward.reversed.toList();
    while (children.containsKey(path.last.id)) {
      final options = children[path.last.id]!;
      // Prefer a conversation that continued over a standalone comment.
      // Chronology breaks ties; reactions and popularity never enter here.
      path.add(
        options.lastWhere(
          (e) => children.containsKey(e.id),
          orElse: () => options.last,
        ),
      );
    }
    return path;
  }
}

Future<void> _openBranch68(
  BuildContext context,
  String entryId, {
  required bool hidden,
}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  final board = state.board;
  final viewer = board?.me?.id;
  final entry = board?.entries[entryId];
  if (viewer == null ||
      board == null ||
      entry == null ||
      !state.signedIn ||
      !_scopeCommunity72(scope)) {
    return;
  }
  final root = board.entries[entry.parent ?? entry.id];
  if (root == null || _BranchIndex68(board, root).through(entry).isEmpty) {
    return;
  }
  await pushPage<void>(
    context,
    (_) => _BranchPage68(
      viewer: viewer,
      anchor: entry,
      root: root,
      hidden: hidden,
    ),
    private: true,
  );
}

class _BranchPage68 extends ConsumerStatefulWidget {
  const _BranchPage68({
    required this.viewer,
    required this.anchor,
    required this.root,
    required this.hidden,
  });
  final String viewer;
  final Entry anchor, root;
  final bool hidden;

  @override
  ConsumerState<_BranchPage68> createState() => _BranchPage68State();
}

class _BranchPage68State extends ConsumerState<_BranchPage68> {
  late Entry _focus = widget.anchor;
  final _speakers = <String, int>{};
  bool _revoked = false;

  _BranchIndex68? _read(LiveState state) {
    final b = state.board;
    if (_revoked ||
        !state.signedIn ||
        b == null ||
        b.me?.id != widget.viewer ||
        !_circleAnchorMatches(b, widget.root) ||
        !_circleAnchorMatches(b, widget.anchor) ||
        !_circleAnchorMatches(b, _focus)) {
      _revoked = true;
      return null;
    }
    final index = _BranchIndex68(b, b.entries[widget.root.id]!);
    if (!index.entries.containsKey(_focus.id) ||
        !index.entries.containsKey(widget.anchor.id)) {
      _revoked = true;
      return null;
    }
    return index;
  }

  String _name(BuildContext context, Community b, Entry entry) {
    if (entry.authorId == widget.viewer) return context.tr('أنت');
    if (!widget.hidden) return b.members[entry.authorId]!.name;
    if (entry.authorId == widget.root.authorId) {
      return context.tr('صاحب النقاش');
    }
    final n = _speakers.putIfAbsent(entry.authorId, () => _speakers.length + 1);
    return context.tr('مشارك {0}', [
      MaterialLocalizations.of(context).formatDecimal(n),
    ]);
  }

  _BranchIndex68? _current(Entry item) {
    if (!mounted || !canOpenPage(context) || !_readCommunity72(ref)) {
      return null;
    }
    final index = _read(ref.read(liveProvider));
    if (index == null ||
        !index.entries.containsKey(item.id) ||
        !_circleAnchorMatches(index.board, item)) {
      return null;
    }
    return index;
  }

  Future<void> _choose(Entry parent, Entry selected) async {
    if (_current(parent) == null) return;
    final next = await showPageSheet<Entry>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 640),
      showDragHandle: true,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final index = _read(ref.watch(liveProvider));
          if (index == null ||
              !_circleAnchorMatches(index.board, parent) ||
              index.children[parent.id] == null) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(context.tr('المشاركة دي مبقتش متاحة.')),
              ),
            );
          }
          final options = index.children[parent.id]!.reversed.toList();
          final c = Theme.of(context).colorScheme;
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .7,
              ),
              child: ListView.builder(
                key: const ValueKey('branch-choices'),
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
                itemCount: options.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        context.tr('اختار ردّ وكمّل الحوار من عنده'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    );
                  }
                  final reply = options[i - 1];
                  final on = reply.id == selected.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      borderRadius: BorderRadius.circular(16),
                      color: on
                          ? Color.alphaBlend(
                              c.primary.withValues(alpha: .09),
                              c.surface,
                            )
                          : c.surfaceContainerLow,
                      child: ListTile(
                        key: ValueKey('branch-choose-${reply.id}'),
                        selected: on,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        onTap: () => closePage(context, reply),
                        title: Text(
                          _name(context, index.board, reply),
                          style: TextStyle(
                            color: c.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: _EntryWords(
                          reply,
                          child: Text(
                            reply.body,
                            textDirection: contentDirection(reply.body, null),
                            style: TextStyle(
                              color: c.onSurface,
                              fontSize: 16,
                              height: 1.6,
                            ),
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        trailing: on
                            ? Icon(Icons.check_circle_rounded, color: c.primary)
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
    if (next == null || selected.id == next.id) return;
    final index = _current(parent);
    if (index == null ||
        !_circleAnchorMatches(index.board, next) ||
        index.children[parent.id]?.any((e) => e.id == next.id) != true) {
      return;
    }
    setState(() => _focus = next);
  }

  // A new answer to an earlier turn may take a different path. Keep the
  // writer's own reply visible on return from the composer, even if a
  // sibling has a longer conversation. Refreshes alone never move the focus.
  void _followMyReply(LiveState? previous, LiveState current) {
    final before = previous?.board;
    final after = current.board;
    if (before == null ||
        after == null ||
        identical(before, after) ||
        before.me?.id != widget.viewer ||
        after.me?.id != widget.viewer) {
      return;
    }
    final reply = after.replies[widget.root.id]?.reversed
        .where(
          (e) =>
              e.authorId == widget.viewer && !before.entries.containsKey(e.id),
        )
        .firstOrNull;
    if (reply == null) return;
    final target = before.entries[reply.replyTo ?? widget.root.id];
    if (target == null || !_circleAnchorMatches(after, target)) return;
    final index = _read(current);
    if (index == null || !index.entries.containsKey(reply.id)) return;
    final priorRoot = before.entries[widget.root.id];
    if (priorRoot == null) return;
    final prior = _BranchIndex68(before, priorRoot);
    if (prior.through(_focus).any((e) => e.id == target.id)) {
      _focus = reply;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveProvider, _followMyReply);
    final index = !_community72(ref) ? null : _read(ref.watch(liveProvider));
    final path = index?.through(_focus) ?? const <Entry>[];
    final first = <String, String>{};
    for (final turn in path) {
      first.putIfAbsent(turn.authorId, () => turn.id);
      if (turn.authorId != widget.viewer &&
          turn.authorId != widget.root.authorId) {
        _speakers.putIfAbsent(turn.authorId, () => _speakers.length + 1);
      }
    }
    return Scaffold(
      key: const ValueKey('branch-reader'),
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(context.tr('الحوار خطوة بخطوة')),
        ),
        actions: [
          if (path.isNotEmpty)
            IconButton(
              key: const ValueKey('branch-full'),
              tooltip: context.tr('افتح النقاش كامل'),
              icon: const Icon(Icons.forum_outlined),
              onPressed: () {
                if (_current(_focus) != null) {
                  _thread(context, _focus.id, hidden: widget.hidden);
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: index == null || path.isEmpty
            ? Center(
                child: Text(
                  context.tr('المشاركة دي مبقتش متاحة.'),
                  key: const ValueKey('branch-unavailable'),
                ),
              )
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 710),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 28),
                    itemCount: path.length,
                    itemBuilder: (context, i) =>
                        _step(context, index, path, first, i),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _step(
    BuildContext context,
    _BranchIndex68 index,
    List<Entry> path,
    Map<String, String> first,
    int i,
  ) {
    final c = Theme.of(context).colorScheme;
    final e = path[i];
    final previous = i == 0 ? null : path[i - 1];
    final host = e.authorId == index.root.authorId;
    final accent = host ? c.tertiary : c.primary;
    final back =
        previous != null &&
        previous.authorId != e.authorId &&
        first[e.authorId] != e.id;
    final choices = index.children[e.id];
    final label = previous == null
        ? topics[e.topic]?.label
        : previous.authorId == e.authorId
        ? context.tr('كمّل كلامه')
        : previous.authorId == widget.viewer
        ? context.tr('ردّ على كلامك')
        : context.tr('ردّ على {0}', [_name(context, index.board, previous)]);
    final active = e.id == _focus.id;
    return Padding(
      key: ValueKey('branch-step-${e.id}'),
      padding: EdgeInsetsDirectional.only(
        start: host ? 0 : 10,
        end: host ? 10 : 0,
        bottom: 10,
      ),
      child: Material(
        color: host
            ? Color.alphaBlend(accent.withValues(alpha: .045), c.surface)
            : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: active ? accent : c.outlineVariant,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _speaker(context, index.board, e, host, back, label, accent),
              if (e.passage != null)
                _PassageQuote(e, hidden: widget.hidden, compact: true),
              if (e.quoteId != null)
                _SourceQuote(story: e, hidden: widget.hidden),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: _CircleWords(e),
              ),
              _EntryActions(
                entryId: e.id,
                hidden: widget.hidden,
                inThread: true,
              ),
              if (choices != null && choices.length > 1) ...[
                Divider(height: 1, color: c.outlineVariant),
                TextButton.icon(
                  key: ValueKey('branch-fork-${e.id}'),
                  icon: const Icon(Icons.alt_route_rounded, size: 20),
                  label: Text(
                    context.tr('ردود تانية على الكلام ده'),
                    textAlign: TextAlign.center,
                  ),
                  onPressed: () => _choose(e, path[i + 1]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _speaker(
    BuildContext context,
    Community board,
    Entry e,
    bool host,
    bool back,
    String? label,
    Color accent,
  ) {
    final c = Theme.of(context).colorScheme;
    return InkWell(
      key: ValueKey('branch-person-${e.id}'),
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        if (_current(e) != null) {
          _profile(context, e.authorId, revealed: !widget.hidden, fromEntry: e);
        }
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            if (!widget.hidden)
              PersonaAvatar(index: board.members[e.authorId]!.avatar, size: 42)
            else
              SizedBox(
                width: 46,
                height: 38,
                child: host
                    ? const CharacterScene.listen()
                    : const CharacterScene.invite(),
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _name(context, board, e),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: accent,
                        ),
                      ),
                      if (back)
                        Text(
                          context.tr('رجع للحوار'),
                          style: TextStyle(
                            color: accent,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  if (label != null)
                    Text(
                      label,
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        fontSize: 14,
                        height: 1.55,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.person_search_outlined, color: accent, size: 20),
          ],
        ),
      ),
    );
  }
}
