part of 'entry_card.dart';

/// No stored member names, writing or reply snapshots cross the sheet route.
class _ThreadScope {
  _ThreadScope(this.repository, this.owner, Entry post)
    : id = post.id,
      host = post.authorId,
      topic = post.topic;
  final Object repository;
  final String owner, id, host, topic;

  bool accepts(Object current, Community? board) {
    final root = board?.entries[id];
    return identical(repository, current) &&
        owner == board?.me?.id &&
        root != null &&
        root.parent == null &&
        root.authorId == host &&
        root.topic == topic;
  }

  Community? read(WidgetRef ref) {
    final board = ref.read(communityProvider).asData?.value;
    return accepts(ref.read(repositoryProvider), board) ? board : null;
  }

  // The board projects only visible contributions, in chronological order.
  // Replacing an entry preserves the author's first position in the map.
  Map<String, Entry> latest(Community board) => {
    host: board.entries[id]!,
    for (final reply in board.replies[id] ?? const <Entry>[])
      reply.authorId: reply,
  };
}

class _PeopleSheet extends ConsumerWidget {
  const _PeopleSheet(this.scope);
  final _ThreadScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(communityProvider).asData?.value;
    final repo = ref.watch(repositoryProvider);
    final available = scope.accepts(repo, board);
    final members = available && board != null
        ? scope.latest(board).keys.map((id) => board.members[id]!).toList()
        : const <Member>[];
    final c = Theme.of(context).colorScheme;
    return SafeArea(
      key: const ValueKey('thread-people-sheet'),
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .82,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
          children: [
            Row(
              children: [
                const Expanded(child: _PeopleTitle()),
                IconButton(
                  tooltip: context.tr('إغلاق'),
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => closePage(context),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              available
                  ? context.tr('اختار شخصية عشان تروح لآخر مشاركة ليها هنا.')
                  : context.tr('النقاش ده مبقاش متاح.'),
              style: TextStyle(
                color: c.onSurfaceVariant,
                fontSize: 15,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 12),
            for (final member in members)
              _PersonRow(
                key: ValueKey('thread-person-${member.id}'),
                person: member,
                host: member.id == scope.host,
                onTap: () {
                  final fresh = scope.read(ref);
                  if (fresh == null ||
                      !scope.latest(fresh).containsKey(member.id)) {
                    return;
                  }
                  closePage(context, member.id);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _PeopleTitle extends StatelessWidget {
  const _PeopleTitle();

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      context.tr('المشاركون في النقاش'),
      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, height: 1.6),
    ),
  );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    super.key,
    required this.person,
    required this.host,
    required this.onTap,
  });
  final Member person;
  final bool host;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
          child: Row(
            children: [
              ExcludeSemantics(
                child: PersonaAvatar(index: person.avatar, size: 42),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (host)
                      Text(
                        context.tr('صاحب النقاش'),
                        style: TextStyle(color: c.primary, fontSize: 13),
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: c.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThreadSidebar extends StatelessWidget {
  const _ThreadSidebar({
    required this.scope,
    required this.board,
    required this.onChoose,
    required this.openAll,
    required this.openRelated,
  });
  final _ThreadScope scope;
  final Community board;
  final ValueChanged<String> onChoose;
  final void Function(BuildContext, String) openRelated;
  final VoidCallback openAll;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final authors = scope.latest(board).keys;
    final nearby = board.threads
        .where((post) => post.id != scope.id && post.topic == scope.topic)
        .take(3)
        .toList();
    final topic = topics[scope.topic]!;
    return ListView(
      key: const ValueKey('thread-sidebar'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(14, 16, 8, 24),
      children: [
        Paper(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _PeopleTitle(),
              const SizedBox(height: 10),
              for (final id in authors.take(4))
                _PersonRow(
                  key: ValueKey('thread-side-person-$id'),
                  person: board.members[id]!,
                  host: id == scope.host,
                  onTap: () => onChoose(id),
                ),
              if (authors.length > 4)
                TextButton(
                  onPressed: openAll,
                  child: Text(context.tr('عرض الكل')),
                ),
            ],
          ),
        ),
        if (nearby.isNotEmpty) ...[
          const SizedBox(height: 16),
          Paper(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(topic.icon, color: topicInk(context, topic), size: 21),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('نقاشات في {0}', [topic.label]),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final (index, entry) in nearby.indexed) ...[
                  if (index > 0) const Divider(),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: ValueKey('thread-related-${entry.id}'),
                      onTap: () => openRelated(context, entry.id),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.body.split('\n').first,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                height: 1.65,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                ExcludeSemantics(
                                  child: PersonaAvatar(
                                    index:
                                        board.members[entry.authorId]!.avatar,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    board.members[entry.authorId]!.name,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: c.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
