part of 'network.dart';

enum _OpinionScope { all, inbox, sent }

class _OpinionHome extends ConsumerWidget {
  const _OpinionHome({required this.hidden});
  final bool hidden;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final viewer = s.me?.id;
    final unread = s.activity.any((e) => e['kind'] == 'opinion' && s.unread(e));
    return ActionChip(
      key: const ValueKey('opinion-home'),
      avatar: Badge(
        isLabelVisible: unread,
        child: const SizedBox(
          width: 30,
          height: 28,
          child: CharacterScene.listen(),
        ),
      ),
      label: Text(context.tr('أكتر من رأي')),
      onPressed: () {
        if (viewer == null || !canOpenPage(context) || !_readCommunity72(ref)) {
          return;
        }
        pushPage<void>(
          context,
          (_) => _OpinionHub(viewer: viewer, hidden: hidden),
          private: true,
        );
      },
    );
  }
}

class _OpinionHub extends ConsumerStatefulWidget {
  const _OpinionHub({required this.viewer, required this.hidden});
  final String viewer;
  final bool hidden;
  @override
  ConsumerState<_OpinionHub> createState() => _OpinionHubState();
}

class _OpinionHubState extends ConsumerState<_OpinionHub> {
  _OpinionScope scope = _OpinionScope.all;

  Future<void> _remove(Json invite, bool sent) async {
    final state = ref.read(liveProvider);
    if (!_readCommunity72(ref) ||
        !canOpenPage(context) ||
        state.busy ||
        state.offline ||
        state.me?.id != widget.viewer ||
        !state.opinionInvites.contains(invite) ||
        invite[sent ? 'actor' : 'member'] != widget.viewer) {
      return;
    }
    await _act(
      context,
      ref,
      sent ? 'inviteOpinion' : 'dismissOpinion',
      sent
          ? {
              'post': invite['post'],
              'member': invite['member'],
              'enabled': false,
            }
          : {'id': invite['id']},
      success: sent ? context.tr('سحبت الدعوة') : context.tr('تجاهلت الدعوة'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final b = s.board;
    if (b == null || s.me?.id != widget.viewer || !_community72(ref)) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final c = Theme.of(context).colorScheme;
    final index = _opinionIndex(b);
    final all = scope == _OpinionScope.all;
    final sent = scope == _OpinionScope.sent;
    // Keep direct replies to comments visible alongside top-level prompts.
    // Both groups retain the index's latest-activity order.
    final topics = all
        ? [
            ...index.topics.where((e) => e.parent != null),
            ...index.topics.where((e) => e.parent == null),
          ]
        : const <Entry>[];
    final invitations = all
        ? const <Json>[]
        : s.opinionInvites
              .where(
                (i) =>
                    i[sent ? 'actor' : 'member'] == widget.viewer &&
                    b.entries.containsKey(i['post']),
              )
              .toList();
    final count = all ? topics.length : invitations.length;
    final unread = s.activity.any((e) => e['kind'] == 'opinion' && s.unread(e));
    Widget tab(_OpinionScope value, String name) => ChoiceChip(
      key: ValueKey('opinion-tab-${value.name}'),
      selected: scope == value,
      showCheckmark: false,
      label: Badge(
        isLabelVisible:
            unread && value == _OpinionScope.inbox && scope != value,
        child: Text(name),
      ),
      onSelected: (_) => setState(() => scope = value),
    );
    Widget header() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const SizedBox(
              width: 64,
              height: 52,
              child: CharacterScene.listen(),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                all
                    ? context.tr('موقف واحد، وكل واحد ردّ بطريقته.')
                    : sent
                    ? context.tr(
                        'الدعوة بينكم بس. لو ردّ، كلامه هيظهر في النقاش.',
                      )
                    : context.tr('محدّش هيعرف إنك تجاهلت الدعوة.'),
                style: TextStyle(
                  fontSize: 16,
                  height: 1.65,
                  color: c.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            tab(_OpinionScope.all, context.tr('نقاشات')),
            tab(_OpinionScope.inbox, context.tr('دعوات ليّ')),
            tab(_OpinionScope.sent, context.tr('دعواتي')),
          ],
        ),
        const SizedBox(height: 12),
        if (count == 0)
          Paper(
            child: Column(
              children: [
                const SizedBox(
                  width: 100,
                  height: 72,
                  child: CharacterScene.invite(),
                ),
                const SizedBox(height: 10),
                Text(
                  all
                      ? context.tr('لسه مفيش آراء مختلفة على نفس الكلام.')
                      : sent
                      ? context.tr('لسه مبعتّش دعوة.')
                      : context.tr('مفيش دعوات ليك دلوقتي.'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (sent)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      context.tr(
                        'تقدر تدعي حد بتتابعوا بعض من أي منشور أو ردّ متاح.',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
    return Scaffold(
      key: const ValueKey('opinion-hub'),
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(context.tr('أكتر من رأي')),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: ListView.builder(
              key: ValueKey(scope),
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 36),
              itemCount: 1 + count,
              itemBuilder: (context, i) {
                if (i == 0) return header();
                if (all) {
                  final prompt = topics[i - 1];
                  return _OpinionPreview(
                    source: prompt,
                    rows: index.responses(prompt.id),
                    hidden: widget.hidden,
                  );
                }
                final row = invitations[i - 1];
                final person = b.members[row[sent ? 'member' : 'actor']];
                final post = b.entries[row['post']];
                if (person == null || post == null) {
                  return const SizedBox.shrink();
                }
                final identity = row['id'];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Paper(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            PersonaAvatar(index: person.avatar, size: 42),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    person.name,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                  Text(
                                    sent
                                        ? context.tr('طلبت رأيه')
                                        : context.tr('طلب رأيك في نقاش'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: c.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _age(
                                context,
                                DateTime.parse(row['created_at'] as String),
                              ),
                              style: TextStyle(
                                color: c.onSurfaceVariant,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          post.parent == null
                              ? context.tr('على منشور')
                              : context.tr('على تعليق'),
                          style: TextStyle(
                            color: c.primary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        _CircleWords(post, compact: true),
                        const SizedBox(height: 10),
                        if (!sent)
                          Text(
                            context.tr('ردّك هيظهر في النقاش.'),
                            style: TextStyle(color: c.onSurfaceVariant),
                          ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            FilledButton.tonal(
                              key: ValueKey(
                                sent
                                    ? 'opinion-outgoing-$identity'
                                    : 'opinion-incoming-$identity',
                              ),
                              onPressed: () {
                                if (ref
                                    .read(liveProvider)
                                    .opinionInvites
                                    .contains(row)) {
                                  _openOpinion(context, post, widget.hidden);
                                }
                              },
                              child: Text(context.tr('افتح الآراء')),
                            ),
                            TextButton(
                              key: ValueKey(
                                sent
                                    ? 'opinion-withdraw-$identity'
                                    : 'opinion-dismiss-$identity',
                              ),
                              onPressed: s.busy || s.offline
                                  ? null
                                  : () => _remove(row, sent),
                              child: Text(
                                sent
                                    ? context.tr('سحب الدعوة')
                                    : context.tr('تجاهل الدعوة'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _OpinionPreview extends StatelessWidget {
  const _OpinionPreview({
    required this.source,
    required this.rows,
    required this.hidden,
  });
  final Entry source;
  final List<Entry> rows;
  final bool hidden;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[source.topic];
    Widget sample(Entry entry, Color accent) {
      final body = entry.isVoice
          ? entry.spokenLine
          : entry.body.split('\n\n').first;
      return Container(
        padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: accent.withValues(alpha: .62), width: 3),
          ),
        ),
        child: Text(
          body,
          textDirection: contentDirection(body, null),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            height: 1.6,
            fontSize: 15,
            color: c.onSurfaceVariant,
          ),
        ),
      );
    }

    final first = sample(rows.first, c.primary),
        second = sample(rows[1], _heardInk(context));
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('opinion-open-${source.id}'),
            onTap: () => _openOpinion(context, source, hidden),
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    children: [
                      Text(
                        source.parent == null
                            ? context.tr('آراء على منشور')
                            : context.tr('آراء على تعليق'),
                        style: TextStyle(
                          color: c.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      if (topic != null)
                        Text(
                          topic.label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: topicInk(context, topic),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    source.body,
                    textDirection: contentDirection(source.body, null),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.65,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, box) =>
                        box.maxWidth >= 520 &&
                            MediaQuery.textScalerOf(context).scale(15) < 19
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: first),
                              const SizedBox(width: 16),
                              Expanded(child: second),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              first,
                              const SizedBox(height: 12),
                              second,
                            ],
                          ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.tr('افتح الآراء'),
                          style: TextStyle(
                            color: c.primary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 19,
                        color: c.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
