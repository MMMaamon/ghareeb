part of 'network.dart';

/// The two stories are independent posts. The connecting words are read
/// from the same visibility-filtered snapshot, never stored in the new post.
class _Bridge {
  const _Bridge(this.story, this.source, this.root);
  final Entry story, source, root;

  bool matches(String query) =>
      query.isEmpty ||
      story.body.toLowerCase().contains(query) ||
      source.body.toLowerCase().contains(query);
}

Entry? _quoteSource(Community board, Entry story) {
  if (story.quoteId == null ||
      story.quoteUnavailable ||
      story.kind != 'story' ||
      story.parent != null ||
      board.entries[story.id] != story) {
    return null;
  }
  final source = board.entries[story.quoteId];
  if (source == null ||
      source.quoteId != null ||
      source.quoteUnavailable ||
      (story.practice == null
          ? source.authorId == story.authorId
          : !_canPractice(board, source)) ||
      source.replyTargetUnavailable ||
      !story.created.isAfter(source.created)) {
    return null;
  }
  if (source.parent == null) {
    return source.kind == 'story' || source.kind == 'ask' ? source : null;
  }
  final root = board.entries[source.parent];
  if (root == null ||
      root.id == story.id ||
      root.parent != null ||
      source.kind != 'reply' ||
      source.topic != root.topic ||
      !source.created.isAfter(root.created)) {
    return null;
  }
  return source;
}

List<_Bridge> _bridges(Community board) => [
  for (final story in board.threads)
    if (story.practice == null)
      if (_quoteSource(board, story) case final original?)
        _Bridge(story, original, board.entries[original.parent] ?? original),
];

bool _ownQuote(Community board, Json event) {
  if (event['kind'] != 'quote') return true;
  final story = board.entries[event['post']];
  if (story == null || story.authorId != event['actor'] || board.me == null) {
    return false;
  }
  return story.authorId != board.me!.id &&
      _quoteSource(board, story)?.authorId == board.me!.id;
}

class _SourceQuote extends ConsumerWidget {
  const _SourceQuote({required this.story, required this.hidden});
  final Entry story;
  final bool hidden;

  Future<void> _unlink(
    BuildContext context,
    WidgetRef ref,
    Entry source,
  ) async {
    if (!canOpenPage(context)) return;
    final viewer = ref.read(liveProvider).me?.id;
    if (viewer != source.authorId) return;
    final confirmed = await _confirmAction(
      context,
      context.tr('فكّ الربط بكلامك؟'),
      context.tr(
        'كلامك مش هيظهر مع الموقف ده تاني. المنشورين هيفضلوا موجودين كل واحد في مكانه.',
      ),
      context.tr('فكّ الربط'),
    );
    if (!confirmed || !context.mounted || !canOpenPage(context)) return;
    final current = ref.read(liveProvider);
    final board = current.board;
    final post = board?.entries[story.id];
    if (current.busy ||
        current.me?.id != viewer ||
        board == null ||
        post == null ||
        post.authorId != story.authorId ||
        post.quoteId != source.id ||
        _quoteSource(board, post)?.authorId != viewer) {
      return;
    }
    await _act(context, ref, 'unlink', {
      'post': story.id,
    }, success: context.tr('اتشال الربط بكلامك.'));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final board = state.board;
    final current = board?.entries[story.id];
    if (board == null ||
        current == null ||
        current.authorId != story.authorId) {
      return const SizedBox.shrink();
    }
    final c = Theme.of(context).colorScheme;
    final source = _quoteSource(board, current);
    if (source == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          context.tr('الكلام الأصلي مبقاش متاح.'),
          key: ValueKey('live-unavailable-${story.id}'),
          style: TextStyle(
            color: c.onSurfaceVariant,
            fontSize: 14,
            height: 1.6,
          ),
        ),
      );
    }
    final mine = source.authorId == state.me?.id;
    final author = board.members[source.authorId]!;
    final caption = current.practice != null
        ? (source.authorId == current.authorId
              ? context.tr('من اقتراح صاحب التجربة')
              : mine
              ? context.tr('من خطوتك')
              : context.tr('اقتراح من شخص تاني'))
        : mine
        ? context.tr('كلامك اللي بدأ الحكاية')
        : source.parent == null
        ? context.tr('المنشور اللي بدأت منه الحكاية')
        : context.tr('الردّ اللي بدأت منه الحكاية');
    final border = BorderRadius.circular(14);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: Color.alphaBlend(c.primary.withValues(alpha: .068), c.surface),
        borderRadius: border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              key: ValueKey('live-bridge-source-${story.id}'),
              borderRadius: border,
              onTap: () {
                final latest = ref.read(liveProvider).board;
                final entry = latest?.entries[story.id];
                if (latest == null ||
                    entry == null ||
                    latest.me?.id != board.me?.id ||
                    _quoteSource(latest, entry)?.id != source.id) {
                  return;
                }
                _openPublicSource(context, source.id, hidden: hidden);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.format_quote_rounded,
                          color: c.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            current.practice == null
                                ? caption
                                : '$caption · ${source.move!.label}',
                            style: TextStyle(
                              color: c.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              height: 1.55,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    if (!hidden && !mine)
                      Text(
                        author.name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: c.onSurfaceVariant,
                          fontSize: 14,
                        ),
                      ),
                    _EntryWords(
                      source,
                      child: Text(
                        source.body,
                        textDirection: contentDirection(source.body, null),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.onSurface,
                          fontSize: 16,
                          height: 1.7,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      context.tr('افتح الكلام الأصلي'),
                      style: TextStyle(
                        color: c.primary,
                        fontSize: 14,
                        height: 1.65,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (mine)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: ValueKey('live-unlink-${story.id}'),
                  onPressed: state.busy
                      ? null
                      : () => _unlink(context, ref, source),
                  icon: const Icon(Icons.link_off_rounded, size: 18),
                  label: Text(context.tr('فكّ الربط')),
                ),
              )
            else
              const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _BridgeCard extends StatelessWidget {
  const _BridgeCard({
    super.key,
    required this.bridge,
    required this.hidden,
    this.showAuthor = true,
  });
  final _Bridge bridge;
  final bool hidden, showAuthor;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final story = bridge.story;
    final topic = topics[story.topic]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showAuthor)
              _MemberBar(
                memberId: story.authorId,
                time: story.created,
                fromEntry: story,
                hidden: hidden,
              )
            else
              Text(
                _age(context, story.created),
                style: TextStyle(color: c.onSurfaceVariant),
              ),
            _SourceQuote(story: story, hidden: hidden),
            InkWell(
              key: ValueKey('live-bridge-open-${story.id}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => _thread(context, story.id, hidden: hidden),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          showAuthor
                              ? context.tr('تجربة تانية')
                              : context.tr('اتصرّف إزاي؟'),
                          style: TextStyle(
                            color: c.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            height: 1.5,
                          ),
                        ),
                        Text(
                          topic.label,
                          style: TextStyle(
                            color: topicInk(context, topic),
                            fontSize: 14,
                          ),
                        ),
                        if (story.intent case final intent?)
                          Text(
                            intent.label,
                            style: TextStyle(
                              fontSize: 14,
                              color: c.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    _EntryWords(
                      story,
                      child: Text(
                        story.body,
                        textDirection: contentDirection(story.body, null),
                        maxLines: 8,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 18, height: 1.7),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr('افتح نقاش الموقف'),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: c.primary,
                        fontSize: 14,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _EntryActions(entryId: story.id, inThread: true, hidden: hidden),
            _QuickReplies(root: story, hidden: hidden),
          ],
        ),
      ),
    );
  }
}
