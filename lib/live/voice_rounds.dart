part of 'network.dart';

/// The same words in two threads are separate situations. Index by the
/// addressed turn, not the host, and only use this viewer's current board.
class _VoiceGroup {
  _VoiceGroup(this.source);
  final Entry source;
  final List<Entry> replies = [];
  final Set<String> authors = {};
}

class _VoiceIndex {
  final groups = <String, _VoiceGroup>{};
  final byReply = <String, _VoiceGroup>{};
  _VoiceGroup? forEntry(Entry item) => groups[item.id] ?? byReply[item.id];

  _VoiceIndex(Community board) {
    for (final row in _recentIndex(board).values) {
      final source = row.prompt;
      final reply = row.response;
      if (!reply.isVoice ||
          source.isVoice ||
          source.quoteUnavailable ||
          source.intent == PostIntent.listen ||
          row.root.intent == PostIntent.listen ||
          !board.members.containsKey(source.authorId) ||
          !board.members.containsKey(reply.authorId) ||
          source.id != (reply.replyTo ?? reply.parent)) {
        continue;
      }
      final group = groups.putIfAbsent(source.id, () => _VoiceGroup(source));
      if (!group.authors.add(reply.authorId)) continue;
      group.replies.add(reply);
      byReply[reply.id] = group;
    }
  }
}

final _voiceCache = Expando<_VoiceIndex>();
_VoiceIndex _voiceIndex(Community board) =>
    _voiceCache[board] ??= _VoiceIndex(board);

bool _canVoice(Community board, Entry source) =>
    !source.isVoice &&
    source.intent != PostIntent.listen &&
    board.entries[source.parent ?? source.id]?.intent != PostIntent.listen &&
    _canPassage(board, source) &&
    !(_voiceIndex(board).groups[source.id]?.authors.contains(board.me?.id) ??
        false);

void _openVoice(
  BuildContext context,
  _VoiceGroup group,
  bool hidden, {
  bool show = false,
}) {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  if (!_scopeCommunity72(scope)) return;
  final board = scope.read(liveProvider).board;
  if (board == null || board.me == null) return;
  final current = _voiceIndex(board).groups[group.source.id];
  if (current == null || _readTurn(group.source) != _readTurn(current.source)) {
    return;
  }
  pushPage<void>(
    context,
    (_) => _VoiceRound(
      source: _readTurn(current.source),
      owner: board.me!.id,
      hidden: hidden,
      show: show,
    ),
    private: true,
  );
}

class _VoiceText extends StatelessWidget {
  const _VoiceText(this.entry, {this.compact = false, this.showLabel = true});
  final Entry entry;
  final bool compact, showLabel;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget label(String title, Color ink) => Text(
      title,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: ink,
        height: 1.55,
      ),
    );
    Widget text(String body, {required bool spoken}) => Text(
      body,
      textDirection: contentDirection(body, null),
      maxLines: compact ? 3 : null,
      overflow: compact ? TextOverflow.ellipsis : null,
      style: TextStyle(
        fontSize: spoken && !compact ? 18 : 16,
        height: 1.65,
        fontWeight: spoken ? FontWeight.w600 : FontWeight.normal,
        color: spoken ? c.onSurface : c.onSurfaceVariant,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              c.primary.withValues(alpha: .065),
              c.surface,
            ),
            borderRadius: const BorderRadiusDirectional.only(
              topEnd: Radius.circular(15),
              bottomEnd: Radius.circular(15),
              topStart: Radius.circular(4),
              bottomStart: Radius.circular(15),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showLabel) label(context.tr('لو مكانك هقول'), c.primary),
                text(entry.spokenLine, spoken: true),
              ],
            ),
          ),
        ),
        const SizedBox(height: 9),
        label(context.tr('ليه اخترت كده'), c.tertiary),
        text(entry.spokenReason, spoken: false),
      ],
    );
  }
}

class _VoiceMask extends StatelessWidget {
  const _VoiceMask(this.hidden, this.onToggle);
  final bool hidden;
  final VoidCallback onToggle;
  @override
  Widget build(BuildContext context) => IconButton(
    key: const ValueKey('voice-mask'),
    tooltip: hidden ? context.tr('إظهار الألقاب') : context.tr('إخفاء الألقاب'),
    onPressed: onToggle,
    icon: Icon(
      hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
    ),
  );
}

class _VoiceRound extends ConsumerStatefulWidget {
  const _VoiceRound({
    required this.source,
    required this.owner,
    required this.hidden,
    required this.show,
  });
  final _ReadTurn source;
  final String owner;
  final bool hidden, show;
  @override
  ConsumerState<_VoiceRound> createState() => _VoiceRoundState();
}

class _VoiceRoundState extends ConsumerState<_VoiceRound> {
  late bool hidden = widget.hidden;
  late bool revealed = widget.show;
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final board = state.board;
    final group =
        board == null || state.me?.id != widget.owner || !_community72(ref)
        ? null
        : _voiceIndex(board).groups[widget.source.id];
    if (board == null ||
        group == null ||
        _readTurn(group.source) != widget.source) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.tr('الموقف ده مش متاح دلوقتي.'))),
      );
    }
    final source = group.source;
    final canAdd = _canVoice(board, source);
    final show = revealed || !canAdd;
    final c = Theme.of(context).colorScheme;
    final entries = group.replies;
    Widget answer(int i) {
      final item = entries[i];
      final author = board.members[item.authorId]!;
      final n = MaterialLocalizations.of(context).formatDecimal(i + 1);
      final name = item.authorId == widget.owner
          ? context.tr('ردّي')
          : hidden
          ? context.tr('مشارك {0}', [n])
          : author.name;
      return Paper(
        key: ValueKey('voice-answer-${item.id}'),
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey('voice-author-${item.id}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => _profile(context, author.id, revealed: !hidden),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 50),
                  child: Row(
                    children: [
                      if (hidden)
                        const SizedBox(
                          width: 46,
                          height: 36,
                          child: CharacterScene.listen(),
                        )
                      else
                        PersonaAvatar(index: author.avatar, size: 36),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.5,
                            fontWeight: FontWeight.bold,
                            color: c.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _age(context, item.created),
                        style: TextStyle(
                          fontSize: 13,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            Material(
              color: Colors.transparent,
              child: Semantics(
                button: true,
                hint: context.tr('افتح النقاش'),
                child: InkWell(
                  key: ValueKey('voice-discuss-${item.id}'),
                  onTap: () => _thread(context, item.id, hidden: hidden),
                  child: _VoiceText(item, showLabel: false),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _EntryActions(
              entryId: item.id,
              inThread: true,
              hidden: hidden,
              includeVoiceLink: false,
            ),
          ],
        ),
      );
    }

    Widget lead() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SituationCard(
          source: source,
          opening: false,
          onTap: () => _thread(context, source.id, hidden: hidden),
        ),
        if (canAdd) ...[
          const SizedBox(height: 14),
          if (!show) ...[
            Text(
              context.tr('اكتب ردّك الأول أو شوف الناس قالت إيه.'),
              style: TextStyle(
                height: 1.55,
                fontSize: 16,
                color: c.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                key: const ValueKey('voice-add'),
                onPressed: state.busy
                    ? null
                    : () => _writeVoice(context, source),
                icon: const Icon(Icons.edit_outlined, size: 19),
                label: Text(context.tr('جرّب تردّ بطريقتك')),
              ),
              if (!show)
                OutlinedButton(
                  key: const ValueKey('voice-show'),
                  onPressed: () => setState(() => revealed = true),
                  child: Text(context.tr('شوف الناس قالت إيه')),
                ),
            ],
          ),
        ],
        if (show)
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 12),
            child: Text(
              context.tr('كل واحد قالها بطريقته'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                height: 1.5,
              ),
            ),
          ),
      ],
    );

    return Scaffold(
      key: const ValueKey('voice-round'),
      appBar: AppBar(
        title: Text(context.tr('نفس الموقف')),
        actions: [
          if (widget.hidden)
            _VoiceMask(hidden, () => setState(() => hidden = !hidden)),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: show && entries.length > 1 ? 1024 : 720,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide =
                    show &&
                    entries.length > 1 &&
                    constraints.maxWidth >= 900 &&
                    MediaQuery.textScalerOf(context).scale(16) <= 19;
                final columns = wide ? 2 : 1;
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 44),
                  itemCount: show ? 1 + (entries.length / columns).ceil() : 1,
                  itemBuilder: (context, i) {
                    if (i == 0) return lead();
                    final index = (i - 1) * columns;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: !wide
                          ? answer(index)
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: answer(index)),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: index + 1 < entries.length
                                      ? answer(index + 1)
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
