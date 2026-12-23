part of 'network.dart';

/// Start with the author's selections in their chosen order. Fill any
/// remaining slots with public responses from other discussions. A fallback
/// is never labelled as chosen, and an orphaned reply is never a sample.
typedef _Spotlight = ({Entry own, Entry? prompt, StoryPick? pick});

List<_Spotlight> _spotlights(
  Community board,
  String person,
  List<StoryPick> picks,
  _PortraitReader reader,
) {
  final index = _circleIndex(board);
  final seen = <String>{};
  final rows = <_Spotlight>[];
  void include(Entry? own, [StoryPick? pick]) {
    if (own == null ||
        own.authorId != person ||
        !index.visible(own.id) ||
        !seen.add(own.parent ?? own.id)) {
      return;
    }
    final prompt = index.contextFor(own) ?? board.entries[own.quoteId];
    rows.add((own: own, prompt: prompt, pick: pick));
  }

  for (final pick in picks) {
    if (rows.length == 3) return rows;
    include(board.entries[pick.post], pick);
  }
  // In unfilled slots, prefer the writer's actual reply after hearing
  // back. Each slot must still be from a different discussion.
  for (final path in reader.paths) {
    if (rows.length == 3) return rows;
    if (!rows.any((row) => row.own.topic == path.root.topic)) {
      include(path.lines.last);
    }
  }
  // Diversify topics before using a second example from the same one.
  for (final e in reader.replies) {
    if (rows.length == 3) return rows;
    if (!rows.any((row) => row.own.topic == e.topic)) include(e);
  }
  for (final e in reader.replies) {
    if (rows.length == 3) return rows;
    include(e);
  }
  for (final row
      in reader.groups[_PortraitSection.stories] ??
          const <_PortraitExample>[]) {
    if (rows.length == 3) break;
    include(row.own);
  }
  return rows;
}

class _PortraitReel extends StatelessWidget {
  const _PortraitReel({
    required this.rows,
    required this.position,
    required this.originId,
    required this.board,
    required this.revealed,
    required this.select,
    required this.open,
    required this.sameConversation,
    required this.onTrace,
    required this.self,
  });

  final List<_Spotlight> rows;
  final int position;
  final String? originId;
  final Community board;
  final bool revealed;
  final bool self;
  final ValueChanged<int> select;
  final VoidCallback open;
  final bool sameConversation;
  final VoidCallback? onTrace;

  @override
  Widget build(BuildContext context) {
    final row = rows[position];
    final surface = _ConversationInk78(
      Theme.of(context).brightness == Brightness.dark,
    );
    final own = row.own;
    final prompt = row.prompt;
    final pick = row.pick;
    final formatter = MaterialLocalizations.of(context);
    const accent = Color(0xffffd3ab);
    final ink = Colors.white.withValues(alpha: .91);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 170);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    String tabLabel(_Spotlight row) => row.own.id == originId
        ? (row.own.parent == null
              ? context.tr('المنشور الأصلي')
              : context.tr('الردّ اللي شدّك'))
        : row.pick?.lens.label ??
              topics[row.own.topic]?.label ??
              context.tr('النقاش');
    final tabLabels = rows.map(tabLabel).toList();
    Widget tab(int i) {
      final active = i == position;
      final topic = tabLabels[i];
      final label = tabLabels.where((s) => s == topic).length > 1
          ? '$topic · ${formatter.formatDecimal(i + 1)}'
          : topic;
      return Expanded(
        child: Semantics(
          selected: active,
          button: true,
          label: context.tr('الموقف {0} من {1}', [
            formatter.formatDecimal(i + 1),
            formatter.formatDecimal(rows.length),
          ]),
          child: InkWell(
            key: ValueKey('spotlight-tab-$i'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => select(i),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: duration,
                    height: 4,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(5),
                      color: active
                          ? accent
                          : Colors.white.withValues(alpha: .25),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                      color: active ? accent : ink,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget quote(String body, {required bool main}) => Text(
      body.replaceAll(RegExp(r'\s+'), ' '),
      textDirection: contentDirection(body, null),
      maxLines: main ? 4 : 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: main ? 17 : 15,
        height: 1.65,
        color: main ? surface.words : ink,
        fontWeight: main ? FontWeight.w600 : FontWeight.w400,
      ),
    );
    final writer = self ? context.tr('بكلامي') : context.tr('بكلامه');
    final chosen = self
        ? context.tr('من اختياراتي')
        : context.tr('من اختياراته');
    double distance = 0;
    return GestureDetector(
      onHorizontalDragStart: rows.length < 2 ? null : (_) => distance = 0,
      onHorizontalDragUpdate: rows.length < 2
          ? null
          : (d) => distance += d.delta.dx,
      onHorizontalDragEnd: rows.length < 2
          ? null
          : (d) {
              final speed = d.primaryVelocity ?? 0;
              if (distance.abs() < 44 && speed.abs() < 320) return;
              final right = distance.abs() >= 44 ? distance > 0 : speed > 0;
              final next = position + (right == rtl ? 1 : -1);
              if (next >= 0 && next < rows.length) select(next);
            },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.length == 4 &&
              (MediaQuery.sizeOf(context).width < 460 ||
                  MediaQuery.textScalerOf(context).scale(14) > 17)) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [tab(0), tab(1)],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [tab(2), tab(3)],
            ),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (var i = 0; i < rows.length; i++) tab(i)],
            ),
          const SizedBox(height: 5),
          InkWell(
            key: ValueKey('spotlight-open-${own.id}'),
            borderRadius: BorderRadius.circular(14),
            onTap: open,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (prompt != null) ...[
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(5, 1, 5, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.format_quote_rounded,
                          color: accent,
                          size: 22,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                prompt.authorId == own.authorId
                                    ? context.tr('الموقف في البداية')
                                    : context.tr('الطرف التاني'),
                                style: const TextStyle(
                                  color: accent,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              _EntryWords(
                                prompt,
                                onDark: true,
                                child: quote(prompt.body, main: false),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Ink(
                  decoration: BoxDecoration(
                    color: surface.fill(true),
                    borderRadius: const BorderRadiusDirectional.only(
                      topStart: Radius.circular(5),
                      topEnd: Radius.circular(17),
                      bottomStart: Radius.circular(17),
                      bottomEnd: Radius.circular(17),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      13,
                      9,
                      13,
                      10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                pick == null ? writer : '$writer · $chosen',
                                style: TextStyle(
                                  color: surface.label(true),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.open_in_new_rounded,
                              size: 17,
                              color: surface.label(true),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        _EntryWords(
                          own,
                          onDark: surface.dark,
                          child: quote(own.body, main: true),
                        ),
                      ],
                    ),
                  ),
                ),
                if (prompt == null && pick != null && pick.note.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 5, end: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.tr('ليه الاختيار ده؟'),
                          style: const TextStyle(
                            color: accent,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        quote(pick.note, main: false),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (conversationAfter78(board, _circleIndex(board), own)
              case final pair?)
            _NextTurns78(
              key: ValueKey((own.id, pair.answer.id, pair.back?.id)),
              own: own,
              pair: pair,
              viewer: board.me!.id,
              avatar: revealed ? board.members[own.authorId]?.avatar : null,
            ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 4,
            spacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (onTrace != null)
                FilledButton.icon(
                  key: const ValueKey('profile-path70'),
                  onPressed: onTrace,
                  icon: const Icon(Icons.forum_outlined, size: 17),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 46),
                    backgroundColor: accent,
                    foregroundColor: const Color(0xff2a1f45),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                  ),
                  label: Text(
                    sameConversation
                        ? context.tr('من أول ردّ لآخره')
                        : self
                        ? context.tr('موقف تاني')
                        : context.tr('شوفه في موقف تاني'),
                    textAlign: TextAlign.center,
                  ),
                ),
              TextButton.icon(
                key: const ValueKey('profile-thread70'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 7,
                  ),
                ),
                onPressed: open,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(context.tr('افتح النقاش كامل')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
