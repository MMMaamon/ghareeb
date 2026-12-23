part of 'network.dart';

bool _canPassage(Community board, Entry source) {
  if (!_canDiscussWith(board, source) ||
      source.body.trim().isEmpty ||
      source.quoteUnavailable) {
    return false;
  }
  final seen = <String>{};
  var turn = source;
  while (true) {
    if (!seen.add(turn.id) ||
        turn.replyTargetUnavailable ||
        turn.quoteUnavailable ||
        !board.members.containsKey(turn.authorId)) {
      return false;
    }
    final earlier = turn.replyTo ?? turn.parent ?? turn.quoteId;
    if (earlier == null) return true;
    final previous = board.entries[earlier];
    if (previous == null || !turn.created.isAfter(previous.created)) {
      return false;
    }
    turn = previous;
  }
}

Future<void> _replyToPassage(BuildContext context, Entry source) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  final board = state.board;
  final target = board?.entries[source.id];
  if (!_scopeCommunity72(scope) ||
      state.busy ||
      board == null ||
      target == null ||
      _readTurn(source) != _readTurn(target) ||
      source.parent != target.parent ||
      !_canPassage(board, target)) {
    return;
  }
  await _composeLive(
    context,
    parent: target.parent ?? target.id,
    replyTo: target.parent == null ? null : target.id,
    choosePassage: true,
  );
}

/// Resolve on a fresh board. An unavailable addressed reply is never
/// replaced with its thread or another participant's similar words.
typedef _SentenceTurn = ({Entry source, Entry reply, String sentence});
final _passageCache = Expando<Map<String, _SentenceTurn>>();
Map<String, _SentenceTurn> _passageIndex(Community board) =>
    _passageCache[board] ??= _indexPassages(board);
Map<String, _SentenceTurn> _indexPassages(Community board) {
  final out = <String, _SentenceTurn>{};
  for (final e in _recentIndex(board).values) {
    final reply = e.response;
    final pos = reply.passage;
    if (pos == null ||
        reply.replyTargetUnavailable ||
        e.prompt.quoteUnavailable ||
        e.root.quoteUnavailable ||
        e.prompt.replyTargetUnavailable ||
        !board.members.containsKey(reply.authorId) ||
        !board.members.containsKey(e.prompt.authorId) ||
        (reply.replyTo ?? reply.parent) != e.prompt.id) {
      continue;
    }
    final pieces = splitPassages(e.prompt.body);
    if (pos < 0 || pos >= pieces.length) continue;
    out[reply.id] = (source: e.prompt, reply: reply, sentence: pieces[pos]);
  }
  return out;
}

List<_Recent> _sentenceTurns(
  Community board, {
  String query = '',
  String? author,
}) => [
  for (final p in _passageIndex(board).values)
    if ((author == null || author == p.reply.authorId) &&
        (query.isEmpty ||
            p.sentence.toLowerCase().contains(query) ||
            p.reply.body.toLowerCase().contains(query)))
      (source: p.source, reply: p.reply, ground: null),
];

class _PassageQuote extends ConsumerWidget {
  const _PassageQuote(
    this.reply, {
    required this.hidden,
    this.onOpen,
    this.compact = false,
  });
  final Entry reply;
  final bool hidden, compact;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!_community72(ref)) return const SizedBox.shrink();
    final board = ref.watch(liveProvider.select((s) => s.board));
    if (board == null) return const SizedBox.shrink();
    final item = _passageIndex(board)[reply.id];
    if (item == null || _readTurn(item.reply) != _readTurn(reply)) {
      return const SizedBox.shrink();
    }
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: Color.alphaBlend(c.primary.withValues(alpha: .065), c.surface),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          hint: context.tr('افتح الكلام الأصلي'),
          child: InkWell(
            key: ValueKey('passage-quote-${reply.id}'),
            onTap: () {
              final now = ref.read(liveProvider).board;
              if (now == null || _passageIndex(now)[reply.id] != item) return;
              if (onOpen != null) {
                onOpen!();
              } else {
                _thread(context, item.source.id, hidden: hidden);
              }
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 8),
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(width: 3, color: c.primary),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.format_quote_rounded, color: c.primary, size: 22),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!compact)
                          Text(
                            context.tr('الجملة اللي وقفت عندها'),
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              color: c.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        Text(
                          item.sentence,
                          textDirection: contentDirection(item.sentence, null),
                          maxLines: compact ? 3 : null,
                          overflow: compact ? TextOverflow.ellipsis : null,
                          style: TextStyle(
                            color: c.onSurface,
                            fontSize: 16,
                            height: 1.65,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 5),
                  Icon(
                    Icons.open_in_new_rounded,
                    size: 17,
                    color: c.onSurfaceVariant,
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

class _ProfilePassages extends ConsumerWidget {
  const _ProfilePassages({required this.person, required this.hidden});
  final String person;
  final bool hidden;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    if (board == null ||
        !_community72(ref) ||
        !_passageIndex(
          board,
        ).values.any((row) => row.reply.authorId == person)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OutlinedButton.icon(
        key: ValueKey('profile-passages-$person'),
        icon: const Icon(Icons.format_quote_rounded),
        label: Text(
          board.me?.id == person
              ? context.tr('ردودي على جمل')
              : context.tr('ردوده على جمل'),
        ),
        onPressed: () => pushPage<void>(
          context,
          (_) => _PassageHistory(person: person, hidden: hidden),
          private: true,
        ),
      ),
    );
  }
}

class _PassageHistory extends ConsumerWidget {
  const _PassageHistory({required this.person, required this.hidden});
  final String person;
  final bool hidden;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(liveProvider).board;
    final rows = board == null || !_community72(ref)
        ? const <_Recent>[]
        : _sentenceTurns(board, author: person);
    return Scaffold(
      key: const ValueKey('passage-profile-page'),
      appBar: AppBar(
        title: Text(
          board?.me?.id == person
              ? context.tr('ردودي على جمل')
              : context.tr('ردوده على جمل'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: rows.isEmpty
                ? Center(child: Text(context.tr('لسه مفيش ردود على جمل هنا.')))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final row = rows[i];
                      return _RecentCard(
                        key: ValueKey('passage-row-${row.reply.id}'),
                        source: row.source,
                        reply: row.reply,
                        hidden: hidden,
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}
