part of 'network.dart';

/// These are the words the writer chose for a particular turn. A reply,
/// a pause, or a private reaction by itself never implies a change of mind.
enum _Lens93 { all, different, supported, changed, together }

String _lensTitle93(BuildContext context, _Lens93 lens) => switch (lens) {
  _Lens93.all => context.tr('مع الناس'),
  _Lens93.different => context.tr('وقت الاختلاف'),
  _Lens93.supported => context.tr('معاك'),
  _Lens93.changed => context.tr('راجعت رأيي'),
  _Lens93.together => context.tr('بينكم'),
};

Map<_Lens93, List<_Moment92>> _lenses93(Community board, String person) {
  final c = _circleIndex(board);
  final mine = board.me!.id;
  final groups = <_Lens93, List<_Moment92>>{
    _Lens93.all: _moments92(board, person),
  };
  final roots = <_Lens93, Set<String>>{};
  void add(_Lens93 lens, Entry first, Entry reply) {
    if (!c.visible(first.id) || !c.visible(reply.id)) return;
    final seen = roots.putIfAbsent(lens, () => {});
    if (seen.length >= 8 || !seen.add(reply.parent ?? reply.id)) return;
    groups.putIfAbsent(lens, () => []).add((
      start: first,
      response: reply,
      again: null,
    ));
  }

  for (final row in _publicReplies(board)) {
    final first = row.prompt, reply = row.response;
    if (mine != person &&
        ((first.authorId == mine && reply.authorId == person) ||
            (reply.authorId == mine && first.authorId == person))) {
      add(_Lens93.together, first, reply);
    }
    if (reply.authorId != person) continue;
    if (reply.replyStyle == ReplyStyle.disagree ||
        reply.ground == Ground.split) {
      add(_Lens93.different, first, reply);
    }
    if (reply.replyStyle == ReplyStyle.support) {
      add(_Lens93.supported, first, reply);
    }
    if (reply.replyStyle == ReplyStyle.rethink ||
        reply.outcome == Outcome.changed) {
      add(_Lens93.changed, first, reply);
    }
  }
  final own =
      board.entries.values
          .where((e) => e.authorId == person && e.outcome == Outcome.changed)
          .toList()
        ..sort(_byNewest);
  for (final e in own) {
    final first = c.contextFor(e);
    if (first != null && first.authorId == person) {
      add(_Lens93.changed, first, e);
    }
  }
  groups.removeWhere((_, list) => list.isEmpty);
  return groups;
}

List<String> _favorites93(LiveState state) => [
  for (final id
      in (state.safety67['favorites93'] as List? ?? const [])
          .whereType<String>())
    if (id != state.me?.id && state.board?.members[id] != null) id,
];

class _BookmarkPerson93 extends ConsumerWidget {
  const _BookmarkPerson93(this.id);
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final on = _favorites93(state).contains(id);
    return OutlinedButton.icon(
      key: const ValueKey('favorite93'),
      icon: Icon(
        on ? Icons.bookmark_added_rounded : Icons.bookmark_add_outlined,
        size: 19,
      ),
      label: Text(
        on ? context.tr('في قائمتي الخاصة') : context.tr('احفظ الشخصية'),
      ),
      onPressed: state.busy || state.offline
          ? null
          : () => _act(
              context,
              ref,
              'safety67',
              {'choice': 'favorite93', 'member': id, 'enabled': !on},
              success: on
                  ? context.tr('اتشالت من قائمتك')
                  : context.tr('هتلاقيها في «اكتشف» في قائمتك الخاصة'),
            ),
    );
  }
}

class _Favorites93 extends ConsumerWidget {
  const _Favorites93();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final people = _favorites93(state);
    if (people.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      key: const PageStorageKey('favorites93'),
      tilePadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: const Icon(Icons.bookmark_outline_rounded),
      title: Text(context.tr('قائمتي الخاصة')),
      trailing: Text(_num88(people.length)),
      children: [
        for (final id in people)
          ListTile(
            key: ValueKey('favorite93-$id'),
            title: Text(state.board!.members[id]!.name),
            onTap: () => _profile(context, id, revealed: true),
            trailing: IconButton(
              tooltip: context.tr('إزالة من قائمتي'),
              onPressed: state.busy || state.offline
                  ? null
                  : () => _act(context, ref, 'safety67', {
                      'choice': 'favorite93',
                      'member': id,
                      'enabled': false,
                    }),
              icon: const Icon(Icons.bookmark_remove_outlined),
            ),
          ),
      ],
    );
  }
}

class _Track93 extends ConsumerWidget {
  const _Track93(this.id);
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final watched = state.watched.contains(id);
    if (state.board?.entries[id] == null) return const SizedBox.shrink();
    return IconButton(
      key: ValueKey('watch93-$id'),
      onPressed: state.busy || state.offline
          ? null
          : () => _act(
              context,
              ref,
              'watch',
              {'post': id, 'enabled': !watched},
              success: watched
                  ? context.tr('اتلغت متابعة النقاش')
                  : context.tr('هتلاقي الردود الجديدة في «النشاط».'),
            ),
      icon: Icon(
        watched
            ? Icons.notifications_active_outlined
            : Icons.notifications_none_rounded,
        size: 18,
      ),
      tooltip: watched
          ? context.tr('إلغاء متابعة النقاش')
          : context.tr('تابع النقاش'),
    );
  }
}

/// Reserve space for quiet participants. No popularity score is shown.
class _Voices93 extends ConsumerStatefulWidget {
  const _Voices93({required this.hidden});
  final bool hidden;
  @override
  ConsumerState<_Voices93> createState() => _VoicesState93();
}

class _VoicesState93 extends ConsumerState<_Voices93> {
  String? selected;
  int turn = 0;
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final board = state.board;
    if (board == null || board.me == null) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final circle = _circleIndex(board);
    final excluded = ref.watch(_discoveryDismissals67);
    final page = (state.history92?['discover'] as Json?)?['voices'] as Json?;
    final ids = (page?['ids'] as List?)?.toSet();
    final quiet = (page?['quiet'] as List? ?? const []).toSet();
    final groups = <String, List<Encounter>>{};
    for (final r in _publicReplies(board)) {
      final id = r.response.authorId;
      if (id == board.me!.id ||
          excluded.contains(id) ||
          (ids != null && !ids.contains(r.response.id)) ||
          !circle.visible(r.response.id) ||
          !circle.visible(r.prompt.id)) {
        continue;
      }
      groups.putIfAbsent(id, () => []).add(r);
    }
    if (groups.isEmpty) return const _Pager92('voices');
    final people = groups.keys.toList();
    final light = people
        .where((id) => groups[id]!.any((r) => quiet.contains(r.response.id)))
        .firstOrNull;
    if (light != null) people.insert(0, people.removeAt(people.indexOf(light)));
    final who = groups.containsKey(selected) ? selected! : people.first;
    final all = groups[who]!;
    final turns = <Encounter>[all.first];
    final other = all
        .where(
          (r) =>
              r.root.id != all.first.root.id &&
              r.prompt.authorId != all.first.prompt.authorId,
        )
        .firstOrNull;
    if (other != null) {
      turns.add(other);
    } else {
      // Two different exchanges can also cross the most recent one.
      final peer = all
          .where((r) => r.prompt.authorId != all.first.prompt.authorId)
          .firstOrNull;
      final thread = all
          .where((r) => r.root.id != all.first.root.id)
          .firstOrNull;
      if (peer != null && thread != null) {
        turns
          ..clear()
          ..addAll([peer, thread]);
      }
    }
    final row = turns[turn % turns.length];
    final reply = row.response;
    final label = reply.replyStyle?.label;
    final why = turns.length > 1
        ? context.tr('ردّ على شخصين في موقفين مختلفين')
        : row.prompt.authorId == board.me!.id
        ? context.tr('ردّ على كلامك')
        : context.tr('من ردوده');
    Widget excerpt(Entry e, {bool response = false}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        e.body,
        maxLines: response ? 5 : 3,
        overflow: TextOverflow.ellipsis,
        textDirection: contentDirection(e.body, null),
        style: TextStyle(
          height: 1.58,
          fontSize: response ? 16 : 14.5,
          color: response ? c.onSurface : c.onSurfaceVariant,
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      child: Paper(
        key: const ValueKey('voices93'),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 45,
                  height: 40,
                  child: CharacterScene.listen(),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    why,
                    style: TextStyle(
                      fontSize: 15.5,
                      height: 1.45,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                ),
                if (people.length > 1) ...[
                  const SizedBox(width: 5),
                  Text(
                    context.tr('{0} من {1}', [
                      _num88(people.indexOf(who) + 1),
                      _num88(people.length),
                    ]),
                    style: TextStyle(color: c.onSurfaceVariant, fontSize: 12),
                  ),
                  IconButton(
                    key: const ValueKey('voice-next93'),
                    tooltip: context.tr('شخص تاني'),
                    icon: const Icon(Icons.shuffle_rounded),
                    onPressed: () => setState(() {
                      selected =
                          people[(people.indexOf(who) + 1) % people.length];
                      turn = 0;
                    }),
                  ),
                ],
              ],
            ),
            InkWell(
              key: const ValueKey('voice-open93'),
              onTap: () => _thread(context, reply.id, hidden: widget.hidden),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  excerpt(row.prompt),
                  const SizedBox(height: 9),
                  Container(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      12,
                      8,
                      12,
                      10,
                    ),
                    decoration: BoxDecoration(
                      color: c.primaryContainer.withValues(alpha: .48),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label ?? context.tr('الردّ'),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: c.primary,
                          ),
                        ),
                        excerpt(reply, response: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  key: const ValueKey('voice-profile93'),
                  onPressed: () => _profile(context, who, revealed: true),
                  child: Text(
                    widget.hidden
                        ? context.tr('شوف مواقفه')
                        : board.members[who]!.name,
                  ),
                ),
                if (turns.length > 1)
                  FilledButton.tonal(
                    key: const ValueKey('voice-other93'),
                    onPressed: () => setState(() {
                      selected = who;
                      turn = 1 - turn % 2;
                    }),
                    child: Text(
                      turn.isEven
                          ? context.tr('مع شخص تاني')
                          : context.tr('الموقف الأول'),
                    ),
                  ),
              ],
            ),
            const _Pager92('voices'),
          ],
        ),
      ),
    );
  }
}

class _Decision93 extends StatelessWidget {
  const _Decision93(this.first, this.options);
  final Json first;
  final List<String> options;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final second = first['second71'] as Json?;
    final changed = second != null && second['vote'] != first['vote'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        key: const ValueKey('place-decision93'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('في الأول'),
            style: TextStyle(color: c.onSurfaceVariant),
          ),
          Text(
            options[first['vote'] as int],
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (second != null) ...[
            const SizedBox(height: 5),
            Text(
              !changed && first['vote'] == options.length - 1
                  ? context.tr('بعد ما عرفت')
                  : changed
                  ? context.tr('غيّرت اختيارك بعد التفصيلة الجديدة')
                  : context.tr('فضّلت نفس التصرّف بعد التفصيلة الجديدة'),
              style: TextStyle(color: c.primary, fontWeight: FontWeight.w700),
            ),
            if (changed) Text(options[second['vote'] as int]),
          ],
        ],
      ),
    );
  }
}
