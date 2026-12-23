part of 'highlights.dart';

/// Only mark an entry after its preview was actually shown. A scheduled
/// callback can outlive a refresh, account change or removal of the original.
void markHighlightSeen(WidgetRef ref, Entry post) {
  if (!ref.context.mounted) return;
  final board = ref.read(communityProvider).asData?.value;
  if (board == null ||
      board.me == null ||
      !identical(board.entries[post.id], post) ||
      !_recent(board).contains(post)) {
    return;
  }
  ref.read(_seenHighlights.notifier).mark(post);
}

final _seenHighlights = NotifierProvider<_SeenHighlights, Map<String, String>>(
  _SeenHighlights.new,
);

/// One current root ID per visible author, kept only in the member's session.
/// This has no connection to unread replies, bookmarks or reading positions.
class _SeenHighlights extends Notifier<Map<String, String>> {
  static const _capacity = 256;

  @override
  Map<String, String> build() {
    ref.watch(repositoryProvider);
    // The strip can be covered or offstage. Even a block and unblock between
    // frames must discard that author's former mark.
    final subscription = ref.container.listen(communityProvider, (
      before,
      next,
    ) {
      if (!ref.mounted || state.isEmpty) return;
      final board = next.asData?.value;
      if (board == null ||
          board.me == null ||
          board.me?.id != before?.asData?.value.me?.id) {
        state = const {};
        return;
      }
      final current = {
        for (final post in _recent(board)) post.authorId: post.id,
      };
      final kept = Map.of(state)
        ..removeWhere((author, id) => current[author] != id);
      if (kept.length != state.length) state = Map.unmodifiable(kept);
    });
    ref.onDispose(subscription.close);
    return const {};
  }

  void mark(Entry post) {
    if (state[post.authorId] == post.id) return;
    final next = {...state, post.authorId: post.id};
    if (next.length > _capacity) next.remove(next.keys.first);
    state = Map.unmodifiable(next);
  }
}
