part of 'network.dart';

/// The profile remembers which contribution was tapped without retaining a
/// snapshot of that member's words on the navigation stack.
typedef _Origin78 = ({
  String id,
  DateTime created,
  String? parent,
  String? replyTo,
  String? quote,
});

_Origin78 _origin78(Entry e) => (
  id: e.id,
  created: e.created,
  parent: e.parent,
  replyTo: e.replyTo,
  quote: e.quoteId,
);

bool _originAvailable78(Community b, String author, _Origin78? origin) {
  if (origin == null) return true;
  final current = b.entries[origin.id];
  return current != null &&
      current.authorId == author &&
      _origin78(current) == origin &&
      _circleIndex(b).visible(origin.id);
}

/// The opener is the reader's choice. Never present it as the author's pick,
/// and never evict a different item explicitly picked by the author.
List<_Spotlight> _startHere78(
  Community board,
  String person,
  String? id,
  List<_Spotlight> selected,
  List<StoryPick> picks,
) {
  if (id == null) return selected;
  final own = board.entries[id];
  final index = _circleIndex(board);
  if (own == null || own.authorId != person || !index.visible(id)) {
    return const [];
  }
  final root = own.parent ?? own.id;
  final chosen = picks.where((p) => p.post == id).firstOrNull;
  final result = <_Spotlight>[
    (
      own: own,
      prompt: index.contextFor(own) ?? board.entries[own.quoteId],
      pick: chosen,
    ),
  ];
  for (final row in selected) {
    if (row.own.id == id) continue;
    if (row.pick == null &&
        (result.length >= 3 || (row.own.parent ?? row.own.id) == root)) {
      continue;
    }
    result.add(row);
  }
  return result;
}

// The surrounding cover stays violet in both themes. Match the text,
// translation controls and fill to the actual message surface.
final class _ConversationInk78 {
  const _ConversationInk78(this.dark);
  final bool dark;
  Color get words => dark ? const Color(0xfffbf8ff) : const Color(0xff211d40);
  Color label(bool owner) => owner
      ? dark
            ? const Color(0xffded2ff)
            : const Color(0xff57409b)
      : dark
      ? const Color(0xffffd3ab)
      : const Color(0xff83401b);
  Color fill(bool owner) => owner
      ? dark
            ? const Color(0xff413666)
            : const Color(0xfff9f8ff)
      : dark
      ? const Color(0xff513447)
      : const Color(0xffffeddb);
}

/// Keep other speakers anonymous even if the reader revealed this profile.
/// The two fixed poses illustrate a turn in conversation. Only the profile
/// owner may show their chosen portrait here, after explicit disclosure.
class _NextTurns78 extends ConsumerStatefulWidget {
  const _NextTurns78({
    super.key,
    required this.own,
    required this.pair,
    required this.viewer,
    required this.avatar,
  });

  final Entry own;
  final PublicFollowUp78 pair;
  final String viewer;
  final int? avatar;

  @override
  ConsumerState<_NextTurns78> createState() => _NextTurnsState78();
}

class _NextTurnsState78 extends ConsumerState<_NextTurns78> {
  bool expanded = false;

  bool _available() {
    if (!mounted || !canOpenPage(context)) return false;
    final now = ref.read(liveProvider);
    final b = now.board;
    if (b == null || now.me?.id != widget.viewer || !now.signedIn) {
      return false;
    }
    for (final item in [widget.own, widget.pair.answer, ?widget.pair.back]) {
      if (!_circleAnchorMatches(b, item)) return false;
    }
    final current = conversationAfter78(
      b,
      _circleIndex(b),
      b.entries[widget.own.id]!,
    );
    return current?.answer.id == widget.pair.answer.id &&
        current?.back?.id == widget.pair.back?.id;
  }

  @override
  Widget build(BuildContext context) {
    final pair = widget.pair;
    final style = _ConversationInk78(
      Theme.of(context).brightness == Brightness.dark,
    );
    final motion = !MediaQuery.disableAnimationsOf(context);
    const amber = Color(0xffffd3ab);
    final label = expanded
        ? context.tr('إخفاء الردود الإضافية')
        : context.tr('شوف اللي حصل بعدها');

    Widget line(Entry entry, bool returning) {
      final theirs = entry.authorId != widget.viewer;
      final role = !theirs
          ? context.tr('كلامك')
          : returning
          ? context.tr('رجع وردّ')
          : context.tr('ردّ الطرف التاني');
      final ink = style.label(returning);
      final avatar = returning ? widget.avatar : null;
      final face = ExcludeSemantics(
        child: CharacterPose(
          index: avatar ?? (returning ? 7 : 4),
          size: 34,
          fallback: '',
        ),
      );
      void open() {
        if (_available()) _thread(context, entry.id, hidden: true);
      }

      final bubble = Expanded(
        child: Material(
          color: style.fill(returning),
          borderRadius: BorderRadiusDirectional.only(
            topStart: Radius.circular(returning ? 5 : 16),
            topEnd: Radius.circular(returning ? 16 : 5),
            bottomStart: const Radius.circular(16),
            bottomEnd: const Radius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('after78-line-${entry.id}'),
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          role,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.55,
                            color: ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Icon(Icons.open_in_new_rounded, size: 15, color: ink),
                    ],
                  ),
                  const SizedBox(height: 3),
                  _EntryWords(
                    entry,
                    onDark: style.dark,
                    child: Text(
                      entry.body,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      textDirection: contentDirection(entry.body, null),
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.6,
                        color: style.words,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (returning) ...[face, const SizedBox(width: 8)],
            bubble,
            if (!returning) ...[const SizedBox(width: 8), face],
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Semantics(
          expanded: expanded,
          child: TextButton(
            key: ValueKey('after78-toggle-${widget.own.id}'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: .10),
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () {
              if (_available()) setState(() => expanded = !expanded);
            },
            child: Row(
              children: [
                const ExcludeSemantics(
                  child: SizedBox(
                    width: 46,
                    height: 32,
                    child: CharacterScene.listen(),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: expanded ? .5 : 0,
                  duration: motion
                      ? const Duration(milliseconds: 160)
                      : Duration.zero,
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: amber,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          TweenAnimationBuilder<double>(
            duration: motion
                ? const Duration(milliseconds: 180)
                : Duration.zero,
            tween: Tween(begin: 0.0, end: 1.0),
            curve: Curves.easeOut,
            builder: (_, v, child) => Opacity(
              opacity: v,
              child: Transform.translate(
                offset: Offset(0, 6 * (1 - v)),
                child: child,
              ),
            ),
            child: Column(
              children: [
                line(pair.answer, false),
                if (pair.back case final again?) line(again, true),
              ],
            ),
          ),
      ],
    );
  }
}
