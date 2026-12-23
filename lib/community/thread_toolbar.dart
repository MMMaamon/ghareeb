part of 'entry_card.dart';

typedef _ReplyQuery = ({String text, ReplyFilter filter});
typedef _ReplyChoice = ({String id, String author, _ReplyQuery query});

extension on _ReplyQuery {
  List<Entry> results(Community board, String id, _ReplyOrder order) =>
      findReplies(
        board,
        id,
        query: text,
        filter: filter,
        newestFirst: order == _ReplyOrder.newest,
      );
}

extension on _ReplyChoice {
  bool available(Community? board, String thread) {
    final row = board?.entries[id];
    if (board == null ||
        row == null ||
        row.parent != thread ||
        row.authorId != author) {
      return false;
    }
    return replyMatcher(board, thread, query: query.text, filter: query.filter)(
      row,
    );
  }
}

/// Switching between the two toolbars preserves the reading viewport.
class _ThreadToolbar extends ConsumerStatefulWidget {
  const _ThreadToolbar({
    required this.scope,
    required this.hasReplies,
    required this.order,
    required this.focus,
    required this.query,
    required this.onPick,
    required this.onEndSearch,
    required this.onUnread,
    required this.onPeople,
    required this.onTop,
    required this.onRefresh,
  });

  final _ThreadScope scope;
  final bool hasReplies;
  final _ReplyOrder order;
  final String? focus;
  final _ReplyQuery? query;
  final void Function(String, _ReplyQuery) onPick;
  final ValueChanged<Entry> onUnread;
  final VoidCallback onEndSearch, onPeople, onTop, onRefresh;

  @override
  ConsumerState<_ThreadToolbar> createState() => _ThreadToolbarState();
}

class _ThreadToolbarState extends ConsumerState<_ThreadToolbar> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_shortcut);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_shortcut);
    super.dispose();
  }

  bool _shortcut(KeyEvent event) {
    if (!isSearchShortcut(event) ||
        !widget.hasReplies ||
        !canOpenPage(context)) {
      return false;
    }
    _open();
    return true;
  }

  Future<void> _open() async {
    if (!mounted || !canOpenPage(context) || !widget.hasReplies) return;
    final scope = widget.scope;
    if (scope.read(ref) == null) return;
    final order = widget.order;
    final query = widget.query;
    final picked = await showPageSheet<_ReplyChoice>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) =>
          _ReplySearchSheet(scope: scope, order: order, initial: query),
    );
    if (!mounted || picked == null || scope.id != widget.scope.id) return;
    _pick(scope, picked);
  }

  // Re-resolve the visible row after the sheet closes and on each step.
  void _pick(_ThreadScope scope, _ReplyChoice choice) {
    if (!mounted || !canOpenPage(context) || widget.scope.id != scope.id) {
      return;
    }
    if (!choice.available(scope.read(ref), scope.id)) return;
    widget.onPick(choice.id, choice.query);
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final query = widget.query;
    if (query != null) {
      final board = scope.read(ref);
      final hits = board == null
          ? const <Entry>[]
          : query.results(board, scope.id, widget.order);
      final index = hits.indexWhere((e) => e.id == widget.focus);
      if (index >= 0) {
        void step(int next) {
          if (!mounted ||
              widget.query != query ||
              widget.focus != hits[index].id) {
            return;
          }
          final hit = hits[next];
          _pick(scope, (id: hit.id, author: hit.authorId, query: query));
        }

        return _ResultBar(
          index: index,
          total: hits.length,
          query: query,
          onEdit: _open,
          onEnd: widget.onEndSearch,
          onPrevious: index == 0 ? null : () => step(index - 1),
          onNext: index == hits.length - 1 ? null : () => step(index + 1),
        );
      }
    }

    final width = MediaQuery.sizeOf(context).width;
    final colors = Theme.of(context).colorScheme;
    return AppBar(
      primary: false,
      titleSpacing: 6,
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(context.tr('النقاش')),
      ),
      actions: [
        if (widget.hasReplies)
          IconButton(
            key: const ValueKey('thread-search'),
            tooltip: context.tr('بحث في الردود'),
            icon: const Icon(Icons.search_rounded),
            onPressed: _open,
          ),
        _UnreadJump(scope: scope, visit: widget.onUnread),
        if (width >= 640 && MediaQuery.textScalerOf(context).scale(16) < 22)
          TextButton.icon(
            key: const ValueKey('thread-people'),
            onPressed: widget.onPeople,
            icon: const Icon(Icons.people_outline_rounded),
            label: Text(context.tr('المشاركون')),
          )
        else
          IconButton(
            key: const ValueKey('thread-people'),
            tooltip: context.tr('المشاركون في النقاش'),
            onPressed: widget.onPeople,
            icon: Icon(Icons.people_outline_rounded, color: colors.primary),
          ),
        if (widget.hasReplies)
          IconButton(
            tooltip: context.tr('أول النقاش'),
            onPressed: widget.onTop,
            icon: const Icon(Icons.vertical_align_top_rounded),
          ),
        // On narrow phones the full thread can still be pulled to refresh.
        if (width >= 370 || !widget.hasReplies)
          IconButton(
            tooltip: context.tr('تحديث النقاش'),
            onPressed: widget.onRefresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        const SizedBox(width: 4),
      ],
    );
  }
}

class _ResultBar extends StatelessWidget {
  const _ResultBar({
    required this.index,
    required this.total,
    required this.query,
    required this.onEdit,
    required this.onEnd,
    required this.onPrevious,
    required this.onNext,
  });
  final int index, total;
  final _ReplyQuery query;
  final VoidCallback onEdit, onEnd;
  final VoidCallback? onPrevious, onNext;

  @override
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    final count = context.tr('{0} من {1}', [
      local.formatDecimal(index + 1),
      local.formatDecimal(total),
    ]);
    final name = query.text.trim().isEmpty
        ? query.filter.label
        : query.text.trim();
    final wide = MediaQuery.sizeOf(context).width >= 470;
    final c = Theme.of(context).colorScheme;
    return AppBar(
      primary: false,
      titleSpacing: 2,
      title: Semantics(
        liveRegion: true,
        child: TextButton(
          key: const ValueKey('thread-search-edit'),
          style: TextButton.styleFrom(
            backgroundColor: c.surfaceContainerLow,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          onPressed: onEdit,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_rounded,
                size: 20,
                semanticLabel: context.tr('تعديل البحث'),
              ),
              const SizedBox(width: 6),
              if (wide) ...[
                Flexible(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    count,
                    key: const ValueKey('thread-search-count'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        IconButton(
          key: const ValueKey('thread-search-previous'),
          tooltip: context.tr('النتيجة السابقة'),
          onPressed: onPrevious,
          icon: const Icon(Icons.keyboard_arrow_up_rounded),
        ),
        IconButton(
          key: const ValueKey('thread-search-next'),
          tooltip: context.tr('النتيجة التالية'),
          onPressed: onNext,
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
        ),
        IconButton(
          key: const ValueKey('thread-search-end'),
          tooltip: context.tr('إنهاء البحث'),
          onPressed: onEnd,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }
}
