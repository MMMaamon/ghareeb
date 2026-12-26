part of 'network.dart';

Future<void> _profile(
  BuildContext context,
  String memberId, {
  bool? revealed,
  Entry? fromEntry,
}) async {
  _Origin78? origin;
  if (fromEntry != null) {
    final scope = ProviderScope.containerOf(context, listen: false);
    final board = scope.read(liveProvider).board;
    if (board == null ||
        fromEntry.authorId != memberId ||
        board.entries[fromEntry.id]?.authorId != memberId) {
      return;
    }
    if (_scopeCommunity72(scope) && _circleAnchorMatches(board, fromEntry)) {
      origin = _origin78(fromEntry);
    }
  }
  final nameless = _nameless91(context);
  await _detail94(
    context,
    (_) => _LiveProfile(
      memberId: memberId,
      revealed: revealed ?? !nameless,
      origin: origin,
    ),
    person: memberId,
    visible: revealed ?? !nameless,
  );
}

Future<void> _thread(
  BuildContext context,
  String entryId, {
  bool? hidden,
}) async {
  final nameless = hidden ?? _nameless91(context);
  await _detail94(
    context,
    (_) => _LiveThread(entryId: entryId, hidden: nameless),
    post: entryId,
  );
}

Future<void> _chat(BuildContext context, String memberId) async {
  await pushPage<void>(
    context,
    (_) => _LiveChat(memberId: memberId),
    private: true,
  );
}

Future<bool> _confirmAction(
  BuildContext context,
  String title,
  String text,
  String label,
) async {
  return await showPageDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => closePage(ctx, false),
              child: Text(ctx.tr('إلغاء')),
            ),
            FilledButton(
              key: const ValueKey('live-confirm'),
              onPressed: () => closePage(ctx, true),
              child: Text(label),
            ),
          ],
        ),
      ) ??
      false;
}

Future<void> _blockLive(BuildContext context, WidgetRef ref, String id) async {
  final owner = ref.read(liveProvider).me?.id;
  if (owner == null || owner == id) return;
  if (!await _confirmAction(
    context,
    context.tr('حظر الشخصية'),
    _readCommunity72(ref)
        ? context.tr(
            'مش هتشوفوا مشاركات بعض. تقدر تلغي الحظر من إعدادات الحساب.',
          )
        : context.tr('مش هتشوفوا مشاركات بعض. تقدر ترجع عن الحظر من «شخصيتي».'),
    context.tr('تأكيد الحظر'),
  )) {
    return;
  }
  if (!context.mounted ||
      ref.read(liveProvider).me?.id != owner ||
      ref.read(liveProvider).board?.members[id] == null) {
    return;
  }
  await _act(context, ref, 'block', {
    'member': id,
    'enabled': true,
  }, success: context.tr('تم الحظر.'));
}

class _SafetyMenu extends ConsumerWidget {
  const _SafetyMenu({required this.memberId});
  final String memberId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    onPressed: () => _blockLive(context, ref, memberId),
    tooltip: context.tr('حظر الشخصية'),
    icon: const Icon(Icons.block_rounded, size: 21),
  );
}

class _Follow extends ConsumerWidget {
  const _Follow({required this.memberId});
  final String memberId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    if (memberId == s.me?.id || s.board?.members[memberId] == null) {
      return const SizedBox.shrink();
    }
    final on = s.following.contains(memberId);
    return FilledButton.tonalIcon(
      key: ValueKey('live-follow-$memberId'),
      onPressed: s.busy
          ? null
          : () async {
              if (on &&
                  s.talksTo(memberId) &&
                  !await _confirmAction(
                    context,
                    context.tr('إلغاء المتابعة'),
                    context.tr('إلغاء المتابعة أو الحظر بيقفل المحادثة.'),
                    context.tr('إلغاء المتابعة'),
                  )) {
                return;
              }
              if (!context.mounted ||
                  ref.read(liveProvider).following.contains(memberId) != on) {
                return;
              }
              await _act(context, ref, 'follow', {
                'member': memberId,
                'enabled': !on,
              });
            },
      icon: Icon(
        on ? Icons.person_remove_outlined : Icons.person_add_alt_rounded,
        size: 19,
      ),
      label: Text(on ? context.tr('إلغاء المتابعة') : context.tr('متابعة')),
    );
  }
}

class _MemberBar extends ConsumerWidget {
  const _MemberBar({
    required this.memberId,
    this.time,
    this.hidden = false,
    this.maskedLabel,
    this.fromEntry,
  });
  final Entry? fromEntry;
  final String? maskedLabel;
  final String memberId;
  final DateTime? time;
  final bool hidden;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final member = s.board?.members[memberId];
    if (member == null) return const SizedBox.shrink();
    final conceal = hidden && memberId != s.me?.id;
    final c = Theme.of(context).colorScheme;
    // Keep the speaker apart from the words below for a screen reader.
    return Semantics(
      container: true,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('live-person-$memberId'),
          onTap: () => _profile(
            context,
            memberId,
            revealed: !conceal,
            fromEntry: fromEntry,
          ),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                if (conceal)
                  const SizedBox(
                    width: 55,
                    height: 45,
                    child: CharacterScene.invite(),
                  )
                else
                  // The nickname follows, so the drawing stays silent.
                  ExcludeSemantics(
                    child: PersonaAvatar(index: member.avatar, size: 43),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        conceal
                            ? maskedLabel ?? context.tr('اعرفه من مواقفه')
                            : member.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: c.primary,
                          height: 1.5,
                        ),
                      ),
                      if (time case final t?)
                        Text(
                          _age(context, t),
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: c.onSurfaceVariant,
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
    );
  }
}

Future<void> _reportLive(
  BuildContext context,
  WidgetRef ref,
  Entry entry,
) async {
  final owner = ref.read(liveProvider).me?.id;
  if (owner == null || owner == entry.authorId) return;
  final reason = await showPageDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(ctx.tr('ما سبب البلاغ؟')),
      children: [
        for (final opt in [
          ('abuse', ctx.tr('إساءة أو تنمّر')),
          ('privacy', ctx.tr('كشف بيانات شخصية')),
          ('spam', ctx.tr('إزعاج أو محتوى متكرر')),
        ])
          SimpleDialogOption(
            padding: const EdgeInsets.all(16),
            onPressed: () => closePage(ctx, opt.$1),
            child: Text(opt.$2, style: const TextStyle(fontSize: 16)),
          ),
        TextButton(
          onPressed: () => closePage<String>(ctx),
          child: Text(ctx.tr('إلغاء')),
        ),
      ],
    ),
  );
  if (!context.mounted ||
      reason == null ||
      ref.read(liveProvider).me?.id != owner ||
      ref.read(liveProvider).board?.entries[entry.id]?.authorId !=
          entry.authorId) {
    return;
  }
  await _act(
    context,
    ref,
    'report',
    {'post': entry.id, 'reason': reason},
    success: ref.read(_playground) != null
        ? context.tr('البلاغ هنا تجريبي وبيخفي المشاركة عندك بس.')
        : context.tr('اتسجّل البلاغ واتخفت المشاركة عندك.'),
  );
}

// These are gestures chosen by the reader. They never depend on a person's
// profile picture, and don't announce an unrelated alias to a screen reader.
class _ImpactPose extends StatelessWidget {
  const _ImpactPose(
    this.kind, {
    this.size = 40,
    this.active = false,
    this.play = false,
  });
  final ImpactKind kind;
  final double size;
  final bool active, play;

  @override
  Widget build(BuildContext context) => ExpressionFace(
    kind.expression,
    size: size,
    active: active,
    playOnOpen: play,
  );
}

class _ImpactPicker extends ConsumerWidget {
  const _ImpactPicker({
    required this.includeCircleLink,
    required this.includeOpinionLink,
    required this.viewer,
    required this.author,
    required this.target,
    required this.selected,
    this.quickTarget,
    required this.anchor,
  });
  // Tie both dialogs to the specific words the reader was shown.
  final (_ReadTurn, _Origin78) anchor;
  final Entry? quickTarget;
  final bool includeCircleLink, includeOpinionLink;
  final String viewer, author;
  final ContentRef target;
  final ImpactKind? selected;

  // A periodic refresh can change the account, withdraw a reply or bring
  // in a new selection made on another device while the sheet is open.
  bool available(LiveState state) {
    final entry = state.board?.entries[target.id];
    return state.me?.id == viewer &&
        author != viewer &&
        entry != null &&
        entry.authorId == author &&
        (_readTurn(entry), _origin78(entry)) == anchor &&
        (quickTarget == null ||
            (!state.offline &&
                _circleAnchorMatches(state.board!, quickTarget!))) &&
        (entry.parent == null) == (target.type == ContentType.post);
  }

  bool current(LiveState state) =>
      available(state) && state.board!.myImpacts[target.key] == selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    final b = state.board;
    final entry = b?.entries[target.id];
    final quick = quickTarget != null;
    final own = b == null || quick ? null : _effectIndex(b).mine[target.id];
    final enhanced = _community72(ref);
    final heard = b != null && entry != null && enhanced && !quick
        ? _heardIndex(b).actions[entry.id]
        : null;
    final c = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(15);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (quick) ...[
                  Icon(Icons.lock_outline_rounded, size: 19, color: c.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    quick
                        ? (target.type == ContentType.post
                              ? context.tr('تفاعل خاص على الموقف')
                              : context.tr('تفاعل خاص على الردّ'))
                        : context.tr('الكلام ده أثّر فيك إزاي؟'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const ValueKey('live-effect-close'),
                  onPressed: () => closePage<String>(context),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: context.tr('إلغاء'),
                ),
              ],
            ),
            if (!current(state))
              Text(
                available(state)
                    ? context.tr('تفاعلك اتغيّر. افتح الاختيارات تاني.')
                    : context.tr('المشاركة دي مبقتش متاحة.'),
              )
            else ...[
              if (quick && entry != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    entry.body,
                    key: const ValueKey('quick-impact-source'),
                    textDirection: contentDirection(entry.body, null),
                    style: Theme.of(context).textTheme.bodyLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  enhanced
                      ? context.tr(
                          'صاحب الكلام بس هيشوف لقبك وتفاعلك. تقدر تغيّره أو تشيله.',
                        )
                      : context.tr(
                          'لقبك وتفاعلك بيظهروا لصاحب الكلام بس. مفيش عدّاد عام.',
                        ),
                  style: TextStyle(
                    color: c.onSurfaceVariant,
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (context, space) {
                  final scaled =
                      MediaQuery.textScalerOf(context).scale(13) / 13;
                  final ar =
                      Localizations.localeOf(context).languageCode == 'ar';
                  final w = space.maxWidth / scaled;
                  final count = ar && w >= 320
                      ? 5
                      : w >= 325
                      ? 3
                      : w >= 182
                      ? 2
                      : 1;
                  Widget tile(ImpactKind kind, {bool horizontal = false}) {
                    final pose = Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _ImpactPose(
                          kind,
                          size: horizontal ? 46 : 53,
                          play: enhanced,
                          active: selected == kind,
                        ),
                        if (selected == kind)
                          PositionedDirectional(
                            end: -5,
                            top: -4,
                            child: Icon(
                              Icons.check_circle_rounded,
                              color: c.primary,
                              size: 19,
                            ),
                          ),
                      ],
                    );
                    final label = Text(
                      kind.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: count == 5 && !enhanced ? 13 : 14,
                        height: 1.5,
                        fontWeight: selected == kind
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: selected == kind
                            ? c.onPrimaryContainer
                            : c.onSurface,
                      ),
                    );
                    return Semantics(
                      button: true,
                      selected: selected == kind,
                      child: Material(
                        color: selected == kind
                            ? c.primaryContainer
                            : c.surfaceContainerLow,
                        borderRadius: radius,
                        child: InkWell(
                          key: ValueKey('live-effect-${kind.name}'),
                          borderRadius: radius,
                          onTap: state.busy || state.offline
                              ? null
                              : () => closePage(context, kind.name),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: horizontal ? 8 : 3,
                              vertical: horizontal ? 6 : 9,
                            ),
                            child: horizontal
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      pose,
                                      const SizedBox(width: 8),
                                      Flexible(child: label),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      pose,
                                      const SizedBox(height: 6),
                                      label,
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    );
                  }

                  const kinds = ImpactKind.values;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (
                        var first = 0;
                        first < kinds.length;
                        first += count
                      ) ...[
                        if (first > 0) const SizedBox(height: 6),
                        if (first == kinds.length - 1 || count == 1)
                          tile(kinds[first], horizontal: true)
                        else
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (
                                  var i = first;
                                  i < math.min(first + count, kinds.length);
                                  i++
                                ) ...[
                                  if (i != first) const SizedBox(width: 6),
                                  Expanded(child: tile(kinds[i])),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ],
                  );
                },
              ),
              if (selected != null)
                TextButton(
                  key: const ValueKey('live-effect-clear'),
                  onPressed: state.busy || state.offline
                      ? null
                      : () => closePage(context, ''),
                  child: Text(context.tr('إلغاء التقدير')),
                ),
              if (enhanced && !quick && entry != null) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.tr(
                      'اضغط مطوّلًا على «تفاعل» عشان تفتح التفاعلات الخاصة بسرعة.',
                    ),
                    style: TextStyle(
                      color: c.onSurfaceVariant,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ),
                _ResponseTray(
                  state,
                  entry,
                  heard,
                  includeCircle: includeCircleLink,
                  includeOpinions: includeOpinionLink,
                ),
              ],
              if (!quick &&
                  b != null &&
                  entry != null &&
                  (own != null || _canWriteEffect(b, entry))) ...[
                const Divider(height: 28),
                Text(
                  context.tr('فرق معايا'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  ref.watch(_playground) != null
                      ? context.tr('الردّ ده هيظهر لكل الشخصيات في التجربة.')
                      : context.tr(
                          'التفاعل فوق خاص. الردّ ده هيظهر لكل أعضاء غريب بلقبك المستعار.',
                        ),
                  style: TextStyle(
                    color: c.onSurfaceVariant,
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.tonal(
                  key: ValueKey(
                    own == null
                        ? 'live-public-effect-${target.id}'
                        : 'live-open-effect-${target.id}',
                  ),
                  onPressed: state.busy
                      ? null
                      : () => closePage(
                          context,
                          own == null
                              ? 'publicEffect'
                              : 'openEffect:${own.reply.id}',
                        ),
                  child: Text(
                    own == null
                        ? context.tr('اكتب ردّ للكل')
                        : context.tr('ردّك المنشور'),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _EntryActions extends ConsumerWidget {
  const _EntryActions({
    required this.entryId,
    this.inThread = false,
    this.hidden = false,
    this.includeVoiceLink = true,
    this.includeHeardLink = true,
    this.includeCircleLink = true,
    this.includeOpinionLink = true,
  });
  final String entryId;
  final bool inThread,
      hidden,
      includeVoiceLink,
      includeHeardLink,
      includeOpinionLink,
      includeCircleLink;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final board = s.board;
    final e = board?.entries[entryId];
    final viewer = s.me?.id;
    if (board == null || e == null || viewer == null) {
      return const SizedBox.shrink();
    }
    final self = e.authorId == viewer;
    final enhanced = _community72(ref);
    final canVoice = enhanced && _canVoice(board, e);
    final opinions =
        enhanced &&
        includeOpinionLink &&
        _opinionIndex(board).canInvite(entryId);
    void openRound() {
      if (context.mounted &&
          opinions &&
          ref.read(liveProvider).me?.id == viewer) {
        _openOpinion(context, e, hidden);
      }
    }

    final canFollow = enhanced && !self && _circleIndex(board).visible(e.id);
    final canDiscover =
        canFollow && includeCircleLink && _canDiscover(board, e);
    void discover() {
      if (!context.mounted || !canDiscover) return;
      final latest = ref.read(liveProvider);
      final b = latest.board;
      if (b != null && latest.me?.id == viewer && _canDiscover(b, e)) {
        _openCircle(context, hidden, anchor: e);
      }
    }

    final heardIndex = enhanced && e.parent != null ? _heardIndex(board) : null;
    final heard = heardIndex?.actions[e.id];
    final chat = includeHeardLink ? heardIndex?.byTurn[e.id] : null;
    Future<void> writeHeard(String requested) async {
      if (heard == null ||
          requested != heard.wire ||
          !context.mounted ||
          ref.read(liveProvider).me?.id != viewer) {
        return;
      }
      await _writeHeard(context, e, heard);
    }

    final group = enhanced && includeVoiceLink
        ? _voiceIndex(board).forEntry(e)
        : null;
    Future<void> writeVoice() async {
      if (!canVoice ||
          !context.mounted ||
          ref.read(liveProvider).me?.id != viewer) {
        return;
      }
      await _writeVoice(context, e);
    }

    final groundMode = e.ground == Ground.split ? Ground.follow : Ground.split;
    final canPick = enhanced && self && s.pickSources.contains(entryId);
    final picked =
        canPick && _picksFor(s, viewer).any((p) => p.post == entryId);
    final canGround = enhanced && _canGround(board, e, groundMode);
    Future<void> writeGround() async {
      if (!canGround || !context.mounted) return;
      final current = ref.read(liveProvider);
      final entry = current.board?.entries[e.id];
      if (entry == null ||
          current.me?.id != viewer ||
          current.busy ||
          _readTurn(entry) != _readTurn(e) ||
          entry.ground != e.ground) {
        return;
      }
      await _writeGround(context, entry, groundMode);
    }

    final care =
        enhanced &&
        board.entries[e.parent ?? e.id]?.intent != PostIntent.listen &&
        _canCheckIn(board, e, CheckIn.ask);
    final answerCare = enhanced && _canCheckIn(board, e, CheckIn.update);
    Future<void> careAction(String action) async {
      final current = ref.read(liveProvider);
      final entry = current.board?.entries[e.id];
      if (!enhanced ||
          current.busy ||
          current.me?.id != viewer ||
          entry == null ||
          _readTurn(entry) != _readTurn(e)) {
        return;
      }
      if (action == 'careLater') {
        if (s.later.contains(entry.id) == current.later.contains(entry.id)) {
          await _toggleLater(context, ref, entry);
        }
        return;
      }
      final intent = answerCare ? CheckIn.update : CheckIn.ask;
      if (_canCheckIn(current.board!, entry, intent)) {
        await _writeCare(context, entry, intent);
      }
    }

    final rootId = e.parent ?? e.id;
    final root = board.entries[rootId];
    final watched = s.watched.contains(rootId);
    final canPin = enhanced && _canPin69(s, e);
    final pinned = canPin && _pin69(s, rootId) == e.id;
    final canMention = opinions && _canOfferOpinion(s, e);
    final canMove = _canMove(board, e);
    final canCheck = _canUnderstand(board, e, Understanding.check);
    final canAnswer = _canUnderstand(board, e, Understanding.confirm);
    final moves = _moveIndex(board).byTarget[entryId];
    final canLink = _canWriteFrom(board, e);
    final listenOnly = enhanced && root?.intent == PostIntent.listen;
    final canDiscuss = !listenOnly && _canDiscussWith(board, e);
    final canUpdate = e.parent == null
        ? self
        : inThread &&
              !self &&
              e.kind == 'reply' &&
              !e.replyTargetUnavailable &&
              root?.authorId == viewer &&
              root?.topic == e.topic;
    final canLinkUpdate = canUpdate && e.checkIn == null && e.ground == null;
    // The outcome of the member's own story belongs to its discussion page.
    final updates =
        canLinkUpdate && (!enhanced || inThread && e.parent == null);
    final saved = s.saved.contains(entryId);
    final key = e.parent == null
        ? ContentRef.post(e.id)
        : ContentRef.reply(e.id);
    final effect = board.myImpacts[key.key];
    final count = e.visibleReplyCount ?? board.replies[e.id]?.length ?? 0;
    final c = Theme.of(context).colorScheme;

    Future<void> publicNote([String? existing]) async {
      final now = ref.read(liveProvider);
      final b = now.board;
      final target = b?.entries[entryId];
      if (now.busy ||
          now.me?.id != viewer ||
          b == null ||
          target == null ||
          target.authorId != e.authorId ||
          target.parent != e.parent ||
          target.replyTo != e.replyTo ||
          target.body != e.body ||
          target.created != e.created) {
        return;
      }
      if (existing != null) {
        if (_effectIndex(b).mine[entryId]?.reply.id == existing) {
          await _thread(context, existing, hidden: hidden);
        }
      } else if (_canWriteEffect(b, target)) {
        await _writeEffect(context, target, hidden: hidden);
      }
    }

    Future<void> impact({bool quick = false}) async {
      if (quick && (!enhanced || s.offline || !canFollow)) return;
      final picker = _ImpactPicker(
        includeCircleLink: includeCircleLink,
        includeOpinionLink: includeOpinionLink,
        viewer: viewer,
        author: e.authorId,
        target: key,
        selected: effect,
        quickTarget: quick ? e : null,
        anchor: (_readTurn(e), _origin78(e)),
      );
      final pending = quick
          ? showPageDialog<String>(
              context: context,
              builder: (ctx) => Dialog(
                key: ValueKey('quick-impact-$entryId'),
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 20,
                ),
                constraints: const BoxConstraints(maxWidth: 476),
                child: picker,
              ),
            )
          : showPageSheet<String>(
              context: context,
              constraints: BoxConstraints(maxWidth: enhanced ? 540 : 460),
              builder: (_) => picker,
            );
      final response = await pending;
      if (!context.mounted || response == null || response == effect?.name) {
        return;
      }
      final latest = ref.read(liveProvider);
      if (latest.busy || latest.offline || !picker.current(latest)) return;
      if (enhanced && response.startsWith('cue/')) {
        final cue = _ReplyCue.values
            .where((item) => item.name == response.substring(4))
            .firstOrNull;
        final b = latest.board;
        if (cue == null ||
            b == null ||
            latest.offline ||
            !_circleAnchorMatches(b, e) ||
            !cue.allows(b, e)) {
          return;
        }
        return _composeLive(
          context,
          parent: rootId,
          replyTo: e.parent == null ? null : e.id,
          initialStyle: cue.style,
          replyCue: cue,
        );
      }
      if (response == 'passage' && enhanced) return _replyToPassage(context, e);
      if (response == 'opinions') {
        openRound();
        return;
      }
      if (response == 'circle') {
        discover();
        return;
      }
      if (response == 'ground') return writeGround();
      if (response == 'voice') return writeVoice();
      if (response == heard?.wire) return writeHeard(response);
      if (response == 'careLater' || response == 'careAsk') {
        return careAction(response);
      }
      if (response == 'publicEffect') return publicNote();
      if (response.startsWith('openEffect:')) {
        return publicNote(response.substring('openEffect:'.length));
      }
      if (response.isNotEmpty &&
          !ImpactKind.values.any((k) => k.name == response)) {
        return;
      }
      await _act(
        context,
        ref,
        'impact',
        {'post': e.id, 'kind': response.isEmpty ? null : response},
        success: response.isEmpty
            ? context.tr('اتشال تفاعلك.')
            : context.tr('تفاعلك وصل.'),
      );
    }

    final strip =
        canFollow &&
        root != null &&
        _canPassage(board, e) &&
        (context.findAncestorWidgetOfExactType<_FeedEntry>() != null ||
            context.findAncestorStateOfType<_LiveThreadState>() != null);
    final follow =
        (strip ||
            enhanced && self && inThread && e.replyStyle == ReplyStyle.ask)
        ? _follow71(board, e)
        : null;
    final fast = canFollow && !s.busy && !s.offline;
    void openQuick() => impact(quick: true);

    // The earlier environment keeps its picker and shortcut row.
    Widget react() => Tooltip(
      message: effect == null
          ? context.tr('كلامك أثّر فيّ')
          : context.tr('تغيير أو إلغاء التقدير'),
      child: TextButton(
        key: ValueKey('live-impact-$entryId'),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          backgroundColor: effect == null ? null : c.primaryContainer,
          foregroundColor: effect == null ? c.primary : c.onPrimaryContainer,
        ),
        onPressed: s.busy ? null : () => impact(),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.center,
          spacing: 5,
          children: [
            if (effect == null)
              const ExpressionFace(Expression.wave, size: 29)
            else
              _ImpactPose(effect, size: 28),
            Text(effect?.label ?? context.tr('تفاعل')),
          ],
        ),
      ),
    );

    final discussion = count == 0
        ? context.tr('النقاش')
        : context.tr('النقاش · {0}', [count]);
    void open() => _thread(context, entryId, hidden: hidden);
    void reply() => _composeLive(
      context,
      parent: e.parent ?? e.id,
      replyTo: e.parent == null ? null : e.id,
    );

    Future<void> startDialogue(ReplyStyle style) async {
      final current = ref.read(liveProvider);
      final target = current.board?.entries[entryId];
      if (current.busy ||
          current.me?.id != viewer ||
          target == null ||
          target.authorId != e.authorId ||
          target.parent != e.parent ||
          current.board?.entries[rootId]?.authorId != root?.authorId ||
          !_canDiscussWith(current.board!, target)) {
        return;
      }
      await _composeLive(
        context,
        parent: rootId,
        replyTo: e.parent == null ? null : e.id,
        initialStyle: style,
      );
    }

    final ask = IconButton(
      key: ValueKey('live-ask-$entryId'),
      tooltip: context.tr('اسأل عن تفصيلة'),
      onPressed: s.busy ? null : () => startDialogue(ReplyStyle.ask),
      icon: const Icon(Icons.contact_support_outlined, size: 21),
    );

    Widget linkAction(bool withLabel) {
      final label = context.tr('احكي موقف شبهه');
      final buttonKey = ValueKey('live-quote-$entryId');
      void write() {
        final current = ref.read(liveProvider);
        final target = current.board?.entries[entryId];
        if (current.busy ||
            current.me?.id != viewer ||
            target == null ||
            target.authorId != e.authorId ||
            target.parent != e.parent ||
            current.board?.entries[rootId]?.authorId != root?.authorId) {
          return;
        }
        _composeLive(context, quoteId: e.id);
      }

      const icon = Icon(Icons.format_quote_rounded, size: 22);
      return withLabel
          ? TextButton.icon(
              key: buttonKey,
              onPressed: s.busy ? null : write,
              icon: icon,
              label: Text(label),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
            )
          : IconButton(
              key: buttonKey,
              tooltip: label,
              onPressed: s.busy ? null : write,
              icon: icon,
            );
    }

    // Other ways to respond, listed with an explanation instead of a long
    // menu. Each one still checks the exact turn before opening an editor.
    final written = enhanced ? _effectIndex(board).mine[entryId] : null;
    final ways = <_Way81>[
      if (enhanced && canDiscuss)
        (
          value: 'ask',
          key: ValueKey('live-menu-ask-$entryId'),
          icon: Icons.help_outline_rounded,
          title: context.tr('اسأل عن تفصيلة'),
          about: context.tr('سؤال قصير يوضّح الكلام قبل ما تحكم.'),
        ),
      if (enhanced && _canPassage(board, e))
        (
          value: 'passage',
          key: ValueKey('passage-write-$entryId'),
          icon: Icons.format_quote_rounded,
          title: context.tr('ردّ على جملة'),
          about: context.tr('اختار جملة واحدة وردّ عليها بس.'),
        ),
      if (enhanced && canDiscuss)
        (
          value: 'disagree',
          key: ValueKey('live-menu-disagree-$entryId'),
          icon: Icons.forum_outlined,
          title: context.tr('اختلف باحترام'),
          about: context.tr('قول رأي مختلف من غير ما تهاجم صاحبه.'),
        ),
      if (enhanced && canMove)
        (
          value: 'move',
          key: ValueKey('live-menu-move-$entryId'),
          icon: Icons.alt_route_rounded,
          title: _myMove(board, e) == null
              ? context.tr('لو أنا مكانك')
              : context.tr('راجع اختيارك'),
          about: context.tr('قول كنت هتعمل إيه في نفس الموقف.'),
        ),
      if (enhanced && canCheck)
        (
          value: 'understand',
          key: ValueKey('live-menu-understand-$entryId'),
          icon: Icons.check_circle_outline_rounded,
          title: Understanding.check.label,
          about: context.tr('اكتب اللي فهمته، وصاحب الكلام يأكّده أو يوضّحه.'),
        ),
      if (canVoice)
        (
          value: 'voice',
          key: ValueKey('voice-write-$entryId'),
          icon: Icons.record_voice_over_outlined,
          title: context.tr('هتقول إيه؟'),
          about: context.tr('اكتب الجملة اللي كنت هتقولها للشخص التاني.'),
        ),
      if (canGround)
        (
          value: 'ground',
          key: ValueKey('ground-write-$entryId'),
          icon: Icons.join_inner_rounded,
          title: groundMode.label,
          about: context.tr('قول متفق معاه في إيه ومختلف في إيه.'),
        ),
      if (heard != null)
        (
          value: heard.wire,
          key: ValueKey('heard-write-$entryId'),
          icon: Icons.hearing_rounded,
          title: heard.label,
          about: heard == Heard.note
              ? context.tr('قول الكلام وصلك إزاي وإيه اللي كان يفرق معاك.')
              : context.tr('اكتب نفس الفكرة بكلام أوضح.'),
        ),
      if (enhanced && canLink)
        (
          value: 'quote',
          key: ValueKey('live-menu-quote-$entryId'),
          icon: Icons.post_add_rounded,
          title: context.tr('احكي موقف شبهه'),
          about: context.tr('منشور جديد منك مربوط بالكلام ده.'),
        ),
      if (enhanced && _canWriteEffect(board, e))
        (
          value: 'publicEffect',
          key: ValueKey('live-menu-effect-$entryId'),
          icon: Icons.volunteer_activism_outlined,
          title: context.tr('فرق معايا'),
          about: context.tr('ردّ ظاهر للكل تحكي فيه الكلام غيّر إيه.'),
        )
      else if (written != null)
        (
          value: 'openEffect',
          key: ValueKey('live-menu-open-effect-$entryId'),
          icon: Icons.volunteer_activism_outlined,
          title: context.tr('ردّك المنشور'),
          about: context.tr('ردّ ظاهر للكل تحكي فيه الكلام غيّر إيه.'),
        ),
      if (enhanced && canLinkUpdate && e.parent != null)
        (
          value: 'update81',
          key: ValueKey('live-update-$entryId'),
          icon: Icons.add_link_rounded,
          title: context.tr('اربط ردّه بتحديثك'),
          about: context.tr('احكي اللي حصل بعد ما سمعت ردّه.'),
        ),
      if (care || answerCare)
        (
          value: 'careAsk',
          key: ValueKey('care-write-$entryId'),
          icon: Icons.favorite_border_rounded,
          title: answerCare ? CheckIn.update.label : CheckIn.ask.label,
          about: answerCare
              ? CheckIn.update.hint
              : context.tr('اسأله عن اللي حصل معاه من وقتها.'),
        ),
      if (care)
        (
          value: 'careLater',
          key: ValueKey('care-later-$entryId'),
          icon: Icons.schedule_outlined,
          title: s.later.contains(entryId)
              ? context.tr('شيل من «أسأل بعدين»')
              : context.tr('أسأل بعدين'),
          about: context.tr('احفظها عندك عشان تفتكر تسأله.'),
        ),
      if (opinions)
        (
          value: 'opinions',
          key: ValueKey('opinion-menu-$entryId'),
          icon: Icons.groups_outlined,
          title: context.tr('أكتر من رأي'),
          about: context.tr('اقرأ الآراء المختلفة على نفس الكلام.'),
        ),
      if (canMention)
        (
          value: 'mention69',
          key: ValueKey('mention-menu69-$entryId'),
          icon: Icons.alternate_email_rounded,
          title: context.tr('إشارة خاصة لشخص'),
          about: context.tr('ادعُ حد بتتابعوا بعض يقول رأيه.'),
        ),
      if (canDiscover)
        (
          value: 'circle',
          key: ValueKey('circle-see-$entryId'),
          icon: Icons.person_search_outlined,
          title: context.tr('شوفه في موقف تاني'),
          about: context.tr('اقرأ مواقف تانية لنفس الشخص.'),
        ),
    ];
    PopupMenuItem<String> item(
      IconData icon,
      String value,
      String label, {
      Key? key,
      bool danger = false,
    }) => PopupMenuItem(
      key: key,
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: danger ? c.error : c.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
        ],
      ),
    );
    final watch = item(
      watched
          ? Icons.notifications_off_outlined
          : Icons.notifications_none_rounded,
      watched ? 'unwatch' : 'watch',
      watched ? context.tr('إلغاء متابعة النقاش') : context.tr('تابع النقاش'),
      key: ValueKey('live-watch-$entryId'),
    );
    final share = item(
      Icons.link_rounded,
      'share',
      e.parent == null
          ? context.tr('نسخ رابط النقاش')
          : context.tr('نسخ رابط الردّ'),
      key: ValueKey('live-share-$entryId'),
    );
    final safety = [
      item(Icons.flag_outlined, 'report', context.tr('إبلاغ'), danger: true),
      item(
        Icons.block_rounded,
        'block',
        context.tr('حظر الشخصية'),
        danger: true,
      ),
    ];
    final withdraw = item(
      Icons.delete_outline_rounded,
      'withdraw',
      context.tr('حذف مشاركتي'),
      danger: true,
    );
    // Reporting and blocking open the menu, so they are never below the fold.
    List<PopupMenuEntry<String>> simpleMenu(BuildContext ctx) => [
      if (!self) ...[...safety, const PopupMenuDivider()],
      if (canPin)
        item(
          pinned ? Icons.push_pin : Icons.push_pin_outlined,
          'pin69',
          pinned ? ctx.tr('إلغاء التثبيت') : ctx.tr('تثبيت ردّ ساعدني'),
          key: ValueKey('pin-menu69-$entryId'),
        ),
      if (canPick)
        item(
          Icons.auto_stories_outlined,
          'pick',
          picked ? ctx.tr('تعديل في حكايتي') : ctx.tr('ضيف لحكايتي'),
          key: ValueKey('story-write-$entryId'),
        ),
      if (canFollow)
        item(
          s.following.contains(e.authorId)
              ? Icons.person_remove_outlined
              : Icons.person_add_alt_outlined,
          'circleFollow',
          s.following.contains(e.authorId)
              ? ctx.tr('إلغاء المتابعة')
              : ctx.tr('تابع من هنا'),
          key: ValueKey('circle-follow-menu-$entryId'),
        ),
      if (e.parent != null)
        if (_branchWatchMenu71(ctx, s, e) case final item?) item,
      watch,
      share,
      if (ways.isNotEmpty) ...[
        const PopupMenuDivider(),
        item(
          Icons.more_horiz_rounded,
          'ways81',
          ctx.tr('طرق تانية للردّ'),
          key: ValueKey('ways81-$entryId'),
        ),
      ],
      if (self) ...[const PopupMenuDivider(), withdraw],
    ];
    List<PopupMenuEntry<String>> oldMenu(BuildContext ctx, bool quote) => [
      if (canDiscuss) ...[
        PopupMenuItem(
          key: ValueKey('live-menu-ask-$entryId'),
          value: 'ask',
          child: Text(ctx.tr('اسأل عن تفصيلة')),
        ),
        PopupMenuItem(
          key: ValueKey('live-menu-disagree-$entryId'),
          value: 'disagree',
          child: Text(ctx.tr('اختلف باحترام')),
        ),
      ],
      if (_canWriteEffect(board, e))
        PopupMenuItem(
          key: ValueKey('live-menu-effect-$entryId'),
          value: 'publicEffect',
          child: Text(ctx.tr('فرق معايا')),
        ),
      if (canCheck)
        PopupMenuItem(
          key: ValueKey('live-menu-understand-$entryId'),
          value: 'understand',
          child: Text(Understanding.check.label),
        ),
      if (canMove)
        PopupMenuItem(
          key: ValueKey('live-menu-move-$entryId'),
          value: 'move',
          child: Text(
            _myMove(board, e) == null
                ? ctx.tr('لو أنا مكانك')
                : ctx.tr('راجع اختيارك'),
          ),
        ),
      if (quote)
        PopupMenuItem(
          key: ValueKey('live-menu-quote-$entryId'),
          value: 'quote',
          child: Text(ctx.tr('احكي موقف شبهه')),
        ),
      share,
      watch,
      if (self) withdraw else ...safety,
    ];
    final save = IconButton(
      key: ValueKey('live-save-$entryId'),
      tooltip: saved ? context.tr('إزالة من المحفوظات') : context.tr('حفظ'),
      onPressed: s.busy
          ? null
          : () => _act(context, ref, 'save', {'post': e.id, 'enabled': !saved}),
      icon: Icon(
        saved ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
        color: saved ? c.primary : c.onSurfaceVariant,
        size: 22,
      ),
    );
    Widget overflow(
      List<PopupMenuEntry<String>> Function(BuildContext) items, {
      VoidCallback? openPart,
      VoidCallback? openAsk,
    }) {
      // The menu can outlive a refresh. Every action checks the turn again.
      Future<void> choose(String value) async {
        if (value == 'ways81') {
          final way = await _pickWay81(context, ways);
          if (way == null || !context.mounted) return;
          value = way;
        }
        if (!context.mounted) return;
        final latest = ref.read(liveProvider);
        final target = latest.board?.entries[e.id];
        if (latest.me?.id != viewer ||
            target == null ||
            target.authorId != e.authorId ||
            target.parent != e.parent ||
            latest.board?.entries[rootId] == null) {
          return;
        }
        if (value == 'watch71' && enhanced && e.parent != null) {
          await _branchWatchAction71(context, ref, s, e);
          return;
        }
        if (value == 'pin69' && canPin) {
          if (_pin69(latest, rootId) == _pin69(s, rootId)) {
            await _chooseReply69(context, ref, e);
          }
          return;
        }
        if (value == 'mention69' && canMention) {
          await _inviteOpinion(context, e, hidden, mention: true);
          return;
        }
        if (value == 'pick' && canPick) {
          if (latest.busy ||
              !latest.pickSources.contains(target.id) ||
              target.authorId != viewer ||
              _readTurn(e) != _readTurn(target)) {
            return;
          }
          final own = _picksFor(latest, viewer);
          if (picked != own.any((p) => p.post == target.id)) return;
          if (!picked && own.length >= 3) {
            await _managePicks(context);
          } else {
            await _editPick(context, target);
          }
          return;
        }
        if (value == 'passage' && enhanced) {
          if (openPart != null) return openPart();
          return _replyToPassage(context, e);
        }
        if (value == 'opinions') {
          openRound();
          return;
        }
        if (value == 'circle') {
          discover();
          return;
        }
        if (value == 'circleFollow' && canFollow) {
          await _changeCircleFollow(
            context,
            ref,
            e,
            hidden: hidden,
            viewer: viewer,
            following: s.following.contains(e.authorId),
          );
          return;
        }
        if (value == 'ground') return writeGround();
        if (value == 'voice') return writeVoice();
        if (value == heard?.wire) return writeHeard(value);
        if (value == 'careLater' || value == 'careAsk') {
          return careAction(value);
        }
        if (value == 'publicEffect') return publicNote();
        if (value == 'update81') {
          if (latest.busy) return;
          return _composeLive(
            context,
            parent: rootId,
            replyTo: e.parent == null ? null : e.id,
            outcome: true,
          );
        }
        if (value == 'openEffect') {
          return publicNote(written?.reply.id);
        }
        if (value == 'understand') {
          if (!latest.busy &&
              target.body == e.body &&
              target.replyTo == e.replyTo &&
              target.created == e.created &&
              _canUnderstand(latest.board!, target, Understanding.check)) {
            await _writeUnderstanding(
              context,
              target,
              Understanding.check,
              hidden: hidden,
            );
          }
        } else if (value == 'move') {
          if (!latest.busy && _canMove(latest.board!, target)) {
            await _writeMove(context, target);
          }
        } else if (value == 'ask' && openAsk != null) {
          openAsk();
        } else if (value == 'ask' || value == 'disagree') {
          await startDialogue(
            value == 'ask' ? ReplyStyle.ask : ReplyStyle.disagree,
          );
        } else if (value == 'quote') {
          if (!latest.busy && _canWriteFrom(latest.board!, target)) {
            await _composeLive(context, quoteId: target.id);
          }
        } else if (value == 'share') {
          await _sharePost(context, e.id);
        } else if (value == 'watch' || value == 'unwatch') {
          // The menu can outlive a refresh. Apply the displayed
          // action only if the discussion still needs the change.
          final enable = value == 'watch';
          if (latest.busy || latest.watched.contains(rootId) == enable) {
            return;
          }
          await _act(
            context,
            ref,
            'watch',
            {'post': rootId, 'enabled': enable},
            success: enable
                ? context.tr('هتلاقي الردود الجديدة في «النشاط».')
                : null,
          );
        } else if (value == 'withdraw') {
          final yes = await _confirmAction(
            context,
            context.tr('حذف مشاركتي'),
            context.tr(
              'هتختفي المشاركة من غريب. لو ده منشور، الردود عليه هتختفي كمان.',
            ),
            context.tr('حذف'),
          );
          if (context.mounted && yes) {
            await _act(context, ref, 'withdraw', {'post': e.id});
          }
        } else if (value == 'block') {
          await _blockLive(context, ref, e.authorId);
        } else if (value == 'report') {
          await _reportLive(context, ref, e);
        }
      }

      return PopupMenuButton<String>(
        key: ValueKey('live-menu-$entryId'),
        enabled: !s.busy,
        icon: Icon(Icons.more_horiz_rounded, color: c.onSurfaceVariant),
        onSelected: choose,
        itemBuilder: items,
      );
    }

    Widget openButton({required bool compact}) => compact
        ? IconButton(
            key: ValueKey('live-open-$entryId'),
            onPressed: open,
            tooltip: discussion,
            icon: Badge.count(
              count: count,
              isLabelVisible: count != 0,
              backgroundColor: c.primaryContainer,
              textColor: c.onPrimaryContainer,
              child: const Icon(Icons.forum_outlined, size: 20),
            ),
          )
        : TextButton.icon(
            key: ValueKey('live-open-$entryId'),
            onPressed: open,
            style: enhanced
                ? TextButton.styleFrom(
                    foregroundColor: c.onSurfaceVariant,
                    minimumSize: const Size(48, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  )
                : null,
            icon: const Icon(Icons.forum_outlined, size: 20),
            label: Text(discussion),
          );
    Widget replyButton({required bool compact}) => compact
        ? IconButton(
            key: ValueKey('live-reply-$entryId'),
            onPressed: reply,
            tooltip: context.tr('ردّ'),
            icon: const Icon(Icons.reply_rounded, size: 22),
          )
        : TextButton.icon(
            key: ValueKey('live-reply-$entryId'),
            onPressed: reply,
            label: Text(context.tr('ردّ')),
            icon: const Icon(Icons.reply_rounded, size: 21),
          );

    // One row: read, react, keep, more. A home card already ends with its own
    // reply box, so it doesn't repeat the reply button.
    Widget simpleRow(_Slots81 slots) {
      final feed = context.findAncestorWidgetOfExactType<_FeedEntry>();
      final boxed =
          !inThread &&
          e.parent == null &&
          feed != null &&
          feed.item.id == e.id &&
          feed.query.isEmpty;
      final opening = inThread ? null : discussion;
      final replying = boxed ? null : context.tr('ردّ');
      final feeling = self
          ? null
          : effect == null
          ? context.tr('تفاعل')
          : _shortImpact81(context, effect);
      // Saving and the menu holding «إبلاغ» stay on this line. On a small
      // screen the words give way first: the reaction's, then the thread's.
      return LayoutBuilder(
        builder: (context, box) {
          double text(String? words) => _labelWidth81(context, words);
          // Each action's picture and edges; saving and the menu are 48 each.
          final open = opening == null ? 0.0 : 44 + text(opening);
          final answer = replying == null ? 0.0 : 57 + text(replying);
          final react = feeling == null
              ? 0.0
              : (effect == null ? 44 : 50) + text(feeling);
          final rest = 96 + answer;
          final bareReact = box.maxWidth < rest + open + react;
          final bareOpen =
              bareReact &&
              box.maxWidth < rest + open + (feeling == null ? 0 : 48);
          return Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              if (!inThread) openButton(compact: bareOpen),
              if (!boxed) replyButton(compact: false),
              if (!self)
                _ReactTrigger81(
                  id: entryId,
                  selected: effect,
                  bare: bareReact,
                  open: strip ? slots.reacting : null,
                  onPressed: s.busy
                      ? null
                      : strip
                      ? slots.react
                      : () => impact(),
                  onLongPress: fast ? openQuick : null,
                ),
              // An open question is addressed to this reader, so it stays here.
              if (strip && follow != null && !follow.asking)
                _AskButton71(
                  turn: follow,
                  target: e,
                  viewer: viewer,
                  hidden: hidden,
                  open: fast ? slots.ask : null,
                ),
              save,
              overflow(
                simpleMenu,
                openPart: strip && fast ? slots.part : null,
                openAsk: strip && fast && follow != null && follow.asking
                    ? slots.ask
                    : null,
              ),
            ],
          );
        },
      );
    }

    Widget oldRow() => LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        // Keep the touch targets stable as text grows. A thread already
        // has the discussion open, leaving more room for the reply label.
        final controls = (inThread ? 3 : 4) * 48.0;
        final extra = canLink ? 48.0 : 0.0;
        final reactionSpace = effect == null
            ? 37 + 36 * scale
            : 45 + 144 * scale;
        final separate =
            !self && box.maxWidth < controls + reactionSpace + extra;
        final showLabel =
            box.maxWidth >=
            controls + reactionSpace + (inThread ? 220 : 285) * scale;
        final compact =
            box.maxWidth <
            controls +
                (separate ? 0 : extra) +
                (inThread ? 34 : 89) * scale +
                (separate || self ? 0 : reactionSpace);
        // Keep the shortcut in an existing row only when there's room
        // for a full touch target. Both actions stay in the overflow menu.
        final labels =
            (compact ? 0 : (inThread ? 45 : 125) * scale) +
            (canLink && showLabel ? 158 * scale : 0);
        final inlineAsk =
            canDiscuss &&
            box.maxWidth >=
                reactionSpace + extra + 48 + (separate ? 0 : controls + labels);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (separate)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  react(),
                  if (inlineAsk) ask,
                  if (canLink)
                    linkAction(
                      box.maxWidth >=
                          reactionSpace + (inlineAsk ? 48 : 0) + 155 * scale,
                    ),
                ],
              ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                if (!inThread) openButton(compact: compact),
                replyButton(compact: compact),
                if (inlineAsk && !separate) ask,
                if (!self && !separate) react(),
                if (canLink && !separate) linkAction(showLabel),
                save,
                overflow((ctx) => oldMenu(ctx, canLink && !showLabel)),
              ],
            ),
          ],
        );
      },
    );

    Widget controls70(_Slots81 slots) {
      final editor = slots.editor;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (enhanced) simpleRow(slots) else oldRow(),
          if (self && follow != null && inThread)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: ValueKey('status71-$entryId'),
                onPressed: s.busy
                    ? null
                    : () {
                        final current = ref.read(liveProvider).board;
                        if (current == null ||
                            !follow.current(current, e, viewer)) {
                          return;
                        }
                        _jump71(
                          context,
                          follow.answer ?? follow.source,
                          hidden,
                          viewer,
                        );
                      },
                icon: Icon(
                  follow.answer == null
                      ? Icons.format_quote_rounded
                      : Icons.forum_outlined,
                  size: 19,
                ),
                label: Text(
                  follow.answer == null
                      ? context.tr('ارجع لأصل السؤال')
                      : context.tr('شوف الإجابة'),
                ),
              ),
            ),
          if (strip && slots.reacting && editor is! _Inline68)
            _Reactions70(
              entry: e,
              viewer: viewer,
              selected: effect,
              close: slots.react,
              more: () {
                slots.react?.call();
                impact();
              },
              onWrite:
                  effect != null &&
                      _canWriteEffect(board, e) &&
                      _effectIndex(board).mine[e.id] == null
                  ? () => publicNote()
                  : null,
            ),
          if (strip &&
              !slots.reacting &&
              editor == null &&
              effect != null &&
              _canWriteEffect(board, e) &&
              _effectIndex(board).mine[e.id] == null)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  context.tr('إيه اللي فرّق معاك؟'),
                  style: TextStyle(color: c.onSurfaceVariant, fontSize: 14),
                ),
                TextButton(
                  key: ValueKey('impact-explain92-$entryId'),
                  onPressed: s.busy || s.offline ? null : () => publicNote(),
                  child: Text(context.tr('اكتب ردّ للكل')),
                ),
              ],
            ),
          if (editor != null) editor,
          if (chat != null && chat.note != null)
            _HeardLinks(row: chat, entry: e, hidden: hidden, busy: s.busy),
          if (group != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: ValueKey('voice-see-$entryId'),
                onPressed: () => _openVoice(context, group, hidden, show: true),
                icon: const SizedBox(
                  width: 36,
                  height: 30,
                  child: CharacterScene.invite(),
                ),
                label: Text(
                  e.isVoice && group.replies.length > 1
                      ? context.tr('شوف باقي الردود على نفس الموقف')
                      : context.tr('نفس الموقف'),
                ),
              ),
            ),
          if (canGround && groundMode == Ground.follow)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonal(
                key: ValueKey('ground-return-$entryId'),
                onPressed: s.busy ? null : writeGround,
                child: Text(Ground.follow.label),
              ),
            ),
          if (answerCare)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonal(
                key: ValueKey('care-return-$entryId'),
                onPressed: s.busy ? null : () => careAction('careUpdate'),
                child: Text(CheckIn.update.label),
              ),
            ),
          if (care && s.later.contains(entryId))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: ValueKey('care-planned-$entryId'),
                onPressed: () =>
                    _careHub(context, hidden, scope: _CareScope.later),
                icon: const Icon(Icons.schedule_outlined, size: 18),
                label: Text(context.tr('أسأل بعدين')),
              ),
            ),
          if (canAnswer) _UnderstandingActions(e, hidden, s.busy),
          if (moves != null) _MoveControls(moves, hidden),
          if (_canPractice(board, e))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: ValueKey('live-practice-write-$entryId'),
                onPressed: s.busy
                    ? null
                    : () => _writePractice(context, e, hidden: hidden),
                child: Text(context.tr('جرّبتها؟ احكي اللي حصل')),
              ),
            ),
          if (inThread && canPin && (!enhanced || pinned) || updates)
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (inThread && canPin && (!enhanced || pinned))
                  TextButton.icon(
                    key: ValueKey('pin69-$entryId'),
                    onPressed: s.busy || s.offline
                        ? null
                        : () => _chooseReply69(context, ref, e),
                    icon: Icon(
                      pinned ? Icons.push_pin : Icons.push_pin_outlined,
                      size: 18,
                    ),
                    label: Text(
                      pinned
                          ? context.tr('إلغاء التثبيت')
                          : context.tr('تثبيت ردّ ساعدني'),
                    ),
                  ),
                if (updates)
                  FilledButton.tonal(
                    key: ValueKey('live-update-$entryId'),
                    onPressed: s.busy
                        ? null
                        : () => _composeLive(
                            context,
                            parent: rootId,
                            replyTo: e.parent == null ? null : e.id,
                            outcome: true,
                          ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    child: Text(
                      e.parent == null
                          ? context.tr('احكي اللي حصل بعد كده')
                          : context.tr('اربط ردّه بتحديثك'),
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
        ],
      );
    }

    if (!strip) return controls70(_noSlots81);
    return _Portion70(
      key: ValueKey((
        viewer,
        _readTurn(root),
        root.intent,
        _readTurn(e),
        e.intent,
        e.passage,
      )),
      root: root,
      target: e,
      hidden: hidden,
      follow: follow,
      builder: controls70,
    );
  }
}
