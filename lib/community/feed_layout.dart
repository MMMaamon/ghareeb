part of 'feed.dart';

/// The list has no navigation state of its own. The caller owns both
/// the reading position and the active search, even while resizing.
class _DiscussionList extends StatelessWidget {
  const _DiscussionList({
    required this.header,
    required this.rows,
    required this.grid,
    required this.board,
    required this.feed,
    required this.scroll,
    required this.previewReplies,
  });
  final Widget header;
  final List<DiscussionHit> rows;
  final bool grid, previewReplies;
  final Community board;
  final DiscussionFeed feed;
  final ScrollController scroll;
  @override
  Widget build(BuildContext context) {
    final searching = feed.query.isNotEmpty;
    final viewport = MediaQuery.sizeOf(context).width;
    final available = feed.compact
        ? viewport
        : viewport >= 1150
        ? 760.0
        : viewport - 277;
    final columnWidth = 164 * MediaQuery.textScalerOf(context).scale(15) / 15;
    final columns = grid
        ? ((available - 12) / (columnWidth + 10)).floor().clamp(1, 3)
        : 1;
    // Keep the first home discussion mounted alongside the question. On
    // small screens with large type, the header can span a full viewport.
    // A reader using keyboard focus can still move from it into the post.
    final lead = previewReplies && !grid && rows.isNotEmpty;
    return ListView.builder(
      key: searching
          ? const ValueKey('results')
          : const PageStorageKey('reading'),
      controller: scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 32),
      itemCount: (rows.length + columns - 1) ~/ columns + (lead ? 0 : 1),
      itemBuilder: (_, i) {
        if (i == 0 && !lead) return header;
        if (grid) {
          final offset = (i - 1) * columns;
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
            child: IntrinsicHeight(
              child: Row(
                spacing: 10,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final hit in rows.skip(offset).take(columns))
                    Expanded(
                      child: _SavedTile(
                        key: ValueKey('saved-tile-${hit.post.id}'),
                        post: hit.post,
                        owner: board.me!.id,
                        author: board.members[hit.post.authorId]!,
                      ),
                    ),
                  for (var n = rows.length - offset; n < columns; n++)
                    const Spacer(),
                ],
              ),
            ),
          );
        }
        final result = rows[lead ? i : i - 1];
        final card = EntryCard(
          result.post,
          key: ValueKey(result.post.id),
          previewReply: previewReplies,
          inSaved: feed.saved,
          onCommunity:
              !feed.saved && !searching && result.post.topic != feed.topic
              ? () => feed.onTopic(result.post.topic)
              : null,
        );
        final reply = result.reply;
        if (reply == null && i > 0) return card;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (i == 0) header,
            card,
            if (reply != null) ...[
              const SizedBox(height: 5),
              _ReplyPreview(
                reply: reply,
                author: board.members[reply.authorId]!.name,
                query: feed.query,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _FeedLayout extends StatelessWidget {
  const _FeedLayout({
    required this.compact,
    required this.rail,
    required this.board,
    required this.rows,
    required this.child,
  });
  final bool compact, rail;
  final Community board;
  final List<DiscussionHit> rows;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final stream = compact
        ? child
        : Container(
            margin: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
              border: Border.all(color: c.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: child,
          );
    if (!rail) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: stream,
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: stream),
        const SizedBox(width: 18),
        SizedBox(
          width: MediaQuery.sizeOf(context).width < 1210 ? 270 : 294,
          child: ListView(
            primary: false,
            padding: const EdgeInsets.symmetric(vertical: 14),
            children: [
              const ReadingRail(),
              RecentReplies(board: board, posts: rows.map((r) => r.post)),
            ],
          ),
        ),
      ],
    );
  }
}
