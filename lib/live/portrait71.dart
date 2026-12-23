part of 'network.dart';

/// The writer selected these public formats. Do not attempt to infer a
/// sentiment, personality or intention from anyone's wording or reactions.
enum _PortraitFormat71 { voice, move }

Enum? _portraitAction71(Entry e) {
  if (e.isVoice) return _PortraitFormat71.voice;
  if (e.move != null) return _PortraitFormat71.move;
  return e.checkIn ?? e.understanding ?? e.heard ?? e.replyStyle;
}

String _portraitActionTitle71(BuildContext context, Enum action) =>
    switch (action) {
      ReplyStyle value => value.label,
      CheckIn value => value.label,
      Understanding value => value.label,
      Heard value => value.label,
      _PortraitFormat71.voice => context.tr('هتقول إيه؟'),
      _ => context.tr('أول خطوة'),
    };

/// Each side has one exact addressee. The optional return must come from
/// that speaker, directed at the featured contribution (never a sibling).
class _PortraitSpoken71 {
  const _PortraitSpoken71(this.root, this.source, this.own, this.answer);
  final Entry root, source, own;
  final Entry? answer;
  bool differs(_PortraitSpoken71 other) =>
      source.authorId != other.source.authorId && root.id != other.root.id;

  bool available(Community board) {
    for (final e in [root, source, own, if (answer case final a?) a]) {
      if (!_circleAnchorMatches(board, e) ||
          _portraitAction71(board.entries[e.id]!) != _portraitAction71(e)) {
        return false;
      }
    }
    return true;
  }
}

class _PortraitPair71 {
  const _PortraitPair71(this.action, this.first, this.second);
  final Enum action;
  final _PortraitSpoken71 first, second;
  bool available(Community board) =>
      first.available(board) && second.available(board);
}

/// Build a small reading list in linear time. The first example for each
/// format has priority over repeating an earlier format. No popularity data.
List<_PortraitPair71> _portraitPairs71(
  Community board,
  List<Entry> replies,
  Map<String, Entry> answers,
) {
  final index = _circleIndex(board);
  final buckets = <Enum, List<_PortraitSpoken71>>{};
  for (final own in replies) {
    final action = _portraitAction71(own);
    final source = index.contextFor(own);
    final root = board.entries[own.parent];
    if (action == null ||
        source == null ||
        root == null ||
        source.authorId == own.authorId) {
      continue;
    }
    final answer = answers[own.id];
    final matches =
        answer != null &&
        answer.authorId == source.authorId &&
        index.contextFor(answer)?.id == own.id;
    (buckets[action] ??= []).add(
      _PortraitSpoken71(root, source, own, matches ? answer : null),
    );
  }
  final pairs = <_PortraitPair71>[], more = <_PortraitPair71>[];
  for (final action in <Enum>[
    Understanding.check,
    CheckIn.ask,
    ReplyStyle.disagree,
    ReplyStyle.support,
    ReplyStyle.rethink,
    ...Heard.values,
    ReplyStyle.ask,
    ReplyStyle.relate,
    _PortraitFormat71.voice,
    _PortraitFormat71.move,
    Understanding.clarify,
    Understanding.confirm,
    CheckIn.update,
  ]) {
    final rows = buckets[action];
    if (rows == null || rows.length < 2) continue;
    final ordered = [
      for (final r in rows)
        if (r.answer != null) r,
      for (final r in rows)
        if (r.answer == null) r,
    ];
    var first = ordered.first;
    var second = ordered.where(first.differs).firstOrNull;
    if (second == null) {
      // A spoke to X on T1 and T2 and to Y on T1. The newest (X,T1)
      // cannot be used, but (Y,T1) and (X,T2) form a valid pair.
      final alternative = ordered
          .where((r) => r.source.authorId != first.source.authorId)
          .firstOrNull;
      if (alternative == null) continue;
      first = alternative;
      second = ordered.where(first.differs).firstOrNull;
      if (second == null) continue;
    }
    pairs.add(_PortraitPair71(action, first, second));
    final used = {first.root.id, second.root.id};
    for (final candidate in ordered) {
      if (used.contains(candidate.root.id)) continue;
      final anchor = first.differs(candidate) ? first : second;
      if (!anchor.differs(candidate)) continue;
      used.add(candidate.root.id);
      more.add(_PortraitPair71(action, anchor, candidate));
    }
  }
  return List.unmodifiable([...pairs, ...more]);
}

class _PortraitCompareLink71 extends ConsumerWidget {
  const _PortraitCompareLink71({required this.pairs, required this.viewer});
  final List<_PortraitPair71> pairs;
  final String viewer;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ink = _heardInk(context);
    return FilledButton.tonalIcon(
      key: const ValueKey('portrait-compare71'),
      onPressed: () {
        final board = ref.read(liveProvider).board;
        if (!canOpenPage(context) ||
            !_readCommunity72(ref) ||
            board == null ||
            board.me?.id != viewer ||
            !pairs.first.available(board)) {
          return;
        }
        pushPage<void>(
          context,
          (_) => _PortraitCompare71(pairs: pairs, viewer: viewer),
          private: true,
        );
      },
      style: FilledButton.styleFrom(
        foregroundColor: ink,
        backgroundColor: ink.withValues(alpha: .1),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      icon: const SizedBox(
        width: 34,
        height: 30,
        child: CharacterScene.listen(),
      ),
      label: Text(context.tr('مع ناس مختلفة'), textAlign: TextAlign.center),
    );
  }
}

class _PortraitCompare71 extends ConsumerStatefulWidget {
  const _PortraitCompare71({required this.pairs, required this.viewer});
  final List<_PortraitPair71> pairs;
  final String viewer;
  @override
  ConsumerState<_PortraitCompare71> createState() => _PortraitCompareState71();
}

class _PortraitCompareState71 extends ConsumerState<_PortraitCompare71> {
  int position = 0;
  bool masked = true;
  final retired = <int>{};

  // An open comparison never substitutes a different speaker on revocation.
  // Even a short block between two renders invalidates the previous words.
  Community? _check(LiveState state) {
    final board = state.board;
    if (!state.signedIn || board == null || board.me?.id != widget.viewer) {
      retired.addAll(Iterable.generate(widget.pairs.length));
      return null;
    }
    for (var i = 0; i < widget.pairs.length; i++) {
      if (!retired.contains(i) && !widget.pairs[i].available(board)) {
        retired.add(i);
      }
    }
    return retired.contains(position) ? null : board;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveProvider, (_, value) => _check(value));
    final board = _check(ref.watch(liveProvider));
    final available = board != null && _community72(ref);
    final pair = widget.pairs[position];
    final remaining = [
      for (var i = 0; i < widget.pairs.length; i++)
        if (!retired.contains(i)) i,
    ];
    final c = Theme.of(context).colorScheme;
    bool current() =>
        mounted &&
        canOpenPage(context) &&
        identical(pair, widget.pairs[position]) &&
        _readCommunity72(ref) &&
        _check(ref.read(liveProvider)) != null;
    void change(int delta) {
      if (!current() || remaining.length < 2) return;
      final next =
          remaining[(remaining.indexOf(position) + delta) % remaining.length];
      if (retired.contains(next)) return;
      setState(() {
        position = next;
        masked = true;
      });
    }

    Widget example(_PortraitSpoken71 row, bool first) {
      String label(String id, String fallback) {
        if (id == widget.viewer) return context.tr('أنت');
        return masked ? fallback : board!.members[id]!.name;
      }

      return _PortraitExample71(
        row: row,
        peer: label(
          row.source.authorId,
          first ? context.tr('الشخص الأول') : context.tr('الشخص التاني'),
        ),
        writer: row.own.authorId == widget.viewer
            ? context.tr('ردّك')
            : label(row.own.authorId, context.tr('صاحب البروفايل')),
        open: (entry) {
          if (current()) _thread(context, entry.id, hidden: true);
        },
        first: first,
      );
    }

    final wide =
        MediaQuery.sizeOf(context).width >= 760 &&
        MediaQuery.textScalerOf(context).scale(16) <= 21;
    return Scaffold(
      key: const ValueKey('compare71'),
      appBar: AppBar(
        leading: BackButton(
          key: const ValueKey('compare71-back'),
          onPressed: () => closePage(context),
        ),
        title: Text(
          context.tr('مع ناس مختلفة'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (available)
            IconButton(
              key: const ValueKey('compare71-mask'),
              tooltip: masked
                  ? context.tr('إظهار الألقاب')
                  : context.tr('إخفاء الألقاب'),
              icon: Icon(
                masked
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () {
                if (current()) setState(() => masked = !masked);
              },
            ),
        ],
      ),
      body: SafeArea(
        child: !available
            ? Center(
                child: Text(
                  context.tr('المواقف دي مبقتش متاحة.'),
                  key: const ValueKey('compare71-unavailable'),
                ),
              )
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 960 : 600),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(13, 7, 13, 9),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 47,
                                  height: 45,
                                  child: CharacterScene.invite(),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    _portraitActionTitle71(
                                      context,
                                      pair.action,
                                    ),
                                    key: const ValueKey('compare71-action'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: c.primary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            if (remaining.length > 1)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (remaining.length > 2)
                                    IconButton(
                                      key: const ValueKey('compare71-previous'),
                                      tooltip: context.tr('الموقف السابق'),
                                      icon: const Icon(
                                        Icons.arrow_back_rounded,
                                      ),
                                      onPressed: () => change(-1),
                                    ),
                                  Flexible(
                                    child: FilledButton.tonalIcon(
                                      key: const ValueKey('compare71-next'),
                                      icon: const Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 19,
                                      ),
                                      onPressed: () => change(1),
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                      ),
                                      label: Text(context.tr('مثال تاني')),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          key: ValueKey('compare71-scroll-$position'),
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                          child: wide
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: example(pair.first, true)),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: example(pair.second, false),
                                    ),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    example(pair.first, true),
                                    const SizedBox(height: 12),
                                    example(pair.second, false),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _PortraitExample71 extends StatelessWidget {
  const _PortraitExample71({
    required this.row,
    required this.peer,
    required this.writer,
    required this.open,
    required this.first,
  });
  final _PortraitSpoken71 row;
  final String peer, writer;
  final ValueChanged<Entry> open;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[row.root.topic];
    final accent = first ? _heardInk(context) : _otherInk71(c);
    final title = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: accent,
      fontWeight: FontWeight.w800,
    );
    Widget quote(Entry entry, bool returned) {
      final text = entry.isVoice ? entry.spokenLine : entry.body;
      return InkWell(
        key: ValueKey('compare71-quote-${entry.id}'),
        onTap: () => open(entry),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (returned) ...[
                Text('$peer · ${context.tr('ورجع ردّ')}', style: title),
                const SizedBox(height: 2),
              ],
              Text(
                text,
                textDirection: contentDirection(text, null),
                overflow: TextOverflow.ellipsis,
                maxLines: 3,
                style: TextStyle(
                  color: c.onSurfaceVariant,
                  fontSize: 15,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Material(
      key: ValueKey('compare71-row-${row.own.id}'),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      color: c.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
            color: accent.withValues(alpha: .08),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    topic == null ? peer : '$peer · ${topic.label}',
                    style: title,
                  ),
                ),
                IconButton(
                  key: ValueKey('compare71-thread-${row.own.id}'),
                  tooltip: context.tr('افتح النقاش كامل'),
                  onPressed: () => open(row.own),
                  icon: Icon(
                    Icons.open_in_new_rounded,
                    size: 19,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
          quote(row.source, false),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Material(
              color: c.primary.withValues(alpha: .075),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('compare71-reply-${row.own.id}'),
                onTap: () => open(row.own),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        row.own.move == null
                            ? writer
                            : '$writer · ${row.own.move!.label}',
                        style: title?.copyWith(color: c.primary),
                      ),
                      const SizedBox(height: 3),
                      _CircleWords(row.own),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (row.answer case final answer?) quote(answer, true),
        ],
      ),
    );
  }

  Color _otherInk71(ColorScheme c) => c.brightness == Brightness.dark
      ? const Color(0xffffc285)
      : const Color(0xff92420e);
}
