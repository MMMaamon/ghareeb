part of 'network.dart';

// A reason names a verifiable link between public turns. It is never a
// prediction of agreement, friendship or character.
enum _Path67 { shared, difference, experience, conversation, impact }

String _pathLabel67(BuildContext context, _Path67 path) => switch (path) {
  _Path67.shared => context.tr('نفس السؤال'),
  _Path67.difference => context.tr('وقت الاختلاف'),
  _Path67.experience => context.tr('حصل معايا'),
  _Path67.conversation => context.tr('بينكم'),
  _Path67.impact => context.tr('فرق معايا'),
};

String _why67(BuildContext context, _Path67 path) => switch (path) {
  _Path67.shared => context.tr('إنتوا الاتنين ردّيتوا على نفس الكلام.'),
  _Path67.difference => context.tr('شوف إزاي عبّر عن اختلافه.'),
  _Path67.experience => context.tr('حكى عن تجربة مرّ بيها في نقاش شاركت فيه.'),
  _Path67.conversation => context.tr('دار بينكم كلام في النقاش ده.'),
  _Path67.impact => context.tr('إنت حكيت إن الكلام ده فرّق معاك.'),
};

typedef _Match67 = ({Entry entry, _Path67 reason});

class _DiscoveryIndex67 {
  _DiscoveryIndex67(Community board, DateTime now) {
    final me = board.me!.id;
    final circle = _circleIndex(board);
    final visible =
        board.entries.values.where((item) => circle.visible(item.id)).toList()
          ..sort(_byNewest);
    final activeThreads = <String>{};
    final answered = <String>{};
    final peerReplies = <String>{};
    final week = now.subtract(const Duration(days: 7));
    final effects = _effectIndex(board);
    final weeklyPeers = <String>{};

    void add(_Path67 path, Entry e) {
      if (e.authorId == me || !circle.visible(e.id)) return;
      final prior = matches[path]![e.authorId];
      if (prior == null || _byNewest(e, prior) < 0) {
        matches[path]![e.authorId] = e;
      }
    }

    for (final e in visible) {
      final target = circle.contextFor(e);
      final mine = e.authorId == me;
      if (mine) {
        activeThreads.add(e.parent ?? e.id);
        if (target != null) answered.add(target.id);
      }
      if (target == null || e.authorId == target.authorId) continue;
      if (target.parent == null) peerReplies.add(target.id);
      if (!mine && target.authorId != me) continue;
      final peer = mine ? target : e;
      add(_Path67.conversation, peer);
      if (mine && effects.byReply[e.id]?.target.id == target.id) {
        add(_Path67.impact, target);
      }
      if (!e.created.isBefore(week) && !e.created.isAfter(now)) {
        weeklyPeers.add(peer.authorId);
        if (mine) {
          sent++;
        } else {
          received++;
        }
        if (recent.length < 4) recent.add(e);
      }
    }
    peopleInWeek = weeklyPeers.length;

    for (final e in visible) {
      if (e.authorId == me) continue;
      final target = circle.contextFor(e);
      if (e.parent == null && !e.hasPeerReply && !peerReplies.contains(e.id)) {
        waiting ??= e;
      }
      if (target == null || e.authorId == target.authorId) continue;
      if (answered.contains(target.id) && target.authorId != me) {
        add(_Path67.shared, e);
      }
      if (e.replyStyle == ReplyStyle.disagree ||
          _groundIndex(board).bySplit.containsKey(e.id)) {
        add(_Path67.difference, e);
      }
      if (e.replyStyle == ReplyStyle.relate &&
          activeThreads.contains(e.parent)) {
        add(_Path67.experience, e);
      }
    }
  }

  final matches = {for (final path in _Path67.values) path: <String, Entry>{}};
  int sent = 0, received = 0, peopleInWeek = 0;
  final recent = <Entry>[];
  Entry? waiting;

  // Round-robin picks let distinct reasons surface together. Avoid repeating
  // a writer across recommendation cards, irrespective of activity volume.
  List<_Match67> select(_Path67? filter, Set<String> excluded) {
    final used = {...excluded};
    final result = <_Match67>[];
    final lists = [
      for (final path in _Path67.values)
        if (filter == null || filter == path)
          (path, matches[path]!.values.toList()..sort(_byNewest)),
    ];
    for (int i = 0; lists.any((row) => i < row.$2.length); i++) {
      for (final (reason, list) in lists) {
        if (i < list.length && used.add(list[i].authorId)) {
          result.add((entry: list[i], reason: reason));
        }
      }
    }
    return result;
  }
}

// The local switcher replaces its ProviderScope. A dismissal survives tab
// navigation but never changes the feed, blocks a user or writes to disk.
final _discoveryDismissals67 = NotifierProvider<_Dismissals67, Set<String>>(
  _Dismissals67.new,
);

class _Dismissals67 extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(liveProvider.select((state) => state.me?.id));
    return const {};
  }

  void hide(String id) => state = {...state, id};
  void restore(String id) => state = {...state}..remove(id);
  void clear() => state = const {};
}

class _Discover67 extends ConsumerStatefulWidget {
  final String section;
  final ValueChanged<String> select;
  const _Discover67({
    required this.section,
    required this.select,
    required this.hidden,
    required this.onTopic,
    required this.onWaiting,
  });
  final bool hidden;
  final ValueChanged<String> onTopic;
  final VoidCallback onWaiting;

  @override
  ConsumerState<_Discover67> createState() => _Discover67State();
}

class _Discover67State extends ConsumerState<_Discover67> {
  _Path67? selected;
  int limit = 4;

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    if (!_community72(ref) || board == null || board.me == null) {
      return const SizedBox.shrink();
    }
    final now = DateTime.now();
    final index = _DiscoveryIndex67(board, now);
    final excluded = ref.watch(_discoveryDismissals67);
    final circle = _circleIndex(board);
    final available =
        circle.people.where((id) => !excluded.contains(id)).toList()..sort();
    final day = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(2020)).inDays;
    // Rotate recently active voices with paired public exchanges. Fall back
    // to the existing two-topic portrait when conversation is still sparse.
    final selectedTopics = ref.watch(
      liveProvider.select((s) => s.daily67['topics']),
    );
    final paired = recommendations74(
      board,
      circle,
      (selectedTopics as List? ?? const []).whereType<String>().toSet(),
      skip: excluded,
      lens: Lens74.differentPeople,
    ).take(6).toList();
    final focus = paired.isEmpty
        ? null
        : paired[day % paired.length].first.reply;
    final daily =
        focus?.authorId ??
        (available.isEmpty ? null : available[day % available.length]);
    final dailyExamples = daily == null
        ? const <Entry>[]
        : circle.examples(daily, anchor: focus?.id);
    final strange = _meetOn88(ref);
    final meets = strange && ref.watch(_meetProvider88) != null;
    // The day already has its stranger, so nobody else is set apart.
    final spotlight = dailyExamples.isNotEmpty && !meets;
    final people = index.select(selected, {
      ...excluded,
      if (selected == null && spotlight) daily!,
    });
    // Nobody else has written yet.
    final alone =
        people.isEmpty &&
        selected == null &&
        excluded.isEmpty &&
        dailyExamples.isEmpty;
    final c = Theme.of(context).colorScheme;
    void choose(_Path67? path) => setState(() {
      selected = path;
      limit = 4;
    });
    Widget title(String text) => Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: c.onSurface,
        ),
      ),
    );

    List<Widget> talks() => [
      Wrap(
        spacing: 7,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          title(context.tr('حوارات')),
          _CircleHome(hidden: widget.hidden),
          _OpinionHome(hidden: widget.hidden),
        ],
      ),
      const SizedBox(height: 6),
      _HomeConversations(ref.watch(liveProvider), widget.hidden),
      if (!strange) ...[const SizedBox(height: 14), _DailyQuestion()],
    ];
    final section = widget.section;
    return Column(
      key: const PageStorageKey('discover67'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: _Sections94(
            {
              'people-tab94': context.tr('شخصيات'),
              'questions91-door': context.tr('مواقف'),
              'communities94': context.tr('مجتمعات'),
            },
            section,
            widget.select,
          ),
        ),
        Expanded(
          child: section == 'questions91-door'
              ? _Questions91(
                  waiting: index.waiting == null
                      ? null
                      : _Waiting67(
                          waiting: index.waiting!,
                          hidden: widget.hidden,
                          onWaiting: widget.onWaiting,
                        ),
                )
              : SingleChildScrollView(
                  key: PageStorageKey('discover67-$section'),
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 46),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (section == 'communities94') ...[
                        if (_groupsOn87(ref)) ...[
                          const _GroupsDoor87(),
                          const SizedBox(height: 10),
                        ],
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            _RoleLink68(hidden: widget.hidden),
                            TextButton.icon(
                              key: const ValueKey('discover67-groups'),
                              icon: const SizedBox(
                                width: 33,
                                height: 26,
                                child: CharacterScene.invite(),
                              ),
                              onPressed: () => _openTies67(context),
                              label: Text(context.tr('أصحابي ومجموعاتي')),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 2,
                          children: [
                            for (final t in topics.entries)
                              ActionChip(
                                key: ValueKey('discover67-topic-${t.key}'),
                                backgroundColor: t.value.color.withValues(
                                  alpha: .09,
                                ),
                                side: BorderSide.none,
                                label: Text(
                                  t.value.label,
                                  style: TextStyle(
                                    color: topicInk(context, t.value),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onPressed: () => widget.onTopic(t.key),
                              ),
                          ],
                        ),

                        const SizedBox(height: 14),
                        ...talks(),
                      ] else ...[
                        if (strange)
                          const _Stranger88(line: true)
                        else
                          const _DrawnDoor94(),
                        const SizedBox(height: 8),
                        _Meet69(links: !strange),
                        _Voices93(hidden: widget.hidden),
                        if (spotlight) ...[
                          const SizedBox(height: 12),
                          _Spotlight67(
                            entry: dailyExamples.firstWhere(
                              (e) =>
                                  circle.contextFor(e) != null &&
                                  circle.contextFor(e)!.authorId != e.authorId,
                              orElse: () => dailyExamples.first,
                            ),
                            hidden: widget.hidden,
                            board: board,
                          ),
                        ],
                        if (alone) ...[
                          const SizedBox(height: 16),
                          const _Invite91(),
                        ],
                        // Filters over nobody only look broken.
                        if (people.isNotEmpty ||
                            selected != null ||
                            excluded.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          title(context.tr('ناس ممكن تفهمك')),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 3,
                            children: [
                              for (final path in <_Path67?>[
                                null,
                                ..._Path67.values,
                              ])
                                ChoiceChip(
                                  key: ValueKey(
                                    'discover67-reason-${path?.name ?? 'all'}',
                                  ),
                                  selected: selected == path,
                                  label: Text(
                                    path == null
                                        ? context.tr('الكل')
                                        : _pathLabel67(context, path),
                                  ),
                                  onSelected: (_) => choose(path),
                                ),
                            ],
                          ),
                          if (excluded.isNotEmpty)
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                key: const ValueKey('discover67-reset'),
                                icon: const Icon(Icons.undo_rounded),
                                onPressed: () => ref
                                    .read(_discoveryDismissals67.notifier)
                                    .clear(),
                                label: Text(
                                  context.tr('رجّع الاقتراحات اللي خبيتها'),
                                ),
                              ),
                            ),
                          if (people.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                context.tr('مفيش اقتراحات تانية هنا حاليًا.'),
                                style: TextStyle(color: c.onSurfaceVariant),
                              ),
                            ),
                          for (final row in people.take(limit))
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: _Person67(
                                match: row,
                                board: board,
                                hidden: widget.hidden,
                              ),
                            ),
                          if (people.length > limit)
                            TextButton(
                              onPressed: () => setState(() => limit += 4),
                              child: Text(context.tr('عرض المزيد')),
                            ),
                        ],
                        if (index.recent.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _Weekly67(
                            index: index,
                            hidden: widget.hidden,
                            me: board.me!.id,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _Spotlight67 extends ConsumerWidget {
  const _Spotlight67({
    required this.entry,
    required this.hidden,
    required this.board,
  });
  final Entry entry;
  final bool hidden;
  final Community board;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = board.members[entry.authorId]!;
    final target = _circleIndex(board).contextFor(entry);
    const peach = Color(0xffffd4b5);
    return DecoratedBox(
      key: const ValueKey('discover67-daily'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Color(0xff302254), Color(0xff58468d)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (hidden)
                  const SizedBox(
                    width: 58,
                    height: 45,
                    child: CharacterScene.listen(),
                  )
                else
                  ExcludeSemantics(
                    child: PersonaAvatar(index: member.avatar, size: 42),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hidden ? context.tr('شخصية النهارده') : member.name,
                    style: const TextStyle(
                      color: peach,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('discover67-dismiss-daily'),
                  tooltip: context.tr('خبّي الشخص من الاقتراحات في الجلسة دي'),
                  onPressed: () =>
                      ref.read(_discoveryDismissals67.notifier).hide(member.id),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Colors.white70,
                    size: 20,
                  ),
                ),
              ],
            ),
            if (target != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  "${context.tr('ردّ على')} «${target.body}»",
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xffe0dbf7),
                    fontSize: 14,
                    height: 1.55,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            _EntryWords(
              entry,
              onDark: true,
              child: Text(
                entry.body,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                textDirection: contentDirection(entry.body, null),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  height: 1.65,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton(
                  key: const ValueKey('discover67-circle'),
                  onPressed: () => _openCircle(context, hidden, anchor: entry),
                  style: FilledButton.styleFrom(
                    backgroundColor: peach,
                    foregroundColor: const Color(0xff302254),
                  ),
                  child: Text(context.tr('شوفه في موقف تاني')),
                ),
                TextButton(
                  key: const ValueKey('discover67-daily-thread'),
                  onPressed: () => _thread(context, entry.id, hidden: hidden),
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: Text(context.tr('افتح النقاش كامل')),
                ),
                if (!hidden) _CircleQuick(entry, hidden: false, onDark: true),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Person67 extends ConsumerWidget {
  const _Person67({
    required this.match,
    required this.board,
    required this.hidden,
  });
  final _Match67 match;
  final Community board;
  final bool hidden;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = match.entry;
    final member = board.members[entry.authorId]!;
    final c = Theme.of(context).colorScheme;
    Widget named(String text) => Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.w800,
        color: c.primary,
        fontSize: 16,
      ),
    );
    return Material(
      key: ValueKey('discover67-card-${member.id}'),
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: hidden
                      ? Row(
                          children: [
                            const SizedBox(
                              width: 38,
                              height: 34,
                              child: CharacterScene.listen(),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: named(_pathLabel67(context, match.reason)),
                            ),
                          ],
                        )
                      : Semantics(
                          container: true,
                          button: true,
                          child: InkWell(
                            key: ValueKey('discover67-profile-${member.id}'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                _profile(context, member.id, revealed: true),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                children: [
                                  ExcludeSemantics(
                                    child: PersonaAvatar(
                                      index: member.avatar,
                                      size: 38,
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(child: named(member.name)),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
                IconButton(
                  key: ValueKey('discover67-dismiss-${member.id}'),
                  onPressed: () =>
                      ref.read(_discoveryDismissals67.notifier).hide(member.id),
                  tooltip: context.tr('خبّي الشخص من الاقتراحات في الجلسة دي'),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            Text(
              _why67(context, match.reason),
              style: TextStyle(
                fontSize: 14,
                color: c.onSurfaceVariant,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 8),
            _CircleWords(entry, compact: true),
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (hidden)
                  TextButton(
                    key: ValueKey('discover67-profile-${member.id}'),
                    onPressed: () =>
                        _profile(context, member.id, revealed: false),
                    child: Text(context.tr('من مواقفه')),
                  )
                else
                  _CircleQuick(entry, hidden: false),
                TextButton(
                  key: ValueKey('discover67-thread-${entry.id}'),
                  onPressed: () => _thread(context, entry.id, hidden: hidden),
                  child: Text(context.tr('افتح النقاش كامل')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Waiting67 extends StatelessWidget {
  const _Waiting67({
    required this.waiting,
    required this.hidden,
    required this.onWaiting,
  });
  final Entry? waiting;
  final bool hidden;
  final VoidCallback onWaiting;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final e = waiting;
    return Material(
      color: c.secondaryContainer.withValues(alpha: .45),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 55,
                  height: 45,
                  child: CharacterScene.repair(),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.tr('مستني ردّ'),
                    style: TextStyle(
                      color: c.onSurface,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            if (e != null)
              _EntryWords(
                e,
                child: Text(
                  e.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textDirection: contentDirection(e.body, null),
                  style: const TextStyle(height: 1.6, fontSize: 16),
                ),
              ),
            Wrap(
              children: [
                if (e != null)
                  TextButton(
                    onPressed: () => _thread(context, e.id, hidden: hidden),
                    child: Text(context.tr('افتح النقاش كامل')),
                  ),
                TextButton(
                  key: const ValueKey('discover67-waiting'),
                  onPressed: onWaiting,
                  child: Text(context.tr('شوف المواقف اللي مستنية ردّ')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Weekly67 extends StatelessWidget {
  const _Weekly67({
    required this.index,
    required this.hidden,
    required this.me,
  });
  final _DiscoveryIndex67 index;
  final bool hidden;
  final String me;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      key: const PageStorageKey('week-open94'),
      color: c.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: const ValueKey('discover67-week'),
        shape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        title: Text(
          context.tr('حواراتك في آخر ٧ أيام'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          index.recent.isEmpty
              ? context.tr('لسه مفيش ردود بينك وبين حد الأسبوع ده.')
              : context.tr('ردود منك {0} · ردود ليك {1} · أشخاص {2}', [
                  '${index.sent}',
                  '${index.received}',
                  '${index.peopleInWeek}',
                ]),
          style: TextStyle(height: 1.55, color: c.onSurfaceVariant),
        ),
        children: [
          for (final e in index.recent)
            ListTile(
              key: ValueKey('discover67-week-${e.id}'),
              title: Text(
                e.authorId == me
                    ? context.tr('ردّك')
                    : context.tr('ردّ على كلامك'),
                style: TextStyle(fontWeight: FontWeight.w700, color: c.primary),
              ),
              subtitle: _EntryWords(
                e,
                child: Text(
                  e.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textDirection: contentDirection(e.body, null),
                ),
              ),
              onTap: () => _thread(context, e.id, hidden: hidden),
            ),
        ],
      ),
    );
  }
}
