import '../data/models.dart';
import '../l10n/catalog.dart';

enum DiscussionFilter {
  all('كل الأنواع'),
  ask('الأسئلة'),
  story('الحكايات'),
  unanswered('أسئلة بلا ردود');

  const DiscussionFilter(this._label);
  final String _label;
  String get label => tr(_label);

  bool accepts(Entry post, List<Entry> replies) => switch (this) {
    all => true,
    ask => post.kind == 'ask',
    story => post.kind == 'story',
    unanswered => post.kind == 'ask' && replies.isEmpty,
  };
}

enum DiscussionOrder {
  newest('الأحدث'),
  activity('آخر نشاط'),
  lastSaved('آخر حفظ');

  const DiscussionOrder(this._label);
  final String _label;
  String get label => tr(_label);

  static const publicOrders = [newest, activity];
}

const _variants =
    '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹أإآٱىیؤئةک'
    'àáâäçèéêëğıíîïñóôöşùúûüÿё';
const _simple =
    '01234567890123456789ااااييويهك'
    'aaaaceeeegiiiinooosuuuuyе';
final _letter = RegExp('[$_variants]');
final _ignore = RegExp(
  r'[\u0300-\u036f\u0640\u064b-\u065f\u0670\u06d6-\u06ed\u200b-\u200f\u202a-\u202e\u2060-\u206f\ufeff]',
);
final _separators = RegExp(
  r'[\s،؛؟?!¿¡….,:;"«»„“”‘’()\[\]{}/，。？；：！、（）【】《》「」『』–—-]+',
);
final _fullWidth = RegExp(r'[\uff01-\uff5e]');

String _normalize(String text) => text
    .replaceAllMapped(
      _fullWidth,
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xfee0),
    )
    .toLowerCase()
    .replaceAll(_ignore, '')
    .replaceAll('ß', 'ss')
    .replaceAll('œ', 'oe')
    .replaceAllMapped(_letter, (m) => _simple[_variants.indexOf(m[0]!)]);

Set<String> _terms(String query) =>
    _normalize(query).split(_separators).where((s) => s.isNotEmpty).toSet();

/// Compile the query once. Callers choose the visible contributions to match,
/// so a scoped query never indexes another member's profile or a hidden post.
bool Function(String) contributionMatcher(String query) {
  if (query.trim().isEmpty) return (_) => true;
  final terms = _terms(query);
  if (terms.isEmpty) return (_) => false;
  return (text) => terms.every(_normalize(text).contains);
}

typedef DiscussionHit = ({Entry post, Entry? reply});

/// Keep normalized text only for one visible snapshot. A fresh snapshot after
/// a block, moderation decision or refresh always gets its own index.
class DiscussionSearch {
  DiscussionSearch(this.board);
  final Community board;
  final _text = <String, String>{};
  Messages _language = displayMessages;

  String _indexed(Entry entry) => _text[entry.id] ??= _normalize(
    '${board.members[entry.authorId]!.name} ${entry.body} ${entry.intent?.label ?? ''}',
  );

  List<DiscussionHit> find({
    String query = '',
    String? topic,
    Set<String>? saved,
    Set<String>? followedTopics,
    DiscussionFilter filter = DiscussionFilter.all,
    DiscussionOrder order = DiscussionOrder.newest,
  }) {
    if (!identical(_language, displayMessages)) {
      _text.clear();
      _language = displayMessages;
    }
    final terms = _terms(query);
    if (query.trim().isNotEmpty && terms.isEmpty) return [];
    bool matches(Entry entry) => terms.every(_indexed(entry).contains);
    final rows = <DiscussionHit>[];
    for (final post in board.threads) {
      if ((topic != null && post.topic != topic) ||
          (saved != null && !saved.contains(post.id)) ||
          (followedTopics != null && !followedTopics.contains(post.topic))) {
        continue;
      }
      final replies = board.replies[post.id] ?? const <Entry>[];
      if (!filter.accepts(post, replies)) continue;
      Entry? reply;
      if (terms.isNotEmpty && !matches(post)) {
        // All words must belong to the same contribution and its author.
        reply = replies.reversed.where(matches).firstOrNull;
        if (reply == null) continue;
      }
      rows.add((post: post, reply: reply));
    }

    DateTime activity(Entry post) =>
        board.replies[post.id]?.lastOrNull?.created ?? post.created;
    if (order == DiscussionOrder.activity) {
      rows.sort((left, right) {
        final a = left.post, b = right.post;
        final comparison = activity(b).compareTo(activity(a));
        return comparison != 0 ? comparison : b.created.compareTo(a.created);
      });
    }
    if (order == DiscussionOrder.lastSaved && saved != null) {
      // The store keeps insertion order across sessions. A search hit can
      // include a matching reply, so reorder the existing hits as a unit.
      final hits = {for (final hit in rows) hit.post.id: hit};
      return [
        for (final id in saved.toList().reversed)
          if (hits[id] case final hit?) hit,
      ];
    }
    return rows;
  }
}

final _hanTerm = RegExp(r'^\p{Script=Han}+$', unicode: true);
final _word = RegExp(r'\S+');

/// Arabic joining forms stay together. In Chinese a sentence may have no
/// spaces, so highlight the queried Han characters instead of the whole line.
Iterable<({String text, bool match})> searchFragments(
  String text,
  String query,
) sync* {
  final terms = _terms(query);
  if (terms.isEmpty) {
    yield (text: text, match: false);
    return;
  }
  final han = terms.every(_hanTerm.hasMatch);
  final tokens = han
      ? RegExp(terms.map(RegExp.escape).join('|'), unicode: true)
      : _word;
  var start = 0;
  for (final token in tokens.allMatches(text)) {
    final word = token[0]!;
    if (!han && !terms.any(_normalize(word).contains)) continue;
    if (start < token.start) {
      yield (text: text.substring(start, token.start), match: false);
    }
    yield (text: word, match: true);
    start = token.end;
  }
  if (start < text.length) yield (text: text.substring(start), match: false);
}

/// Retain the contributor's spelling, even when the query is normalized.
String replyExcerpt(String body, String query) {
  final terms = _terms(query);
  final words = body.split(RegExp(r'\s+'));
  final match = words.indexWhere(
    (word) => terms.any(_normalize(word).contains),
  );
  if (match <= 0) return words.join(' ');
  var start = match;
  var length = 0;
  while (start > 0 && start > match - 2) {
    length += words[start - 1].length + 1;
    if (length > 20) break;
    start--;
  }
  return '${start == 0 ? '' : '… '}${words.skip(start).join(' ')}';
}

/// Navigation results are limited to public contributions already visible
/// on this board. The demo may link to their authors, never a member roster.
class DestinationMatches {
  const DestinationMatches(this.topics, this.authors);

  final List<String> topics;
  final List<Member> authors;
  bool get isEmpty => topics.isEmpty && authors.isEmpty;
}

DestinationMatches findDestinations(
  Community board,
  String query, {
  required Map<String, String> labels,
  required bool demo,
}) {
  if (board.me == null) return const DestinationMatches([], []);
  final matches = contributionMatcher(query);
  final ids = [
    for (final entry in labels.entries)
      if (matches(entry.value)) entry.key,
  ];
  final authors = <Member>[];
  if (demo) {
    final seen = {board.me!.id};
    // Recent threads first. People whose only contributions are replies
    // can also be found by name, as long as those replies remain visible.
    for (final post in board.threads.followedBy(
      board.entries.values.where((entry) => entry.parent != null),
    )) {
      if (!seen.add(post.authorId)) continue;
      final author = board.members[post.authorId];
      if (author != null && matches(author.name)) authors.add(author);
    }
  }
  return DestinationMatches(List.unmodifiable(ids), List.unmodifiable(authors));
}
