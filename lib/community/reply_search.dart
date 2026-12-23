import '../data/models.dart';
import '../l10n/catalog.dart';
import 'search.dart';

enum ReplyFilter {
  all('الكل'),
  host('صاحب النقاش'),
  mine('ردودي');

  const ReplyFilter(this._label);
  final String _label;
  String get label => tr(_label);
}

/// Search one visible thread. A quote links to a sibling, so its text must
/// only match on the original reply. Keep the board's chronological order.
List<Entry> findReplies(
  Community board,
  String threadId, {
  String query = '',
  ReplyFilter filter = ReplyFilter.all,
  bool newestFirst = false,
}) {
  final owner = board.me;
  final root = board.entries[threadId];
  final replies = board.replies[threadId];
  if (owner == null ||
      root == null ||
      root.parent != null ||
      replies == null ||
      !board.members.containsKey(owner.id) ||
      !board.members.containsKey(root.authorId)) {
    return const [];
  }

  final accepts = replyMatcher(board, threadId, query: query, filter: filter);
  final ordered = newestFirst ? replies.reversed : replies;
  return ordered.where(accepts).toList(growable: false);
}

/// Use exactly the same predicate for list filtering and a live tap check.
/// Keeping a search result visible does not grant permission to open it.
bool Function(Entry) replyMatcher(
  Community board,
  String threadId, {
  required String query,
  required ReplyFilter filter,
}) {
  final owner = board.me;
  final root = board.entries[threadId];
  if (owner == null || root == null || root.parent != null) return (_) => false;
  final authorId = switch (filter) {
    ReplyFilter.all => null,
    ReplyFilter.host => root.authorId,
    ReplyFilter.mine => owner.id,
  };
  final matches = query.trim().isEmpty ? null : contributionMatcher(query);
  return (reply) {
    if (reply.parent != threadId ||
        authorId != null && authorId != reply.authorId) {
      return false;
    }
    final author = board.members[reply.authorId];
    if (author == null) return false;
    return matches == null || matches('${author.name} ${reply.body}');
  };
}
