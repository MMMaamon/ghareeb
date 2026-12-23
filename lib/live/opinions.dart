part of 'network.dart';

final _opinionCache = Expando<OpinionIndex>();
OpinionIndex _opinionIndex(Community b) =>
    _opinionCache[b] ??= OpinionIndex(b, _circleIndex(b));

/// The server and local transport only send invitations shared with this viewer.
/// Keep the same boundary when parsing restored snapshots and activity.
List<Json> _opinionInvitations(Community b, Set<String> mutual, Object? raw) {
  final viewer = b.me?.id;
  if (viewer == null || raw is! List || raw.isEmpty) return const [];
  final index = _opinionIndex(b);
  final ids = <String>{};
  final visible = <Json>[];
  for (final row in raw.whereType<Json>()) {
    final id = row['id'],
        actor = row['actor'],
        member = row['member'],
        post = row['post'],
        created = row['created_at'];
    if (id is! String ||
        id.isEmpty ||
        actor is! String ||
        member is! String ||
        actor == member ||
        post is! String ||
        created is! String ||
        DateTime.tryParse(created) == null ||
        (actor != viewer && member != viewer) ||
        !mutual.contains(actor == viewer ? member : actor) ||
        !b.members.containsKey(actor) ||
        !b.members.containsKey(member) ||
        !index.canInvite(post) ||
        b.entries[post]?.authorId == member ||
        !ids.add(id)) {
      continue;
    }
    visible.add(
      Map.unmodifiable({
        'id': id,
        'actor': actor,
        'member': member,
        'post': post,
        'created_at': created,
      }),
    );
  }
  return List.unmodifiable(visible);
}

bool _opinionEvent(Json event, Json? invite) =>
    invite != null &&
    event['kind'] == 'opinion' &&
    event['id'] == invite['id'] &&
    event['actor'] == invite['actor'] &&
    event['post'] == invite['post'] &&
    event['created_at'] == invite['created_at'];

bool _canOfferOpinion(LiveState state, Entry source) {
  final board = state.board;
  if (board == null ||
      board.me == null ||
      !_circleAnchorMatches(board, source) ||
      !_opinionIndex(board).canInvite(source.id)) {
    return false;
  }
  return state.mutual.any(
    (id) =>
        id != source.authorId &&
        id != board.me!.id &&
        board.members.containsKey(id),
  );
}

Future<void> _inviteOpinion(
  BuildContext context,
  Entry source,
  bool hidden, {
  bool mention = false,
}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  if (!_scopeCommunity72(scope) ||
      state.busy ||
      state.offline ||
      !_canOfferOpinion(state, source)) {
    return;
  }
  await showPageDialog<void>(
    context: context,
    builder: (_) => _OpinionPicker(
      source: source,
      viewer: state.me!.id,
      hidden: hidden,
      mention: mention,
    ),
  );
}

class _OpinionPicker extends ConsumerStatefulWidget {
  const _OpinionPicker({
    required this.source,
    required this.viewer,
    required this.hidden,
    required this.mention,
  });
  final Entry source;
  final String viewer;
  final bool hidden, mention;
  @override
  ConsumerState<_OpinionPicker> createState() => _OpinionPickerState();
}

class _OpinionPickerState extends ConsumerState<_OpinionPicker> {
  String? recipient;
  String query = '';
  bool sending = false;

  bool _valid(LiveState s) =>
      s.me?.id == widget.viewer && _canOfferOpinion(s, widget.source);
  bool _sent(LiveState s, String id) => s.opinionInvites.any(
    (i) =>
        i['actor'] == widget.viewer &&
        i['member'] == id &&
        i['post'] == widget.source.id,
  );

  Future<void> send() async {
    final id = recipient;
    if (id == null ||
        sending ||
        !canOpenPage(context) ||
        !_readCommunity72(ref)) {
      return;
    }
    final s = ref.read(liveProvider);
    if (!_valid(s) ||
        s.offline ||
        s.busy ||
        !s.mutual.contains(id) ||
        id == widget.source.authorId ||
        _sent(s, id)) {
      return;
    }
    setState(() => sending = true);
    final ok = await _act(context, ref, 'inviteOpinion', {
      'post': widget.source.id,
      'member': id,
      'enabled': true,
    }, success: context.tr('الدعوة اتبعتت'));
    if (!mounted) return;
    if (ok) {
      finishPage<void>(context);
    } else {
      setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final active = _community72(ref) && _valid(state);
    final source = widget.source;
    final b = state.board;
    final author = b?.members[source.authorId];
    final people = active
        ? state.mutual
              .where((id) => id != source.authorId && id != widget.viewer)
              .map((id) => b!.members[id])
              .whereType<Member>()
              .toList()
        : const <Member>[];
    final participating = <String>{};
    if (widget.mention && active) {
      // Looking up a mutual contact shouldn't silently unmask the authors
      // of contributions in the conversation that led to this picker.
      if (!widget.hidden) {
        final root = source.parent ?? source.id;
        final visibility = _circleIndex(b!);
        participating.add(b.entries[root]!.authorId);
        for (final e in b.replies[root] ?? const <Entry>[]) {
          if (visibility.visible(e.id)) participating.add(e.authorId);
        }
      }
      people.removeWhere((m) => !m.name.toLowerCase().contains(query));
      people.sort((x, y) {
        final a = participating.contains(x.id),
            other = participating.contains(y.id);
        return a == other ? x.name.compareTo(y.name) : (a ? -1 : 1);
      });
    }
    final ready = active && !state.busy && !state.offline && !sending;
    final selected = people.any(
      (m) => m.id == recipient && !_sent(state, m.id),
    );
    final c = Theme.of(context).colorScheme;
    return Dialog(
      key: const ValueKey('opinion-picker'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 490),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SizedBox(
                    width: 52,
                    height: 42,
                    child: CharacterScene.invite(),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.mention
                          ? context.tr('إشارة خاصة لشخص')
                          : context.tr('عايز رأيك'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('opinion-close'),
                    onPressed: sending ? null : () => closePage(context),
                    tooltip: context.tr('إلغاء'),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!active)
                        Text(context.tr('الموضوع ده مش متاح دلوقتي.'))
                      else ...[
                        Container(
                          decoration: BoxDecoration(
                            color: c.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                !widget.hidden && author != null
                                    ? author.name
                                    : source.parent == null
                                    ? context.tr('على منشور')
                                    : context.tr('على تعليق'),
                                style: TextStyle(
                                  color: c.primary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                source.body,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                textDirection: contentDirection(
                                  source.body,
                                  null,
                                ),
                                style: const TextStyle(
                                  height: 1.6,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          context.tr('اختار حد بتتابعوا بعض'),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        if (widget.mention) ...[
                          const SizedBox(height: 8),
                          TextField(
                            key: const ValueKey('mention-search69'),
                            enabled: ready,
                            onChanged: (value) => setState(() {
                              query = value.trim().toLowerCase();
                              recipient = null;
                            }),
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              hintText: context.tr('ابحث باللقب'),
                              prefixIcon: const Icon(
                                Icons.alternate_email_rounded,
                              ),
                            ),
                          ),
                          if (people.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(context.tr('مفيش نتائج')),
                            ),
                        ],
                        for (final person in people)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Material(
                              color: recipient == person.id
                                  ? c.primaryContainer
                                  : c.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color: recipient == person.id
                                      ? c.primary
                                      : c.outlineVariant,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                key: ValueKey('opinion-recipient-${person.id}'),
                                onTap: ready && !_sent(state, person.id)
                                    ? () =>
                                          setState(() => recipient = person.id)
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.all(11),
                                  child: Row(
                                    children: [
                                      PersonaAvatar(
                                        index: person.avatar,
                                        size: 40,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Text(
                                              person.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                            if (participating.contains(
                                              person.id,
                                            ))
                                              Text(
                                                context.tr('شارك في النقاش ده'),
                                                style: TextStyle(
                                                  color: c.primary,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            if (_sent(state, person.id))
                                              Text(
                                                context.tr('بعتّ له دعوة'),
                                                style: TextStyle(
                                                  color: c.onSurfaceVariant,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        recipient == person.id ||
                                                _sent(state, person.id)
                                            ? Icons.check_circle_rounded
                                            : Icons
                                                  .radio_button_unchecked_rounded,
                                        color: recipient == person.id
                                            ? c.primary
                                            : c.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 14),
                        Text(
                          context.tr(
                            'الدعوة بتوصل بلقبك ومش بتظهر لباقي الناس.',
                          ),
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            height: 1.6,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          context.tr('لو ردّ، كلامه هيظهر في النقاش.'),
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            height: 1.6,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (active) ...[
                const SizedBox(height: 12),
                FilledButton(
                  key: const ValueKey('opinion-send'),
                  onPressed: ready && selected ? send : null,
                  child: Text(
                    widget.mention
                        ? context.tr('ابعت الإشارة')
                        : context.tr('ابعت الدعوة'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
