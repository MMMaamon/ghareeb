part of 'network.dart';

/// A is the author of the addressed post or comment, never automatically
/// the host. B's first reply, A's note, and B's rephrasing are distinct
/// ordinary public contributions. An impact or a reaction is not a note.
class _HeardRow {
  _HeardRow(this.source, this.peer);
  final Entry source, peer;
  Entry? note, again;
  Entry get latest => again ?? note ?? peer;
  bool wrote(String id) => note?.authorId == id || again?.authorId == id;
  bool get complete => again != null;
}

class _HeardIndex {
  final byTurn = <String, _HeardRow>{};
  final actions = <String, Heard>{};
  final started = <_HeardRow>[];
  final waiting = <_HeardRow>[];

  _HeardIndex(Community board) {
    final viewer = board.me?.id;
    if (viewer == null) return;
    final peers = <_HeardRow>[];
    // _recentIndex contains only direct, two-person turns with a visible
    // ancestry. Walk it oldest first so every claimed predecessor exists.
    for (final pair in _recentIndex(board).values.toList().reversed) {
      final target = pair.prompt;
      final answer = pair.response;
      if (pair.root.intent == PostIntent.listen ||
          pair.root.quoteUnavailable ||
          target.intent == PostIntent.listen ||
          target.quoteUnavailable ||
          target.replyTargetUnavailable ||
          answer.replyTargetUnavailable ||
          (answer.replyTo ?? answer.parent) != target.id ||
          !board.members.containsKey(target.authorId) ||
          !board.members.containsKey(answer.authorId)) {
        continue;
      }
      switch (answer.heard) {
        case null:
          final row = _HeardRow(target, answer);
          byTurn[answer.id] = row;
          peers.add(row);
        case Heard.note:
          final row = byTurn[target.id];
          if (row == null ||
              row.peer.id != target.id ||
              row.note != null ||
              answer.authorId != row.source.authorId ||
              row.peer.parent != answer.parent) {
            continue;
          }
          row.note = answer;
          byTurn[answer.id] = row;
        case Heard.again:
          final row = byTurn[target.id];
          if (row == null ||
              row.note?.id != target.id ||
              row.again != null ||
              row.peer.authorId != answer.authorId ||
              row.peer.parent != answer.parent) {
            continue;
          }
          row.again = answer;
          byTurn[answer.id] = row;
      }
    }
    for (final row in peers) {
      if (row.note != null) started.add(row);
      final next = row.latest;
      if (row.complete ||
          viewer !=
              (row.note == null ? row.source.authorId : row.peer.authorId) ||
          !_canPassage(board, next)) {
        continue;
      }
      actions[next.id] = row.note == null ? Heard.note : Heard.again;
      waiting.add(row);
    }
    int compare(_HeardRow a, _HeardRow b) => _byNewest(a.latest, b.latest);
    started.sort(
      (a, b) => a.complete == b.complete
          ? compare(a, b)
          : a.complete
          ? -1
          : 1,
    );
    waiting.sort(
      (a, b) => (a.note == null) == (b.note == null)
          ? compare(a, b)
          : a.note != null
          ? -1
          : 1,
    );
  }
}

final _heardCache = Expando<_HeardIndex>();
_HeardIndex _heardIndex(Community board) =>
    _heardCache[board] ??= _HeardIndex(board);
bool _canHear(Community board, Entry target, Heard mode) =>
    _heardIndex(board).actions[target.id] == mode;

Color _heardInk(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xff8edac8)
    : const Color(0xff15665c);

void _openHeardHub(BuildContext context, bool hidden, {String? person}) {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final viewer = scope.read(liveProvider).me?.id;
  if (viewer == null || !_scopeCommunity72(scope)) return;
  pushPage<void>(
    context,
    (_) => _HeardHub(hidden: hidden, viewer: viewer, person: person),
    private: true,
  );
}

void _openHeardRow(BuildContext context, _HeardRow row, bool hidden) {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final board = scope.read(liveProvider).board;
  if (board == null || board.me == null || !_scopeCommunity72(scope)) {
    return;
  }
  final current = _heardIndex(board).byTurn[row.peer.id];
  if (current == null ||
      _readTurn(row.source) != _readTurn(current.source) ||
      _readTurn(row.peer) != _readTurn(current.peer)) {
    return;
  }
  pushPage<void>(
    context,
    (_) => _HeardDialogue(
      viewer: board.me!.id,
      source: _readTurn(row.source),
      peer: _readTurn(row.peer),
      hidden: hidden,
    ),
    private: true,
  );
}

class _ProfileHeard extends ConsumerWidget {
  const _ProfileHeard({required this.person, required this.hidden});
  final String person;
  final bool hidden;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(liveProvider.select((s) => s.board));
    if (b == null || !_heardIndex(b).started.any((e) => e.wrote(person))) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OutlinedButton.icon(
        key: ValueKey('heard-profile-$person'),
        onPressed: () => _openHeardHub(context, hidden, person: person),
        icon: const SizedBox(
          width: 38,
          height: 30,
          child: CharacterScene.listen(),
        ),
        label: Text(
          b.me?.id == person ? context.tr('حواراتي') : context.tr('حواراته'),
        ),
      ),
    );
  }
}

/// Render the two paragraphs as separate authored statements, without
/// turning a speaker's feelings into a verdict about the other participant.
class _HeardWords extends StatelessWidget {
  const _HeardWords(this.entry, {this.compact = false});
  final Entry entry;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final words = entry.body.split('\n\n');
    if (words.length != 2 || entry.heard == null) return Text(entry.body);
    final note = entry.heard == Heard.note;
    final accent = note ? c.tertiary : _heardInk(context);
    Widget part(String label, String text) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: accent,
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
        Text(
          text,
          textDirection: contentDirection(text, null),
          maxLines: compact ? 3 : null,
          overflow: compact ? TextOverflow.ellipsis : null,
          style: TextStyle(fontSize: 16, height: 1.65, color: c.onSurface),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        part(
          note ? context.tr('كلامك وصلني إزاي') : context.tr('هقولها دلوقتي'),
          words.first,
        ),
        const SizedBox(height: 8),
        part(
          note
              ? context.tr('إيه اللي كان يفرق معايا')
              : context.tr('إيه اللي خلّاني أغيّر كلامي'),
          words.last,
        ),
      ],
    );
  }
}

class _HeardLinks extends ConsumerWidget {
  const _HeardLinks({
    required this.row,
    required this.entry,
    required this.hidden,
    required this.busy,
  });
  final _HeardRow row;
  final Entry entry;
  final bool hidden, busy;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(liveProvider.select((s) => s.board));
    if (b == null || _heardIndex(b).byTurn[entry.id] != row) {
      return const SizedBox.shrink();
    }
    final canReturn = _canHear(b, entry, Heard.again);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (canReturn)
          FilledButton.tonal(
            key: ValueKey('heard-return-${entry.id}'),
            onPressed: busy
                ? null
                : () => _writeHeard(context, entry, Heard.again),
            child: Text(Heard.again.label),
          ),
        TextButton.icon(
          key: ValueKey('heard-see-${entry.id}'),
          onPressed: () => _openHeardRow(context, row, hidden),
          icon: const SizedBox(
            width: 36,
            height: 28,
            child: CharacterScene.listen(),
          ),
          label: Text(
            row.complete
                ? context.tr('شوف الكلام قبل وبعد')
                : context.tr('شوف الحوار'),
          ),
        ),
      ],
    );
  }
}
