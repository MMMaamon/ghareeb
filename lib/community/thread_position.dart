part of 'entry_card.dart';

/// A single in-memory reading position, never persisted. No reply text
/// or names. Store an anchor, not a list index, so changing the width or
/// inserting newer comments above it does not send the reader elsewhere.
class _ReadingPlace {
  const _ReadingPlace(this.scope, this.offset, this.highlight, this.anchor);
  final _ThreadScope scope;
  final double offset;
  final String? highlight;
  final ({String id, String author})? anchor;

  bool available(Community? board, Object repository) {
    if (!scope.accepts(repository, board)) return false;
    final mark = anchor;
    if (mark == null) return true;
    final row = board?.entries[mark.id];
    return row?.parent == scope.id && row?.authorId == mark.author;
  }
}

typedef _Checkpoint = ({_ReadingPlace place, _ReplyOrder order});

/// Home can see visible thread IDs, never private anchors or member details.
/// Each item is resolved against the current board when displayed or opened.
// Select from the session directly. During a pop, TickerMode resumes the
// underlying feed mid-frame, when a derived provider cannot invalidate it.
final readingTrailProvider = _readingSession.select(
  (recent) => List<String>.unmodifiable(recent.keys.toList().reversed),
);

final _readingSession =
    NotifierProvider<_ReadingSession, Map<String, _Checkpoint>>(
      _ReadingSession.new,
    );

class _ReadingSession extends Notifier<Map<String, _Checkpoint>> {
  static const _limit = 16;

  @override
  Map<String, _Checkpoint> build() {
    final repository = ref.watch(repositoryProvider);
    // Keep observing even while every thread is closed. A block followed by
    // an unblock between frames must permanently remove the old position.
    final subscription = ref.container.listen(communityProvider, (_, next) {
      if (!ref.mounted) return;
      final kept = Map.of(state)
        ..removeWhere(
          (_, mark) => !mark.place.available(next.asData?.value, repository),
        );
      if (kept.length != state.length) state = Map.unmodifiable(kept);
    });
    ref.onDispose(subscription.close);
    return const {};
  }

  void forget(String id) {
    if (state.containsKey(id)) {
      state = Map.unmodifiable(Map.of(state)..remove(id));
    }
  }

  void clear() => state = const {};

  void remember(_ReadingPlace place, _ReplyOrder order) {
    if (place.anchor == null) return;
    final id = place.scope.id;
    final next = Map.of(state)..remove(id);
    next[id] = (place: place, order: order);
    if (next.length > _limit) next.remove(next.keys.first);
    state = Map.unmodifiable(next);
  }
}

class _ReplyPositions {
  final _keys = <String, GlobalKey>{};

  GlobalKey key(String id) => _keys.putIfAbsent(id, () => GlobalKey());

  // A changed board or sort can assign a different list index to every row.
  void clear() => _keys.clear();

  static double? top(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
  }

  _ReadingPlace capture(
    _ThreadScope scope,
    Community board,
    ScrollPosition scroll,
    String? highlight, {
    bool forNextVisit = false,
  }) {
    final pixels = scroll.pixels;
    // If the header is still visible, use the first reply below it.
    // A local jump, in contrast, needs the exact offset within the header.
    _ReadingPlace? first;
    final edge = pixels + (forNextVisit ? scroll.viewportDimension : 0);
    for (final row in _keys.entries) {
      final start = top(row.value);
      if (start == null || start > edge) continue;
      final box = row.value.currentContext!.findRenderObject()! as RenderBox;
      final entry = board.entries[row.key];
      if (entry == null ||
          entry.parent != scope.id ||
          start + box.size.height <= pixels) {
        continue;
      }
      final mark = _ReadingPlace(
        scope,
        pixels - start,
        forNextVisit ? entry.id : highlight,
        (id: entry.id, author: entry.authorId),
      );
      if (start <= pixels) return mark;
      if (first == null || mark.offset > first.offset) first = mark;
    }
    // The original post or the sorting controls are at the top.
    return first ?? _ReadingPlace(scope, pixels, highlight, null);
  }
}
