part of 'network.dart';

typedef _Prompt = ({Entry root, Entry source, Entry prompt});

/// The middle speaker chooses how to describe their contribution. Neither
/// the wording nor a reaction is enough to infer a question or disagreement.
List<_Prompt> _promptRows(List<Encounter> rows) => [
  for (final row in rows)
    if (row.response.kind == 'reply' &&
        (row.response.replyStyle == ReplyStyle.ask ||
            row.response.replyStyle == ReplyStyle.disagree))
      (root: row.root, source: row.prompt, prompt: row.response),
];

List<_Prompt> _prompts(Community board) => _promptRows(_publicReplies(board));

typedef _Dialogue = ({Entry root, Entry source, Entry prompt, Entry response});

/// Only two people and two exact reply edges. Build on the same visibility
/// walk as the profile. Missing ancestors and replies to siblings must never
/// be turned into a conversation. Pick the first visible direct return.
List<_Dialogue> _dialogues(Community board) {
  final rows = _publicReplies(board);
  final pending = {for (final p in _promptRows(rows)) p.prompt.id: p};
  final cards = <_Dialogue>[];
  for (final row in rows.reversed) {
    final p = pending[row.prompt.id];
    if (p == null ||
        row.root.id != p.root.id ||
        row.response.authorId != p.source.authorId ||
        row.response.kind != 'reply' ||
        row.response.replyTo != p.prompt.id) {
      continue;
    }
    pending.remove(p.prompt.id);
    cards.add((
      root: p.root,
      source: p.source,
      prompt: p.prompt,
      response: row.response,
    ));
  }
  return cards.reversed.toList(growable: false);
}

enum _DialogueScope {
  all,
  ask,
  disagree,
  mine;

  bool matches(_Dialogue d, String viewer) => switch (this) {
    all => true,
    ask => d.prompt.replyStyle == ReplyStyle.ask,
    disagree => d.prompt.replyStyle == ReplyStyle.disagree,
    mine => d.source.authorId == viewer || d.prompt.authorId == viewer,
  };

  String label(BuildContext context) => switch (this) {
    all => context.tr('الكل'),
    ask => context.tr('بعد سؤال'),
    disagree => context.tr('وقت الاختلاف'),
    mine => context.tr('حواراتي'),
  };
}

class _DialogueCard extends ConsumerWidget {
  const _DialogueCard({
    super.key,
    required this.dialogue,
    required this.hidden,
    this.compact = false,
  });
  final _Dialogue dialogue;
  final bool hidden, compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = dialogue;
    final viewer = ref.watch(liveProvider.select((s) => s.me?.id));
    final c = Theme.of(context).colorScheme;
    final style = d.prompt.replyStyle!;
    final radius = BorderRadius.circular(14);
    Widget turn(
      String label,
      Entry e, {
      bool middle = false,
      bool last = false,
    }) {
      final accent = middle ? c.tertiary : c.primary;
      return Padding(
        padding: EdgeInsetsDirectional.only(
          start: middle ? 22 : 0,
          end: middle ? 0 : 16,
          bottom: 6,
        ),
        child: Material(
          borderRadius: radius,
          color: Color.alphaBlend(
            accent.withValues(alpha: middle ? .085 : .052),
            c.surface,
          ),
          child: InkWell(
            key: ValueKey('live-dialogue-turn-${e.id}'),
            borderRadius: radius,
            onTap: () => _thread(context, e.id, hidden: hidden),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        middle
                            ? (style == ReplyStyle.ask
                                  ? Icons.help_outline_rounded
                                  : Icons.forum_outlined)
                            : (last
                                  ? Icons.record_voice_over_outlined
                                  : Icons.format_quote_rounded),
                        size: 18,
                        color: accent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          last && e.replyStyle != null
                              ? '$label · ${e.replyStyle!.label}'
                              : label,
                          style: TextStyle(
                            color: accent,
                            height: 1.45,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _EntryWords(
                    e,
                    child: Text(
                      e.body,
                      textDirection: contentDirection(e.body, null),
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.65,
                        color: c.onSurface,
                      ),
                      maxLines: compact ? 3 : (last ? 6 : 4),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact) ...[
          _MemberBar(
            memberId: d.source.authorId,
            time: d.response.created,
            fromEntry: d.source,
            hidden: hidden,
          ),
          const SizedBox(height: 6),
        ],
        turn(
          d.source.authorId == viewer
              ? "${context.tr('أنت')} · ${context.tr('بداية الكلام')}"
              : context.tr('بداية الكلام'),
          d.source,
        ),
        turn(
          d.prompt.authorId == viewer
              ? "${context.tr('أنت')} · ${style.label}"
              : style == ReplyStyle.ask
              ? context.tr('حد سأله')
              : context.tr('حد اختلف معاه'),
          d.prompt,
          middle: true,
        ),
        turn(
          d.response.authorId == viewer
              ? context.tr('ردّك')
              : context.tr('ورجع ردّ'),
          d.response,
          last: true,
        ),
        if (!compact) ...[
          _EntryActions(entryId: d.response.id, inThread: true, hidden: hidden),
          const Divider(height: 10),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: ValueKey('live-dialogue-context-${d.response.id}'),
            icon: const Icon(Icons.forum_outlined, size: 19),
            onPressed: () => _thread(context, d.response.id, hidden: hidden),
            label: Text(context.tr('اقرأ النقاش كامل')),
          ),
        ),
      ],
    );
    if (compact) return content;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: content,
      ),
    );
  }
}
