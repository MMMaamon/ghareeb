part of 'profile.dart';

/// Rebuild from the visible board. A hidden parent takes the member's replies
/// with it; drafts, notebook entries and other people's words never match.
class _Contributions {
  _Contributions(Community board, {String query = ''}) {
    final matches = contributionMatcher(query);
    final owner = board.me?.id;
    for (final entry in board.entries.values) {
      if (entry.authorId == owner && matches(entry.body)) all.add(entry);
    }
    all.sort((a, b) {
      final byDate = b.created.compareTo(a.created);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
    for (final entry in all) {
      (entry.parent == null ? posts : replies).add(entry);
    }
  }

  final all = <Entry>[], posts = <Entry>[], replies = <Entry>[];
}

class _HistoryButton extends ConsumerWidget {
  const _HistoryButton({required this.owner});
  final String owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(repositoryProvider);
    Future<void> open() async {
      await pushPage<void>(
        context,
        (_) => _ProfileHistory(owner, repository),
        private: true,
      );
    }

    const key = ValueKey('profile-history');
    const icon = Icon(Icons.manage_search_rounded, size: 23);
    if (MediaQuery.textScalerOf(context).scale(14) > 17) {
      return IconButton.filledTonal(
        key: key,
        tooltip: context.tr('مشاركاتي'),
        onPressed: open,
        icon: icon,
      );
    }
    return TextButton.icon(
      key: key,
      onPressed: open,
      icon: icon,
      label: Text(context.tr('مشاركاتي')),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 7),
      ),
    );
  }
}

enum _Section { all, posts, replies }

class _ProfileHistory extends ConsumerStatefulWidget {
  const _ProfileHistory(this.owner, this.repository);
  final String owner;
  final CommunityRepository repository;

  @override
  ConsumerState<_ProfileHistory> createState() => _ProfileHistoryState();
}

class _ProfileHistoryState extends ConsumerState<_ProfileHistory> {
  final search = TextEditingController();
  var section = _Section.all;
  bool ended = false;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  // Do not revive an old session if two account changes share a frame.
  void _checkOwner() {
    if (!identical(widget.repository, ref.read(repositoryProvider)) ||
        ref.read(communityProvider).asData?.value.me?.id != widget.owner) {
      ended = true;
    }
  }

  void _clearSearch() {
    FocusScope.of(context).unfocus();
    setState(search.clear);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(communityProvider, (_, _) => _checkOwner());
    ref.listen(repositoryProvider, (_, _) => _checkOwner());
    ref.watch(repositoryProvider);
    final board = ref.watch(communityProvider).asData?.value;
    _checkOwner();
    final c = Theme.of(context).colorScheme;
    return PopScope<void>(
      canPop: ended || search.text.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && mounted && !ended && canOpenPage(context)) {
          _clearSearch();
        }
      },
      child: Scaffold(
        key: const ValueKey('profile-history-page'),
        backgroundColor: MediaQuery.sizeOf(context).width < 720
            ? c.surface
            : null,
        appBar: AppBar(
          leading: const BackButton(key: ValueKey('profile-history-back')),
          title: Text(context.tr('مشاركاتي')),
        ),
        body: ended || board == null
            ? Center(child: Text(context.tr('انتهت الجلسة.')))
            : SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 700),
                    child: Material(color: c.surface, child: _list(board)),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _list(Community board) {
    final mine = _Contributions(board, query: search.text);
    final rows = switch (section) {
      _Section.all => mine.all,
      _Section.posts => mine.posts,
      _Section.replies => mine.replies,
    };
    return ListView.builder(
      key: const ValueKey('profile-history-list'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 32),
      itemCount: 1 + (rows.isEmpty ? 1 : rows.length),
      itemBuilder: (context, index) {
        if (index == 0) return _controls(context, mine);
        if (rows.isEmpty) return _empty(context, mine);
        final entry = rows[index - 1];
        return Column(
          key: ValueKey(entry.id),
          children: [
            if (index > 1) const Divider(indent: 16, endIndent: 16),
            _Preview(
              member: board.me!,
              entry: entry,
              board: board,
              showContext: true,
            ),
          ],
        );
      },
    );
  }

  Widget _controls(BuildContext context, _Contributions mine) {
    final c = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: TextField(
            key: const ValueKey('profile-history-search'),
            controller: search,
            onChanged: (_) => setState(() {}),
            enableSuggestions: false,
            autocorrect: false,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: tr('ابحث في كلامك'),
              filled: true,
              fillColor: c.surfaceContainerLow,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      key: const ValueKey('profile-history-clear'),
                      tooltip: tr('مسح البحث'),
                      onPressed: _clearSearch,
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
        ),
        Row(
          children: [
            for (final (tab, label, count) in [
              (_Section.all, tr('الكل'), mine.all.length),
              (_Section.posts, tr('منشورات'), mine.posts.length),
              (_Section.replies, tr('ردود'), mine.replies.length),
            ])
              _Counter(
                'history-${tab.name}',
                label,
                count,
                selected: section == tab,
                onTap: () {
                  FocusScope.of(context).unfocus();
                  setState(() => section = tab);
                },
              ),
          ],
        ),
        const Divider(),
      ],
    );
  }

  Widget _empty(BuildContext context, _Contributions mine) {
    final c = Theme.of(context).colorScheme;
    final elsewhere = mine.all.isNotEmpty;
    final searching = search.text.trim().isNotEmpty;
    return Padding(
      key: const ValueKey('profile-history-empty'),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 34),
      child: Column(
        spacing: 12,
        children: [
          Icon(
            searching ? Icons.search_off_rounded : Icons.forum_outlined,
            size: 38,
            color: c.primary,
          ),
          Text(
            elsewhere
                ? (section == _Section.posts
                      ? tr('عندك ردود بس هنا.')
                      : tr('عندك منشورات بس هنا.'))
                : searching
                ? tr('ملقيناش حاجة في كلامك بالكلمات دي.')
                : tr('منشوراتك وردودك في النقاشات المتاحة هتظهر هنا.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
          ),
          if (elsewhere || searching)
            FilledButton.tonal(
              onPressed: elsewhere
                  ? () => setState(() => section = _Section.all)
                  : _clearSearch,
              child: Text(elsewhere ? tr('عرض الكل') : tr('مسح البحث')),
            ),
        ],
      ),
    );
  }
}
