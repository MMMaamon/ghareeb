part of 'network.dart';

/// Following is a feed of contributions. The optional person filter only
/// becomes available after the reader explicitly reveals aliases.
class _CircleFilters extends ConsumerWidget {
  const _CircleFilters({
    required this.state,
    required this.hidden,
    required this.person,
    required this.scope,
    required this.onChanged,
  });
  final LiveState state;
  final bool hidden;
  final String? person;
  final String scope;
  final void Function(String? person, String scope) onChanged;

  Future<void> _choosePerson(BuildContext context, WidgetRef ref) async {
    final owner = state.me?.id;
    if (hidden || owner == null) return;
    // A dismissed sheet preserves the filter. Choosing "everyone" is an
    // explicit action, represented by a non-null result with a null person.
    final result = await showPageSheet<({String? person})>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 520),
      showDragHandle: true,
      builder: (sheet) => Consumer(
        builder: (context, sheetRef, _) {
          final current = sheetRef.watch(liveProvider);
          final board = current.board;
          if (board == null ||
              current.me?.id != owner ||
              !_community72(sheetRef)) {
            return const SizedBox.shrink();
          }
          final members = current.following
              .where((id) => id != owner)
              .map((id) => board.members[id])
              .whereType<Member>()
              .toList(growable: false);
          return SafeArea(
            top: false,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              shrinkWrap: true,
              itemCount: members.length + 1,
              itemBuilder: (context, i) {
                final member = i == 0 ? null : members[i - 1];
                final selected = member?.id == person;
                return ListTile(
                  key: ValueKey('circle-person-${member?.id ?? 'all'}'),
                  selected: selected,
                  leading: member == null
                      ? const SizedBox(
                          width: 38,
                          height: 36,
                          child: CharacterScene.invite(),
                        )
                      : ExcludeSemantics(
                          child: PersonaAvatar(index: member.avatar, size: 38),
                        ),
                  title: Text(member?.name ?? context.tr('كل اللي بتابعهم')),
                  trailing: selected ? const Icon(Icons.check_rounded) : null,
                  onTap: () => closePage<({String? person})>(sheet, (
                    person: member?.id,
                  )),
                );
              },
            ),
          );
        },
      ),
    );
    if (result == null || !context.mounted || !canOpenPage(context)) return;
    final current = ref.read(liveProvider);
    if (current.me?.id != owner || !_readCommunity72(ref)) return;
    final chosen = result.person;
    if (chosen != null &&
        (!current.following.contains(chosen) ||
            current.board?.members[chosen] == null)) {
      return;
    }
    onChanged(chosen, scope);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = !hidden && state.following.contains(person)
        ? state.board?.members[person]
        : null;
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final (id, label) in [
            ('all', context.tr('منشورات وردود')),
            ('posts', context.tr('منشورات')),
            ('replies', context.tr('ردود')),
          ])
            ChoiceChip(
              key: ValueKey('circle-filter-$id'),
              label: Text(label),
              showCheckmark: false,
              selected: scope == id,
              onSelected: (_) => onChanged(active?.id, id),
            ),
          if (!hidden && state.following.isNotEmpty)
            TextButton.icon(
              key: const ValueKey('circle-person'),
              onPressed: () => _choosePerson(context, ref),
              icon: const Icon(Icons.expand_more_rounded, size: 20),
              label: Text(active?.name ?? context.tr('كل اللي بتابعهم')),
            )
          else if (person != null)
            TextButton(
              key: const ValueKey('circle-person-all'),
              onPressed: () => onChanged(null, scope),
              child: Text(context.tr('كل اللي بتابعهم')),
            ),
          TextButton.icon(
            key: const ValueKey('circle-discover'),
            onPressed: () => _openCircle(context, hidden),
            style: TextButton.styleFrom(foregroundColor: c.primary),
            icon: const SizedBox(
              width: 38,
              height: 30,
              child: CharacterScene.listen(),
            ),
            label: Text(context.tr('ناس من المواقف')),
          ),
        ],
      ),
    );
  }
}

/// The person followed wrote [entry]. The original prompt is context only.
/// Keep every action, including a reply to a reply, on that precise entry.
class _CirclePost extends StatelessWidget {
  const _CirclePost({
    super.key,
    required this.entry,
    required this.board,
    required this.hidden,
    bool? others,
  }) : others = others ?? hidden;

  final Entry entry;
  final Community board;
  final bool hidden;

  /// Everybody else in the same discussion.
  final bool others;

  @override
  Widget build(BuildContext context) {
    final index = _circleIndex(board);
    if (!index.visible(entry.id)) return const SizedBox.shrink();
    final parent = index.contextFor(entry);
    if (entry.parent != null && parent == null) return const SizedBox.shrink();
    final topic = topics[entry.topic];
    final c = Theme.of(context).colorScheme;
    void open() => _thread(context, entry.id, hidden: others);
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Paper(
        key: ValueKey('circle-item-${entry.id}'),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MemberBar(
              memberId: entry.authorId,
              time: entry.created,
              fromEntry: entry,
              hidden: hidden,
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 10,
              runSpacing: 3,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (topic != null)
                  Text(
                    topic.label,
                    style: TextStyle(
                      fontSize: 14,
                      color: topicInk(context, topic),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                Text(
                  parent == null ? context.tr('منشور') : context.tr('ردّ'),
                  style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
                ),
                if (parent == null && entry.intent != null)
                  Text(
                    entry.intent!.label,
                    style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (parent != null) ...[
              _CircleContext(parent, hidden: others),
              const SizedBox(height: 8),
            ],
            if (entry.quoteId != null && entry.quoteId != parent?.id)
              _SourceQuote(story: entry, hidden: others),
            if (entry.publicEffect case final kind?
                when _effectIndex(board).byReply.containsKey(entry.id))
              _EffectStamp(kind, small: true),
            InkWell(
              onTap: open,
              borderRadius: BorderRadius.circular(10),
              child: _CircleWords(entry, compact: true),
            ),
            if (entry.replyStyle case final style?) _StyleLine(style),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                TextButton(
                  key: ValueKey('circle-thread-${entry.id}'),
                  onPressed: open,
                  child: Text(context.tr('افتح النقاش كامل')),
                ),
                if (index.people.contains(entry.authorId))
                  TextButton(
                    key: ValueKey('circle-more-${entry.id}'),
                    onPressed: () =>
                        _openCircle(context, others, anchor: entry),
                    child: Text(context.tr('شوفه في موقف تاني')),
                  ),
              ],
            ),
            Divider(height: 1, color: c.outlineVariant),
            _EntryActions(
              entryId: entry.id,
              inThread: true,
              hidden: others,
              includeCircleLink: false,
            ),
          ],
        ),
      ),
    );
  }
}
