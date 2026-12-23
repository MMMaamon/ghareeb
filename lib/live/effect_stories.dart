part of 'network.dart';

String _effectWire(ImpactKind kind) => kind.publicWire;
String _effectHint(ImpactKind kind) => switch (kind) {
  ImpactKind.understood => tr('اكتب إيه اللي خلّاك تحس إن حد فهمك.'),
  ImpactKind.perspective => tr('إيه اللي بقيت شايفه بطريقة مختلفة؟'),
  ImpactKind.laughter => tr('إيه اللي ضحّكك وغيّر يومك؟'),
  ImpactKind.support => tr('كلامه سندك إزاي وقتها؟'),
  ImpactKind.relief => tr('إيه اللي ريّحك في الكلام ده؟'),
};

class _EffectStory {
  const _EffectStory(this.target, this.reply, this.kind);
  final Entry target, reply;
  final ImpactKind kind;

  bool matches(String q) =>
      q.isEmpty ||
      target.body.toLowerCase().contains(q) ||
      reply.body.toLowerCase().contains(q) ||
      kind.label.toLowerCase().contains(q);
}

/// Project only explicit public replies. Never read the private reaction map,
/// aggregate feedback, activity text or thanks when building someone’s profile.
class _EffectIndex {
  final all = <_EffectStory>[];
  final byTarget = <String, List<_EffectStory>>{};
  final byReply = <String, _EffectStory>{};
  final mine = <String, _EffectStory>{};
  final available = <String>{};

  _EffectIndex(Community board) {
    for (final root in board.threads) {
      if (root.kind != 'story' && root.kind != 'ask') continue;
      final visible = <String, Entry>{root.id: root};
      available.add(root.id);
      for (final reply in board.replies[root.id] ?? const <Entry>[]) {
        final target = visible[reply.replyTo ?? root.id];
        if (target == null ||
            reply.kind != 'reply' ||
            reply.topic != root.topic ||
            reply.replyTargetUnavailable ||
            !reply.created.isAfter(target.created)) {
          continue;
        }
        if (reply.understanding != null &&
            !_understandingIndex(board).contains(reply.id)) {
          continue;
        }
        final kind = reply.publicEffect;
        if (kind == null) {
          available.add(reply.id);
        } else {
          final length = reply.body.trim().runes.length;
          if (target.authorId == reply.authorId ||
              target.publicEffect != null ||
              length < 6 ||
              length > 600) {
            continue;
          }
          all.add(_EffectStory(target, reply, kind));
        }
        visible[reply.id] = reply;
      }
    }
    all.sort((a, b) {
      final order = b.reply.created.compareTo(a.reply.created);
      return order == 0 ? a.reply.id.compareTo(b.reply.id) : order;
    });
    for (final x in all) {
      byReply[x.reply.id] = x;
      byTarget.putIfAbsent(x.target.id, () => []).add(x);
      if (x.reply.authorId == board.me?.id) {
        mine.putIfAbsent(x.target.id, () => x);
      }
    }
  }
}

final _effects = Expando<_EffectIndex>();
_EffectIndex _effectIndex(Community board) =>
    _effects[board] ??= _EffectIndex(board);
bool _canWriteEffect(Community board, Entry target) {
  final viewer = board.me?.id;
  if (viewer == null ||
      target.authorId == viewer ||
      !identical(board.entries[target.id], target)) {
    return false;
  }
  final index = _effectIndex(board);
  return index.available.contains(target.id) &&
      !index.mine.containsKey(target.id);
}

bool _validEffectNotice(Community b, Json event, Set<String> watched) {
  final type = event['kind'];
  if (type != 'reply' && type != 'watch') return true;
  final post = b.entries[event['post']];
  if (post == null || post.publicEffect == null) return true;
  final item = _effectIndex(b).byReply[post.id];
  return item != null &&
      event['actor'] == item.reply.authorId &&
      item.reply.authorId != b.me?.id &&
      (type == 'watch'
          ? watched.contains(item.reply.parent)
          : item.target.authorId == b.me?.id);
}

enum _EffectScope {
  all,
  mine,
  received;

  String label(BuildContext context) => switch (this) {
    all => context.tr('الكل'),
    mine => context.tr('حكيت أنا'),
    received => context.tr('على كلامي'),
  };
  bool accepts(_EffectStory x, String me) => switch (this) {
    all => true,
    mine => x.reply.authorId == me,
    received => x.target.authorId == me,
  };
}

class _EffectStamp extends StatelessWidget {
  const _EffectStamp(this.kind, {this.small = false});
  final ImpactKind kind;
  final bool small;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Row(
      children: [
        _ImpactPose(kind, size: small ? 31 : 43),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            kind.label,
            style: TextStyle(
              color: c.primary,
              height: 1.55,
              fontSize: small ? 15 : 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _EffectHeader extends StatelessWidget {
  const _EffectHeader(this.scope, this.change);
  final _EffectScope scope;
  final ValueChanged<_EffectScope> change;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(
              'ردود بيحكي فيها كل شخص إزاي كلمة من حد تاني فرّقت معاه.',
            ),
            style: TextStyle(
              color: c.onSurfaceVariant,
              fontSize: 15,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 4,
            children: [
              for (final v in _EffectScope.values)
                ChoiceChip(
                  key: ValueKey('live-effects-${v.name}'),
                  label: Text(v.label(context)),
                  selected: v == scope,
                  showCheckmark: false,
                  onSelected: (_) => change(v),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EffectCard extends ConsumerWidget {
  const _EffectCard({
    super.key,
    required this.item,
    required this.hidden,
    this.actions = true,
    this.onOpen,
  });
  final _EffectStory item;
  final bool hidden, actions;
  final ValueChanged<Entry>? onOpen;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(liveProvider.select((s) => s.board));
    if (b == null) return const SizedBox.shrink();
    final current = _effectIndex(b).byReply[item.reply.id];
    if (current == null || current.target.id != item.target.id) {
      return const SizedBox.shrink();
    }
    final c = Theme.of(context).colorScheme;
    final source = current.target, reply = current.reply;
    void open(Entry e) {
      if (onOpen != null) {
        onOpen!(e);
      } else {
        _thread(context, e.id, hidden: hidden);
      }
    }

    final speaker = source.authorId == b.me?.id
        ? context.tr('أنت')
        : hidden
        ? null
        : b.members[source.authorId]?.name;
    final quote = context.tr('الكلام الأصلي');
    final radius = BorderRadius.circular(15);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (actions) ...[
          _MemberBar(
            memberId: reply.authorId,
            hidden: hidden,
            time: reply.created,
            fromEntry: reply,
            maskedLabel: context.tr('اعرفه من مواقفه'),
          ),
          const SizedBox(height: 8),
        ],
        Material(
          borderRadius: radius,
          color: Color.alphaBlend(c.primary.withValues(alpha: .06), c.surface),
          child: InkWell(
            key: ValueKey('live-effect-target-${reply.id}'),
            onTap: () => open(source),
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.format_quote_rounded,
                        color: c.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          speaker == null ? quote : '$speaker · $quote',
                          style: TextStyle(
                            color: c.primary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  _EntryWords(
                    source,
                    child: Text(
                      source.body,
                      style: TextStyle(
                        color: c.onSurface,
                        fontSize: 16,
                        height: 1.65,
                      ),
                      textDirection: contentDirection(source.body, null),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('live-effect-reply-${reply.id}'),
            onTap: () => open(reply),
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _EffectStamp(current.kind, small: !actions),
                  const SizedBox(height: 5),
                  _EntryWords(
                    reply,
                    child: Text(
                      reply.body,
                      textDirection: contentDirection(reply.body, null),
                      maxLines: actions ? 7 : 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.onSurface,
                        fontSize: actions ? 17 : 16,
                        height: 1.7,
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    context.tr('افتح الردّ'),
                    style: TextStyle(
                      color: c.primary,
                      fontSize: 14,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (actions) ...[
          const Divider(height: 13),
          _EntryActions(entryId: reply.id, inThread: true, hidden: hidden),
        ],
      ],
    );
    if (!actions) return body;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        child: body,
      ),
    );
  }
}
