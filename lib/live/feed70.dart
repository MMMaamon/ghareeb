part of 'network.dart';

/// The carousel stores an ID, not a prompt or a voter. A fresh audience
/// projection is authoritative, even when a member withdraws the current
/// question while it is on screen.
class _PlaceFeature70 extends StatefulWidget {
  const _PlaceFeature70(this.state);
  final LiveState state;

  @override
  State<_PlaceFeature70> createState() => _PlaceFeatureState70();
}

class _PlaceFeatureState70 extends State<_PlaceFeature70> {
  String? selected;
  double drag = 0;
  int direction = 0;

  @override
  void didUpdateWidget(_PlaceFeature70 oldWidget) {
    super.didUpdateWidget(oldWidget);
    final visible = _homeRounds70(widget.state);
    final newest = visible.firstOrNull;
    final inserted =
        newest != null &&
        !placeRounds69.containsKey(newest.id) &&
        !_homeRounds70(oldWidget.state).any((r) => r.id == newest.id);
    if (widget.state.me?.id != oldWidget.state.me?.id ||
        inserted ||
        !visible.any((r) => r.id == selected)) {
      selected = null;
      direction = 0;
      drag = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final rounds = _homeRounds70(widget.state);
    if (rounds.isEmpty) return const SizedBox.shrink();
    final index = math.max(0, rounds.indexWhere((r) => r.id == selected));
    final current = rounds[index];
    final prompt = placeRounds69.containsKey(current.id)
        ? context.tr(current.prompt)
        : current.prompt;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final multiplier = rtl ? -1 : 1;
    final done =
        (widget.state.place69['answered'] as List? ?? const []).contains(
          current.id,
        ) ||
        _prompts70(widget.state).any(
          (row) =>
              row['id'] == current.id && row['member'] == widget.state.me?.id,
        );
    final language = MaterialLocalizations.of(context);
    final count = language.formatDecimal(rounds.length);
    final page = language.formatDecimal(index + 1);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    void open() => _openPlace69(context, scenario: current.id);
    void move(int delta) {
      if (rounds.length < 2) return;
      setState(() {
        selected = rounds[(index + delta) % rounds.length].id;
        direction = delta * multiplier;
      });
    }

    const accent = Color(0xffffd8aa);
    Widget arrow(bool next) => IconButton(
      key: ValueKey(next ? 'place-home70-next' : 'place-home70-prev'),
      tooltip: next ? context.tr('الموقف التالي') : context.tr('الموقف السابق'),
      onPressed: () => move(next ? 1 : -1),
      color: Colors.white,
      constraints: const BoxConstraints.tightFor(width: 42, height: 44),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      padding: EdgeInsets.zero,
      icon: Icon(
        next ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
      ),
    );
    final control = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        arrow(false),
        Text(
          '$page / $count',
          key: const ValueKey('place-home70-count'),
          textDirection: TextDirection.ltr,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        arrow(true),
      ],
    );

    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(16);
        final wide = box.maxWidth >= 520 && scale < 21;
        final compact = box.maxWidth < 330 || scale > 18;
        final scene = switch (index % 3) {
          0 => const CharacterScene.repair(),
          1 => const CharacterScene.listen(),
          _ => const CharacterScene.invite(),
        };

        final title = Text(
          context.tr('لو كنت مكاني'),
          style: TextStyle(
            fontSize: wide ? 18 : 16,
            fontWeight: FontWeight.w800,
            color: accent,
            height: 1.4,
          ),
        );

        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (wide)
              Padding(
                padding: const EdgeInsets.only(top: 11, bottom: 4),
                child: title,
              )
            else
              Row(
                children: [
                  if (!compact) ...[
                    SizedBox(width: 47, height: 37, child: scene),
                    const SizedBox(width: 7),
                  ],
                  Expanded(child: title),
                  if (rounds.length > 1) control,
                ],
              ),
            Semantics(
              liveRegion: true,
              button: true,
              child: InkWell(
                key: const ValueKey('place-home69'),
                onTap: open,
                borderRadius: BorderRadius.circular(9),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 46),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    // Replace the old text immediately. A cross-fade would retain
                    // revoked questions in the semantics tree until it finishes.
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(current.id),
                      tween: Tween(begin: 0, end: 1),
                      duration: reducedMotion || direction == 0
                          ? Duration.zero
                          : const Duration(milliseconds: 185),
                      curve: Curves.easeOutCubic,
                      builder: (_, value, child) => Transform.translate(
                        offset: Offset((1 - value) * direction * 16, 0),
                        child: child,
                      ),
                      child: Text(
                        prompt,
                        maxLines: wide || compact ? 2 : 3,
                        overflow: TextOverflow.ellipsis,
                        textDirection: contentDirection(prompt, null),
                        style: TextStyle(
                          height: 1.55,
                          fontSize: wide ? 17 : 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Flexible(
                  flex: compact && !done ? 2 : 3,
                  child: TextButton.icon(
                    onPressed: open,
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                    label: Text(
                      done ? context.tr('شوف الردود') : context.tr('ردّك إيه؟'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: accent,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(48, 44),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  flex: 3,
                  child: TextButton.icon(
                    key: const ValueKey('place-home70-create'),
                    onPressed: widget.state.busy || widget.state.offline
                        ? null
                        : () => _createPlace70(context),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: Text(
                      context.tr('اسأل بموقفك'),
                      style: const TextStyle(fontSize: 13),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: const Color(0x1fffffff),
                      disabledForegroundColor: Colors.white60,
                      minimumSize: const Size(48, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
        return GestureDetector(
          onHorizontalDragStart: (_) => drag = 0,
          onHorizontalDragUpdate: (e) => drag += e.primaryDelta ?? 0,
          onHorizontalDragEnd: (e) {
            final velocity = e.primaryVelocity ?? 0;
            final delta = drag.abs() > 38
                ? drag
                : velocity.abs() > 280
                ? velocity
                : 0;
            if (delta != 0) move(delta > 0 ? -multiplier : multiplier);
            drag = 0;
          },
          child: Material(
            color: const Color(0xff322451),
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: [
                    Color(0xff34265e),
                    Color(0xff473282),
                    Color(0xff5b4297),
                  ],
                ),
              ),
              child: CustomPaint(
                painter: _Ripples70(rtl),
                child: Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    wide ? 18 : 13,
                    2,
                    wide ? 10 : 8,
                    4,
                  ),
                  child: wide
                      ? Row(
                          children: [
                            Expanded(child: body),
                            const SizedBox(width: 12),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(width: 118, height: 75, child: scene),
                                if (rounds.length > 1) control,
                              ],
                            ),
                          ],
                        )
                      : body,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Ripples70 extends CustomPainter {
  const _Ripples70(this.rtl);
  final bool rtl;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(rtl ? 64 : size.width - 64, -8);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x16fff4ea);
    for (final radius in [75.0, 96.0, 124.0, 156.0]) {
      canvas.drawCircle(center, radius, arc);
    }
  }

  @override
  bool shouldRepaint(_Ripples70 oldDelegate) => oldDelegate.rtl != rtl;
}

typedef _MissedRound70 = ({Entry root, Entry target, Entry reply});

/// One visible reply per followed author's discussion. A newer reply by the
/// reader means they have already rejoined that thread. This is independent
/// of notification read receipts and of reaction counts.
List<_MissedRound70> _missedRounds70(LiveState s, String query) {
  final board = s.board;
  if (board == null || board.me == null || s.following.isEmpty) return const [];
  final reader = _circleIndex(board);
  final turns = <_MissedRound70>[];
  for (final root in board.threads) {
    if (root.authorId == board.me!.id ||
        !s.following.contains(root.authorId) ||
        !reader.visible(root.id)) {
      continue;
    }
    final replies = _BranchIndex68(board, root).entries.values;
    final last = replies.lastOrNull;
    if (last == null ||
        last.parent != root.id ||
        last.authorId == board.me!.id) {
      continue;
    }
    final target = reader.contextFor(last);
    if (target == null ||
        (query.isNotEmpty &&
            ![
              root,
              target,
              last,
            ].any((item) => item.body.toLowerCase().contains(query)))) {
      continue;
    }
    turns.add((root: root, target: target, reply: last));
  }
  turns.sort((a, b) {
    final newer = b.reply.created.compareTo(a.reply.created);
    return newer != 0 ? newer : a.reply.id.compareTo(b.reply.id);
  });
  return turns;
}

class _MissedCard70 extends StatelessWidget {
  const _MissedCard70({
    super.key,
    required this.turn,
    required this.hidden,
    required this.board,
  });
  final _MissedRound70 turn;
  final bool hidden;
  final Community board;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final root = turn.root;
    final current = turn.reply;
    final nested = turn.target.id != root.id;
    final subject = topics[root.topic]!;
    void open(Entry entry) => _thread(context, entry.id, hidden: hidden);
    Widget excerpt(Entry item, int lines, Color color) => _EntryWords(
      item,
      child: Text(
        item.body,
        textDirection: contentDirection(item.body, null),
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          height: 1.6,
          fontSize: lines == 1 ? 14 : 16,
        ),
      ),
    );
    final speaker = hidden
        ? (current.authorId == root.authorId
              ? context.tr('صاحب الموقف')
              : context.tr('صاحب الردّ'))
        : board.members[current.authorId]!.name;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(15, 12, 15, 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    subject.label,
                    style: TextStyle(
                      color: topicInk(context, subject),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _age(context, current.created),
                  style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
                ),
              ],
            ),
            InkWell(
              key: ValueKey('missed70-root-${root.id}'),
              onTap: () => open(root),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: excerpt(root, 2, c.onSurface),
              ),
            ),
            Material(
              color: c.primaryContainer.withValues(alpha: .46),
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('missed70-latest-${current.id}'),
                onTap: () => open(current),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.tr('آخر ردّ · {0}', [speaker]),
                        style: TextStyle(
                          color: c.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      if (nested)
                        Container(
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          padding: const EdgeInsetsDirectional.only(start: 9),
                          decoration: BoxDecoration(
                            border: BorderDirectional(
                              start: BorderSide(color: c.primary, width: 2),
                            ),
                          ),
                          child: excerpt(turn.target, 1, c.onSurfaceVariant),
                        )
                      else
                        const SizedBox(height: 5),
                      excerpt(current, 3, c.onSurface),
                    ],
                  ),
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  key: ValueKey('missed70-open-${current.id}'),
                  onPressed: () => open(current),
                  icon: const Icon(
                    Icons.subdirectory_arrow_left_rounded,
                    size: 19,
                  ),
                  label: Text(context.tr('افتح الردّ')),
                ),
                TextButton(
                  key: ValueKey('missed70-author-${current.id}'),
                  onPressed: () => _profile(
                    context,
                    current.authorId,
                    revealed: !hidden,
                    fromEntry: current,
                  ),
                  child: Text(context.tr('شوف مواقفه')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
