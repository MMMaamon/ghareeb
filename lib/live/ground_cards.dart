part of 'network.dart';

/// Resolve each card against this viewer's current snapshot. In particular,
/// a removed follow-up must not leave its words or its actions on screen.
class _GroundCard extends ConsumerWidget {
  const _GroundCard({super.key, required this.turn, required this.hidden});
  final _GroundTurn turn;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    if (!_community72(ref) || board == null || board.me == null) {
      return const SizedBox.shrink();
    }
    final current = _groundIndex(board).bySplit[turn.split.id];
    if (current == null ||
        current.source.id != turn.source.id ||
        current.source.authorId != turn.source.authorId ||
        current.split.authorId != turn.split.authorId ||
        current.split.parent != turn.split.parent) {
      return const SizedBox.shrink();
    }
    return _ConversationPreview(
      board: board,
      hidden: hidden,
      source: current.source,
      response: current.split,
      follow: current.follow,
    );
  }
}

class _RecentCard extends ConsumerWidget {
  const _RecentCard({
    super.key,
    required this.source,
    required this.reply,
    required this.hidden,
  });
  final Entry source, reply;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    if (!_community72(ref) || board == null || board.me == null) {
      return const SizedBox.shrink();
    }
    final current = _recentIndex(board)[reply.id];
    if (current == null ||
        current.prompt.id != source.id ||
        current.prompt.authorId != source.authorId ||
        current.response.authorId != reply.authorId ||
        current.response.parent != reply.parent ||
        current.response.ground != null) {
      return const SizedBox.shrink();
    }
    return _ConversationPreview(
      board: board,
      hidden: hidden,
      source: current.prompt,
      response: current.response,
    );
  }
}

/// Keep the earlier words as context, then show each speaker's own turn.
/// Only the bottom turn gets the action bar, so 'Reply' never silently
/// addresses the author of a parent post instead of the visible speaker.
class _ConversationPreview extends StatelessWidget {
  const _ConversationPreview({
    required this.board,
    required this.hidden,
    required this.source,
    required this.response,
    this.follow,
  });
  final Community board;
  final bool hidden;
  final Entry source, response;
  final Entry? follow;

  String _replyLabel(BuildContext context) {
    final entry = response;
    if (entry.heard case final mode?) return mode.label;
    if (entry.isVoice) return context.tr('لو مكانك هقول');
    if (entry.ground != null) return Ground.split.label;
    if (entry.checkIn case final care?
        when _careIndex(board).contains(entry.id)) {
      return care == CheckIn.ask ? care.label : context.tr('رجع يحكي اللي حصل');
    }
    if (entry.understanding case final intent?
        when _understandingIndex(board).contains(entry.id)) {
      return intent.label;
    }
    if (entry.publicEffect case final impact?
        when _effectIndex(board).byReply.containsKey(entry.id)) {
      return impact.label;
    }
    return entry.replyStyle?.label ??
        entry.move?.label ??
        entry.outcome?.label ??
        context.tr('ردّ من النقاش');
  }

  @override
  Widget build(BuildContext context) {
    final latest = follow ?? response;
    final entries = [source, response, if (follow case final next?) next];
    if (entries.any((e) => !board.members.containsKey(e.authorId))) {
      return const SizedBox.shrink();
    }
    final c = Theme.of(context).colorScheme;
    final topic = topics[latest.topic];
    final count = board.replies[latest.parent]?.length ?? 0;
    final paired = response.ground == Ground.split;
    final prefix = paired ? 'ground' : 'recent';
    final id = response.id;
    void open(Entry e) => _thread(context, e.id, hidden: hidden);
    const radius = BorderRadius.all(Radius.circular(12));

    Widget turn(String role, Entry entry, String label) {
      final first = role == 'source';
      final other = entry.authorId == response.authorId;
      final member = board.members[entry.authorId]!;
      final accent = other ? c.primary : c.tertiary;
      final speaker = entry.authorId == board.me?.id
          ? context.tr('أنت')
          : hidden
          ? null
          : member.name;
      final title = speaker == null ? label : '$speaker · $label';
      return Material(
        color: first
            ? Color.alphaBlend(accent.withValues(alpha: .065), c.surface)
            : Colors.transparent,
        borderRadius: radius,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: first ? 10 : 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                hint: context.tr('عرض مشاركات الشخصية'),
                button: true,
                child: InkWell(
                  key: ValueKey('$prefix-profile-$role-$id'),
                  borderRadius: radius,
                  onTap: () => _profile(
                    context,
                    member.id,
                    revealed: !hidden,
                    fromEntry: entry,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      children: [
                        SizedBox(
                          width: hidden ? 44 : 34,
                          height: 36,
                          child: hidden
                              ? other
                                    ? const CharacterScene.listen()
                                    : const CharacterScene.invite()
                              : ExcludeSemantics(
                                  child: PersonaAvatar(
                                    index: member.avatar,
                                    size: 34,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            spacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  height: 1.5,
                                ),
                              ),
                              Text(
                                _age(context, entry.created),
                                style: TextStyle(
                                  color: c.onSurfaceVariant,
                                  fontSize: 13,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (first && response.passage != null)
                KeyedSubtree(
                  key: ValueKey('$prefix-$role-$id'),
                  child: _PassageQuote(response, hidden: hidden),
                )
              else
                Semantics(
                  button: true,
                  hint: context.tr('افتح النقاش'),
                  child: InkWell(
                    key: ValueKey('$prefix-$role-$id'),
                    borderRadius: radius,
                    onTap: () => open(entry),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.only(bottom: 9),
                      alignment: AlignmentDirectional.centerStart,
                      child: _EntryWords(
                        entry,
                        child: entry.heard != null
                            ? _HeardWords(entry, compact: true)
                            : entry.isVoice
                            ? _VoiceText(entry, compact: true, showLabel: first)
                            : entry.practice != null
                            ? _PracticeBody(entry.practice!, compact: true)
                            : (first && entry.ground == null) ||
                                  role == 'follow'
                            ? Text(
                                entry.body,
                                textDirection: contentDirection(
                                  entry.body,
                                  null,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.65,
                                  color: c.onSurface,
                                ),
                              )
                            : _GroundText(entry, compact: true),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey('$prefix-open-$id'),
                borderRadius: radius,
                onTap: () => open(latest),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: AlignmentDirectional.centerStart,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Row(
                    children: [
                      if (topic != null)
                        Expanded(
                          child: Text(
                            topic.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: topicInk(context, topic),
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                        ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text(
                            context.tr('النقاش · {0}', [count]),
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.primary,
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: c.primary),
                    ],
                  ),
                ),
              ),
            ),
            turn('source', source, context.tr('الكلام الأصلي')),
            const SizedBox(height: 4),
            turn(paired ? 'split' : 'reply', response, _replyLabel(context)),
            if (follow case final last?) ...[
              Divider(color: c.outlineVariant, height: 10),
              turn('follow', last, Ground.follow.label),
            ],
            _EntryActions(entryId: latest.id, inThread: true, hidden: hidden),
          ],
        ),
      ),
    );
  }
}
