part of 'network.dart';

/// Always resolve the original question against this reader's current
/// snapshot. A withdrawn turn must never fall back to a sibling or old text.
class _CareCard extends ConsumerWidget {
  const _CareCard({super.key, required this.turn, required this.hidden});
  final _CareTurn turn;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final board = state.board;
    if (!_community72(ref) || board == null || board.me == null) {
      return const SizedBox.shrink();
    }
    final current = _careIndex(board).byQuestion[turn.question.id];
    if (current == null ||
        current.source.id != turn.source.id ||
        current.source.authorId != turn.source.authorId ||
        current.question.authorId != turn.question.authorId) {
      return const SizedBox.shrink();
    }
    final question = current.question;
    final answer = _canCheckIn(board, question, CheckIn.update);
    Widget line(String role, Entry entry, String label) => _CareLine(
      board: board,
      entry: entry,
      hidden: hidden,
      role: role,
      label: label,
      group: question.id,
      first: role == 'source',
      last: entry.id == current.latest.id,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            line('source', current.source, context.tr('بداية الكلام')),
            line('question', question, CheckIn.ask.label),
            if (current.update case final update?)
              line('update', update, context.tr('ردّ صاحب الكلام')),
            const SizedBox(height: 8),
            if (answer)
              FilledButton.tonal(
                key: ValueKey('care-answer-${question.id}'),
                onPressed: state.busy
                    ? null
                    : () => _writeCare(context, question, CheckIn.update),
                child: Text(CheckIn.update.label, textAlign: TextAlign.center),
              )
            else
              TextButton(
                key: ValueKey('care-open-${question.id}'),
                onPressed: () =>
                    _thread(context, current.latest.id, hidden: hidden),
                child: Text(
                  context.tr('اقرأ النقاش كامل'),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CareSavedCard extends ConsumerWidget {
  const _CareSavedCard({super.key, required this.source, required this.hidden});
  final Entry source;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final board = state.board;
    final item = board?.entries[source.id];
    if (!_community72(ref) ||
        board == null ||
        item == null ||
        item.authorId != source.authorId ||
        !state.later.contains(item.id) ||
        !_canCheckIn(board, item, CheckIn.ask)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CareLine(
              board: board,
              entry: item,
              hidden: hidden,
              role: 'saved-source',
              label: context.tr('الكلام الأصلي'),
              group: item.id,
              first: true,
              last: true,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    key: ValueKey('care-saved-write-${item.id}'),
                    onPressed: state.busy
                        ? null
                        : () => _writeCare(context, item, CheckIn.ask),
                    child: Text(CheckIn.ask.label, textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  key: ValueKey('care-saved-remove-${item.id}'),
                  tooltip: context.tr('شيل من «أسأل بعدين»'),
                  onPressed: state.busy
                      ? null
                      : () => _toggleLater(context, ref, item),
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The name opens the speaker's profile. The excerpt opens these exact words.
/// Anonymous markers describe turns only, never a member's chosen portrait.
class _CareLine extends StatelessWidget {
  const _CareLine({
    required this.board,
    required this.entry,
    required this.hidden,
    required this.role,
    required this.label,
    required this.group,
    required this.first,
    required this.last,
  });
  final Community board;
  final Entry entry;
  final String role, label, group;
  final bool hidden, first, last;

  @override
  Widget build(BuildContext context) {
    final member = board.members[entry.authorId];
    if (member == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final question = role == 'question';
    final accent = question ? colors.tertiary : colors.primary;
    final speaker = entry.authorId == board.me?.id
        ? context.tr('أنت')
        : hidden
        ? null
        : member.name;
    final keyPart = '$role-$group';
    const radius = BorderRadius.all(Radius.circular(12));
    final marker = SizedBox(
      width: 40,
      height: 48,
      child: Center(
        child: !hidden
            ? ExcludeSemantics(
                child: PersonaAvatar(index: member.avatar, size: 32),
              )
            : question
            ? const CharacterScene.listen()
            : Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.surface,
                  border: Border.all(color: accent, width: 3),
                ),
              ),
      ),
    );
    final info = Expanded(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                speaker == null ? label : '$speaker · $label',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              Text(
                _age(context, entry.created),
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final heading = Material(
      color: Colors.transparent,
      child: Semantics(
        button: true,
        hint: context.tr('عرض مشاركات الشخصية'),
        child: InkWell(
          key: ValueKey('care-profile-$keyPart'),
          borderRadius: radius,
          onTap: () =>
              _profile(context, member.id, revealed: !hidden, fromEntry: entry),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [marker, const SizedBox(width: 6), info],
          ),
        ),
      ),
    );
    final excerpt = Padding(
      padding: const EdgeInsetsDirectional.only(start: 36, bottom: 4),
      child: Material(
        borderRadius: radius,
        color: question
            ? Color.alphaBlend(accent.withValues(alpha: .07), colors.surface)
            : Colors.transparent,
        child: Semantics(
          button: true,
          hint: context.tr('افتح النقاش'),
          child: InkWell(
            key: ValueKey('care-$keyPart'),
            borderRadius: radius,
            onTap: () => _thread(context, entry.id, hidden: hidden),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              alignment: AlignmentDirectional.centerStart,
              child: _EntryWords(
                entry,
                child: Text(
                  entry.body,
                  textDirection: contentDirection(entry.body, null),
                  maxLines: first && !last ? 3 : 5,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 16,
                    height: 1.65,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Stack(
      children: [
        if (!first || !last)
          PositionedDirectional(
            start: 19,
            top: first ? 24 : 0,
            bottom: last ? null : 0,
            height: last ? 24 : null,
            width: 2,
            child: ColoredBox(color: colors.outlineVariant),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [heading, excerpt],
        ),
      ],
    );
  }
}
