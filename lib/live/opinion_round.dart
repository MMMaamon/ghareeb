part of 'network.dart';

/// A round starts at the exact contribution, which may itself be a reply.
/// Losing a nested target must never redirect the invitation to its host.
Future<void> _openOpinion(
  BuildContext context,
  Entry source,
  bool hidden,
) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final board = scope.read(liveProvider).board;
  final viewer = board?.me?.id;
  if (viewer == null ||
      board == null ||
      !_scopeCommunity72(scope) ||
      !_circleAnchorMatches(board, source)) {
    return;
  }
  await pushPage<void>(
    context,
    (_) => _OpinionRound(
      viewer: viewer,
      anchor: source,
      hidden: hidden,
      parent: _opinionIndex(board).targetFor(source.id),
    ),
    private: true,
  );
}

class _OpinionRound extends ConsumerStatefulWidget {
  const _OpinionRound({
    required this.viewer,
    required this.anchor,
    required this.hidden,
    required this.parent,
  });
  final String viewer;
  final Entry anchor;
  final Entry? parent;
  final bool hidden;

  @override
  ConsumerState<_OpinionRound> createState() => _OpinionRoundState();
}

class _OpinionRoundState extends ConsumerState<_OpinionRound> {
  late bool hidden = widget.hidden;
  // Numbers are local to this reading session. A writer who replies again
  // keeps the same label even when the chronological order changes.
  final _speakers = <String, int>{};

  bool _available(Community board) {
    if (board.me?.id != widget.viewer ||
        !_circleAnchorMatches(board, widget.anchor)) {
      return false;
    }
    final parent = widget.parent;
    if (parent == null) return widget.anchor.parent == null;
    return _circleAnchorMatches(board, parent) &&
        _opinionIndex(board).targetFor(widget.anchor.id)?.id == parent.id;
  }

  Future<void> _respond({required bool invite}) async {
    if (!canOpenPage(context) || !_readCommunity72(ref)) return;
    final state = ref.read(liveProvider);
    final board = state.board;
    if (board == null || !_available(board) || state.busy || state.offline) {
      return;
    }
    final source = board.entries[widget.anchor.id]!;
    if (!_opinionIndex(board).canInvite(source.id)) return;
    if (invite) {
      if (_canOfferOpinion(state, source)) {
        await _inviteOpinion(context, source, hidden);
      }
    } else if (_canDiscussWith(board, source)) {
      await _composeLive(
        context,
        parent: source.parent ?? source.id,
        replyTo: source.parent == null ? null : source.id,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final board = state.board;
    final title = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(context.tr('أكتر من رأي'), maxLines: 1),
    );
    if (board == null || !_community72(ref) || !_available(board)) {
      return Scaffold(
        key: const ValueKey('opinion-round'),
        appBar: AppBar(title: title),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Text(
                context.tr('الكلام ده مبقاش متاح.'),
                key: const ValueKey('opinion-unavailable'),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    final source = board.entries[widget.anchor.id]!;
    final index = _opinionIndex(board);
    final parent = index.targetFor(source.id);
    final replies = index.responses(source.id);
    for (final item in replies) {
      if (item.authorId != widget.viewer) {
        _speakers.putIfAbsent(item.authorId, () => _speakers.length + 1);
      }
    }
    final canRespond = index.canInvite(source.id);
    final add = canRespond && _canDiscussWith(board, source);
    final invite = canRespond && _canOfferOpinion(state, source);
    final disabled = state.busy || state.offline;
    final c = Theme.of(context).colorScheme;
    final topic = topics[source.topic];
    final compact =
        MediaQuery.sizeOf(context).width < 370 ||
        MediaQuery.textScalerOf(context).scale(15) > 18;
    final inset = compact ? 10.0 : 14.0;
    final padding = EdgeInsets.fromLTRB(inset, 8, inset, 24);

    Widget speaker(Entry entry, {required bool prompt}) {
      final member = board.members[entry.authorId]!;
      final name = member.id == widget.viewer
          ? context.tr('أنت')
          : !hidden
          ? member.name
          : prompt
          ? source.parent == null
                ? context.tr('صاحب الموقف')
                : context.tr('صاحب الردّ')
          : context.tr('رأي {0}', [
              MaterialLocalizations.of(
                context,
              ).formatDecimal(_speakers[member.id]!),
            ]);
      final label = prompt
          ? context.tr('افتح النقاش كامل')
          : context.tr('افتح الردّ في النقاش');
      void open() => _thread(context, entry.id, hidden: hidden);
      return Row(
        children: [
          Expanded(
            child: InkWell(
              key: ValueKey('opinion-profile-${entry.id}'),
              onTap: () => _profile(context, member.id, revealed: !hidden),
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    if (hidden)
                      SizedBox(
                        width: 43,
                        height: 36,
                        child: prompt
                            ? const CharacterScene.listen()
                            : const CharacterScene.invite(),
                      )
                    else
                      PersonaAvatar(index: member.avatar, size: 38),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: prompt ? c.tertiary : c.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (compact || !prompt)
            IconButton(
              key: ValueKey('opinion-thread-${entry.id}'),
              onPressed: open,
              tooltip: label,
              icon: const Icon(Icons.open_in_new_rounded, size: 19),
            )
          else
            Flexible(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: ValueKey('opinion-thread-${entry.id}'),
                  onPressed: open,
                  child: Text(label, textAlign: TextAlign.center),
                ),
              ),
            ),
        ],
      );
    }

    Widget heading() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Paper(
          key: ValueKey('opinion-source-${source.id}'),
          color: Color.alphaBlend(
            c.tertiary.withValues(alpha: .055),
            c.surface,
          ),
          padding: EdgeInsets.fromLTRB(inset, 8, inset, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              speaker(source, prompt: true),
              if (topic != null)
                Text(
                  topic.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: topicInk(context, topic),
                  ),
                ),
              if (parent != null) ...[
                const SizedBox(height: 8),
                _CircleContext(parent, hidden: hidden),
              ],
              if (source.quoteId != null && source.quoteId != parent?.id)
                _SourceQuote(story: source, hidden: hidden),
              const SizedBox(height: 6),
              _CircleWords(source),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 16, 4, 10),
          child: Text(
            replies.isEmpty
                ? context.tr('لسه مفيش ردّ مباشر على الكلام ده.')
                : context.tr('آخر ردّ مباشر من كل شخص'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              height: 1.55,
              color: c.onSurface,
            ),
          ),
        ),
      ],
    );

    Widget followUp(Entry item) {
      final accent = _heardInk(context);
      return Material(
        key: ValueKey('opinion-return-${item.id}'),
        borderRadius: BorderRadius.circular(13),
        color: accent.withValues(alpha: .075),
        child: InkWell(
          key: ValueKey('opinion-thread-${item.id}'),
          onTap: () => _thread(context, item.id, hidden: hidden),
          borderRadius: BorderRadius.circular(13),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('رجع صاحب الكلام وردّ'),
                        style: TextStyle(
                          color: accent,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.open_in_new_rounded, size: 17, color: accent),
                  ],
                ),
                const SizedBox(height: 4),
                _CircleWords(item, compact: true),
              ],
            ),
          ),
        ),
      );
    }

    Widget answer(Entry entry) {
      final returned = index.returns(entry.id);
      return Padding(
        key: ValueKey('opinion-answer-${entry.id}'),
        padding: const EdgeInsets.only(bottom: 12),
        child: Paper(
          padding: EdgeInsets.fromLTRB(inset, 6, inset, 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              speaker(entry, prompt: false),
              if (entry.passage != null)
                _PassageQuote(entry, hidden: hidden, compact: true),
              const SizedBox(height: 5),
              _CircleWords(entry),
              if (_canDiscover(board, entry))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: ValueKey('opinion-more-${entry.id}'),
                    onPressed: () =>
                        _openCircle(context, hidden, anchor: entry),
                    child: Text(context.tr('شوفه في موقف تاني')),
                  ),
                ),
              if (returned != null) ...[
                const SizedBox(height: 6),
                followUp(returned),
              ],
              const SizedBox(height: 8),
              Divider(height: 1, color: c.outlineVariant),
              _EntryActions(
                entryId: entry.id,
                hidden: hidden,
                inThread: true,
                includeOpinionLink: false,
                includeVoiceLink: false,
                includeHeardLink: false,
              ),
            ],
          ),
        ),
      );
    }

    Widget dock() => Material(
      color: c.surface,
      child: SafeArea(
        top: false,
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: inset, vertical: 9),
              child: Row(
                children: [
                  if (add)
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey('opinion-add'),
                        onPressed: disabled
                            ? null
                            : () => _respond(invite: false),
                        child: Text(
                          context.tr('قول رأيك'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  if (add && invite) const SizedBox(width: 10),
                  if (invite)
                    Expanded(
                      child: FilledButton.tonal(
                        key: const ValueKey('opinion-invite'),
                        onPressed: disabled
                            ? null
                            : () => _respond(invite: true),
                        child: Text(
                          context.tr('عايز رأيك'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      key: const ValueKey('opinion-round'),
      appBar: AppBar(
        title: title,
        titleSpacing: 8,
        actions: [
          if (widget.hidden)
            IconButton(
              key: const ValueKey('opinion-reveal'),
              onPressed: () => setState(() => hidden = !hidden),
              tooltip: hidden
                  ? context.tr('إظهار الألقاب')
                  : context.tr('إخفاء الألقاب'),
              icon: Icon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: replies.length <= 12
                ? SingleChildScrollView(
                    padding: padding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading(),
                        for (final entry in replies) answer(entry),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: padding,
                    itemCount: replies.length + 1,
                    itemBuilder: (_, i) =>
                        i == 0 ? heading() : answer(replies[i - 1]),
                  ),
          ),
        ),
      ),
      bottomNavigationBar: add || invite ? dock() : null,
    );
  }
}
