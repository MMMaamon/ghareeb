part of 'entry_card.dart';

/// The query is kept in memory only. The result crossing the route boundary
/// contains IDs, never a cached copy of the author's text.
class _ReplySearchSheet extends ConsumerStatefulWidget {
  const _ReplySearchSheet({
    required this.scope,
    required this.order,
    this.initial,
  });

  final _ThreadScope scope;
  final _ReplyOrder order;
  final _ReplyQuery? initial;

  @override
  ConsumerState<_ReplySearchSheet> createState() => _ReplySearchSheetState();
}

class _ReplySearchSheetState extends ConsumerState<_ReplySearchSheet> {
  late final field = TextEditingController(text: widget.initial?.text ?? '');
  late ReplyFilter filter = widget.initial?.filter ?? ReplyFilter.all;
  final scroll = ScrollController();
  final focus = FocusNode();
  bool revoked = false;

  _ReplyQuery get query => (text: field.text, filter: filter);

  @override
  void dispose() {
    scroll.dispose();
    field.dispose();
    focus.dispose();
    super.dispose();
  }

  void change({ReplyFilter? next, bool clear = false}) {
    if (scroll.hasClients) scroll.jumpTo(0);
    if (clear) {
      field.clear();
      focus.requestFocus();
    }
    setState(() => filter = next ?? filter);
  }

  void choose(_ReplyChoice choice) {
    if (!mounted || revoked || !canOpenPage(context) || choice.query != query) {
      return;
    }
    if (!choice.available(widget.scope.read(ref), widget.scope.id)) return;
    closePage(context, choice);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(communityProvider, (_, next) {
      if (!widget.scope.accepts(
        ref.read(repositoryProvider),
        next.asData?.value,
      )) {
        revoked = true;
      }
    });
    final board = ref.watch(communityProvider).asData?.value;
    final repo = ref.watch(repositoryProvider);
    if (revoked || board == null || !widget.scope.accepts(repo, board)) {
      return SafeArea(
        child: ListTile(
          title: Text(context.tr('النقاش ده مبقاش متاح.')),
          trailing: _close(context),
        ),
      );
    }
    return Padding(
      key: const ValueKey('thread-search-sheet'),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final height = (box.maxHeight * .92).clamp(0.0, 680.0);
            return SizedBox(height: height, child: _content(board, height));
          },
        ),
      ),
    );
  }

  Widget _content(Community board, double height) {
    final state = query;
    final matches = state.results(board, widget.scope.id, widget.order);
    final compact = height < 360;
    _ReplyChoice choice(Entry row) =>
        (id: row.id, author: row.authorId, query: state);
    final input = _searchInput(
      compact,
      matches.isEmpty ? null : choice(matches.first),
    );
    // In landscape with a tall keyboard the field itself must be scrollable.
    final scrollField = height < 150;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact) _heading(),
        if (!scrollField) input,
        Expanded(
          child: ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.only(bottom: 14),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount:
                (scrollField ? 2 : 1) + (matches.isEmpty ? 1 : matches.length),
            itemBuilder: (context, index) {
              if (scrollField && index == 0) return input;
              final offset = index - (scrollField ? 2 : 1);
              if (offset < 0) {
                return _ReplySearchFilters(
                  filter: filter,
                  count: MaterialLocalizations.of(
                    context,
                  ).formatDecimal(matches.length),
                  onSelect: (value) => change(next: value),
                );
              }
              if (matches.isEmpty) {
                return _NoRepliesFound(
                  query: state,
                  reset: () => change(clear: true, next: ReplyFilter.all),
                );
              }
              final row = matches[offset];
              final target = choice(row);
              return Column(
                key: ValueKey(row.id),
                children: [
                  if (offset > 0)
                    const Divider(height: 1, indent: 18, endIndent: 18),
                  _ThreadResult(
                    reply: row,
                    author: board.members[row.authorId]!,
                    query: state.text,
                    host: widget.scope.host == row.authorId,
                    onTap: () => choose(target),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _heading() => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 6, 6),
    child: Row(
      children: [
        Expanded(
          child: Text(
            tr('بحث في الردود'),
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
          ),
        ),
        _close(context),
      ],
    ),
  );

  Widget _searchInput(bool compact, _ReplyChoice? first) => Padding(
    padding: EdgeInsets.fromLTRB(14, compact ? 8 : 0, 14, 6),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('thread-search-query'),
            controller: field,
            focusNode: focus,
            autofocus: true,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => change(),
            onSubmitted: (_) {
              if (first != null) choose(first);
            },
            decoration: InputDecoration(
              hintText: tr('ابحث بكلمة أو اسم'),
              hintMaxLines: 1,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: field.text.isEmpty
                  ? null
                  : IconButton(
                      key: const ValueKey('thread-search-clear'),
                      tooltip: tr('مسح البحث'),
                      onPressed: () => change(clear: true),
                      icon: const Icon(Icons.cancel_outlined, size: 21),
                    ),
            ),
          ),
        ),
        if (compact) _close(context),
      ],
    ),
  );

  Widget _close(BuildContext context) => IconButton(
    key: const ValueKey('thread-search-close'),
    tooltip: tr('إغلاق البحث'),
    onPressed: () => closePage(context),
    icon: const Icon(Icons.close_rounded),
  );
}

class _ReplySearchFilters extends StatelessWidget {
  const _ReplySearchFilters({
    required this.filter,
    required this.count,
    required this.onSelect,
  });

  final ReplyFilter filter;
  final String count;
  final ValueChanged<ReplyFilter> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in ReplyFilter.values)
                Semantics(
                  selected: filter == item,
                  child: TextButton(
                    key: ValueKey('thread-filter-${item.name}'),
                    style: TextButton.styleFrom(
                      foregroundColor: filter == item
                          ? c.onPrimary
                          : c.onSurfaceVariant,
                      backgroundColor: filter == item
                          ? c.primary
                          : c.surfaceContainerLow,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: () => onSelect(item),
                    child: Text(item.label),
                  ),
                ),
            ],
          ),
        ),
        ColoredBox(
          color: c.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                context.tr('عدد النتائج  {0}', [count]),
                style: TextStyle(
                  color: c.onSurfaceVariant,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
