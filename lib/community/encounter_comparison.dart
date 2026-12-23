part of 'encounter_reader.dart';

typedef _PairChoice = ({_Cursor peer, _Cursor choice});
typedef _PinnedPair = ({_Cursor first, _Cursor second, String prompt});

/// Two voices, one prompt. Pin the identities of the replies, never their
/// text. Don't silently substitute a different speaker after a block.
class _Comparison extends ConsumerStatefulWidget {
  const _Comparison({
    required this.access,
    required this.source,
    required this.prompt,
    required this.alternatives,
  });
  final _EntryPoint access;
  final _Cursor source;
  final String prompt;
  final List<_Cursor> alternatives;

  @override
  ConsumerState<_Comparison> createState() => _ComparisonState();
}

class _ComparisonState extends ConsumerState<_Comparison> {
  int index = 0;
  bool revoked = false;
  _PinnedPair? pinned;

  void back() {
    if (pinned == null || revoked) {
      closePage<_PairChoice>(context);
    } else {
      setState(() => pinned = null);
    }
  }

  _Cursor get other => widget.alternatives[index];

  (Encounter, Encounter)? resolve(CommunityRepository repo, Community? board) {
    if (revoked) return null;
    if (board != null &&
        widget.access.allows(repo, board, widget.source.person)) {
      final focus = encountersFor(board, widget.source.person)
          .where(
            (e) =>
                widget.source.matches(e.response) &&
                widget.prompt == e.prompt.id,
          )
          .firstOrNull;
      if (focus != null) {
        final peer = parallelEncounters(
          board,
          focus,
        ).where((p) => other.matches(p.response)).firstOrNull;
        if (peer != null) {
          final keep = pinned;
          if (keep == null) return (focus, peer);
          final pair = nextSharedSituation(board, focus, peer);
          if (pair != null &&
              keep.prompt == pair.$1.prompt.id &&
              keep.first.matches(pair.$1.response) &&
              keep.second.matches(pair.$2.response)) {
            return pair;
          }
        }
      }
    }
    revoked = true;
    return null;
  }

  bool active(_Cursor current, _PinnedPair? scene) {
    if (!mounted ||
        current != other ||
        scene != pinned ||
        !canOpenPage(context)) {
      return false;
    }
    return resolve(
          ref.read(repositoryProvider),
          ref.read(communityProvider).asData?.value,
        ) !=
        null;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      communityProvider,
      (_, next) => resolve(ref.read(repositoryProvider), next.asData?.value),
    );
    ref.listen(
      repositoryProvider,
      (_, next) => resolve(next, ref.read(communityProvider).asData?.value),
    );
    final repo = ref.watch(repositoryProvider);
    final board = ref.watch(communityProvider).asData?.value;
    final pair = resolve(repo, board);
    return PopScope<_PairChoice>(
      canPop: pinned == null || revoked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && pinned != null && !revoked) back();
      },
      child: Scaffold(
        key: const ValueKey('comparison-page'),
        appBar: AppBar(
          leading: IconButton(
            key: const ValueKey('comparison-back'),
            tooltip: context.tr('رجوع'),
            onPressed: back,
            icon: const BackButtonIcon(),
          ),
          title: Text(
            pinned == null
                ? context.tr('نفس الموقف، ردّين')
                : context.tr('الموقف التاني'),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
        ),
        body: SafeArea(
          child: pair == null || board == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      context.tr('المشاركات دي مبقتش متاحة.'),
                      key: const ValueKey('comparison-unavailable'),
                    ),
                  ),
                )
              : _content(board, pair.$1, pair.$2),
        ),
      ),
    );
  }

  Widget _content(Community board, Encounter focus, Encounter alternative) {
    final current = other;
    final scene = pinned;
    final shared = scene == null
        ? nextSharedSituation(board, focus, alternative)
        : null;
    void choose(Entry entry) {
      if (active(current, scene)) {
        closePage<_PairChoice>(context, (
          peer: current,
          choice: _Cursor(entry),
        ));
      }
    }

    final media = MediaQuery.of(context);
    final wide = media.size.width >= 860 && media.textScaler.scale(16) < 23;
    final topic = topics[focus.root.topic]!;
    final first = _VoiceCard(
      position: 1,
      exchange: focus,
      board: board,
      onSelect: () => choose(focus.response),
    );
    final second = _VoiceCard(
      key: ValueKey(current.reply),
      position: 2,
      exchange: alternative,
      board: board,
      onSelect: () => choose(alternative.response),
    );
    final candidates = widget.alternatives;
    final live = parallelEncounters(
      board,
      focus,
    ).map((e) => e.response.id).toSet();
    final next = Iterable<int>.generate(
      candidates.length - 1,
      (i) => (i + 1 + index) % candidates.length,
    ).where((i) => live.contains(candidates[i].reply)).firstOrNull;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 1000 : 660),
        child: SingleChildScrollView(
          key: PageStorageKey(('comparison', focus.root.id, focus.prompt.id)),
          primary: false,
          padding: EdgeInsets.fromLTRB(
            wide ? 24 : 14,
            wide ? 28 : 16,
            wide ? 24 : 14,
            32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ContextCard(
                key: const ValueKey('comparison-prompt'),
                entry: focus.prompt,
                title: focus.replyTo == null
                    ? context.tr('سياق النقاش')
                    : context.tr('التعليق الأصلي'),
                meta: topic.label,
                icon: topic.icon,
                intent: focus.replyTo == null ? focus.root.intent?.label : null,
              ),
              const SizedBox(height: 14),
              Text(
                scene == null
                    ? context.tr('إيه اللي لفت نظرك في طريقة كل واحد؟')
                    : context.tr(
                        'الترتيب ثابت. إيه اللي اتكرر في طريقة كل واحد؟',
                      ),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  height: 1.65,
                ),
              ),
              const SizedBox(height: 12),
              if (wide)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: first),
                      const SizedBox(width: 16),
                      Expanded(child: second),
                    ],
                  ),
                )
              else ...[
                first,
                const SizedBox(height: 12),
                second,
              ],
              if (shared != null) ...[
                const SizedBox(height: 12),
                FilledButton.tonal(
                  key: const ValueKey('comparison-shared'),
                  onPressed: () {
                    if (!active(current, scene)) return;
                    final live = ref.read(communityProvider).asData?.value;
                    if (live == null) return;
                    final pair = nextSharedSituation(live, focus, alternative);
                    final keep = (
                      first: _Cursor(shared.$1.response),
                      second: _Cursor(shared.$2.response),
                      prompt: shared.$1.prompt.id,
                    );
                    if (pair == null ||
                        keep.prompt != pair.$1.prompt.id ||
                        !keep.first.matches(pair.$1.response) ||
                        !keep.second.matches(pair.$2.response)) {
                      return;
                    }
                    setState(() => pinned = keep);
                  },
                  child: Text(
                    context.tr('نفس الشخصين في موقف تاني'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              if (scene == null && next != null) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: OutlinedButton.icon(
                    key: const ValueKey('comparison-next'),
                    onPressed: () {
                      if (active(current, scene)) setState(() => index = next);
                    },
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: Text(context.tr('غيّر الردّ التاني')),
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

class _VoiceCard extends StatelessWidget {
  const _VoiceCard({
    super.key,
    required this.position,
    required this.exchange,
    required this.board,
    required this.onSelect,
  });
  final Encounter exchange;
  final Community board;
  final int position;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final label = position == 1
        ? context.tr('الردّ الأول')
        : context.tr('الردّ التاني');
    return Material(
      color: c.primaryContainer,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.format_quote_rounded,
                      color: c.onPrimaryContainer,
                      size: 21,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: c.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                ReadingBody(
                  entry: exchange.response,
                  compact: true,
                  builder: (body, _) => Text(
                    body,
                    key: ValueKey('comparison-body-$position'),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      height: 1.65,
                      color: c.onPrimaryContainer,
                    ),
                  ),
                ),
                if (exchange.followUp case final follow?)
                  _AfterReply(
                    key: ValueKey((
                      exchange.response.id,
                      follow.id,
                      follow.created,
                    )),
                    position: position,
                    board: board,
                    exchange: exchange,
                    follow: follow,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              hint: label,
              child: TextButton.icon(
                key: ValueKey('comparison-pick-$position'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  foregroundColor: c.onPrimaryContainer,
                ),
                onPressed: onSelect,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                iconAlignment: IconAlignment.end,
                label: Text(context.tr('شوف مواقف الشخص ده')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Show only a direct exchange on this branch. A new prompt, a different
/// peer or a lost link disposes the disclosure state. No message is cached.
class _AfterReply extends StatefulWidget {
  const _AfterReply({
    required super.key,
    required this.position,
    required this.board,
    required this.exchange,
    required this.follow,
  });
  final int position;
  final Community board;
  final Encounter exchange;
  final Entry follow;

  @override
  State<_AfterReply> createState() => _AfterReplyState();
}

class _AfterReplyState extends State<_AfterReply> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onPrimaryContainer;
    final next = expanded
        ? conversationTail(widget.board, widget.exchange).firstOrNull
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Semantics(
          expanded: expanded,
          child: TextButton(
            key: ValueKey('comparison-after-${widget.position}'),
            onPressed: () {
              if (mounted && canOpenPage(context)) {
                setState(() => expanded = !expanded);
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: color,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              minimumSize: const Size(48, 48),
            ),
            child: Row(
              children: [
                Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    expanded
                        ? context.tr('اخفي باقي الحوار')
                        : context.tr('شوف اللي حصل بعد الردّ'),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (expanded) ...[
          Semantics(
            liveRegion: true,
            child: _ContextCard(
              entry: widget.follow,
              title: context.tr('تعقيب من الطرف التاني'),
              icon: Icons.forum_outlined,
            ),
          ),
          if (next != null) ...[
            const SizedBox(height: 12),
            Text(
              context.tr('ردّ نفس الشخص'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            ReadingBody(
              entry: next,
              compact: true,
              builder: (text, _) => Text(
                text,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.65,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}
