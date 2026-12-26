part of 'network.dart';

/// Reactions and replies have different audiences. Only the strip submits a
/// private impact. A passage is always reviewed as a public reply first.
class _Reactions70 extends ConsumerStatefulWidget {
  const _Reactions70({
    required this.entry,
    required this.close,
    required this.more,
    required this.onWrite,
    required this.selected,
    required this.viewer,
  });

  final Entry entry;
  final VoidCallback? close, more;
  final VoidCallback? onWrite;
  final ImpactKind? selected;
  final String viewer;

  @override
  ConsumerState<_Reactions70> createState() => _StripState92();
}

class _StripState92 extends ConsumerState<_Reactions70> {
  Entry get entry => widget.entry;
  ImpactKind? get selected => widget.selected;
  String get viewer => widget.viewer;
  VoidCallback? get close => widget.close;
  VoidCallback? get more => widget.more;
  VoidCallback? get onWrite => widget.onWrite;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Scroll only when clipped. Keep the triggering comment in view.
      final scroll = Scrollable.maybeOf(context);
      final box = context.findRenderObject();
      final viewport = scroll?.context.findRenderObject();
      if (box is! RenderBox ||
          viewport is! RenderBox ||
          !box.hasSize ||
          !viewport.hasSize) {
        return;
      }
      final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      if (top < 0 || top + box.size.height > viewport.size.height) {
        unawaited(
          Scrollable.ensureVisible(
            context,
            alignment: .70,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 210),
            curve: Curves.easeOut,
          ),
        );
      }
    });
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    ImpactKind kind,
  ) async {
    if (!canOpenPage(context) || !_readCommunity72(ref)) return;
    final state = ref.read(liveProvider);
    final board = state.board;
    final target = entry.parent == null
        ? ContentRef.post(entry.id)
        : ContentRef.reply(entry.id);
    if (!state.signedIn ||
        board == null ||
        state.me?.id != viewer ||
        entry.authorId == viewer ||
        state.busy ||
        state.offline ||
        !_circleAnchorMatches(board, entry) ||
        board.myImpacts[target.key] != selected) {
      return;
    }
    final clear = selected == kind;
    final done = await _act(
      context,
      ref,
      'impact',
      {'post': entry.id, 'kind': clear ? null : kind.name},
      success: clear ? context.tr('اتشال تفاعلك.') : context.tr('تفاعلك وصل.'),
    );
    // The button shows the selection. Writing a public reply stays optional.
    if (done && context.mounted) close?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ready = ref.watch(liveProvider.select((s) => !s.busy && !s.offline));
    return Column(
      key: ValueKey('private70-${entry.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 14,
              color: c.onSurfaceVariant,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                context.tr('لقبك للكاتب فقط'),
                style: TextStyle(
                  color: c.onSurfaceVariant,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
            TextButton(
              key: ValueKey('react-more81-${entry.id}'),
              onPressed: ready ? more : null,
              child: Text(context.tr('عرض المزيد')),
            ),
          ],
        ),
        _ExpressionRow79(
          entry: entry.id,
          selected: selected,
          choose: ready ? (kind) => _toggle(context, ref, kind) : null,
        ),
        if (selected != null)
          _ReactionNext79(
            key: ValueKey((viewer, _origin78(entry), selected)),
            entry: entry,
            viewer: viewer,
            onWrite: ready ? onWrite : null,
          ),
        const SizedBox(height: 5),
      ],
    );
  }
}

/// Binding is keyed by the concrete viewer and both turns. A refresh never
/// reuses the draft against another reply during a sort or a persona change.
class _Portion70 extends ConsumerStatefulWidget {
  const _Portion70({
    required super.key,
    required this.root,
    required this.target,
    required this.hidden,
    required this.builder,
    required this.follow,
  });
  final Entry root, target;
  final bool hidden;
  final _Follow71? follow;
  final Widget Function(_Slots81 slots) builder;
  @override
  ConsumerState<_Portion70> createState() => _Portion70State();
}

class _Portion70State extends ConsumerState<_Portion70> {
  bool _writing = false, _reacting = false;
  String? _published;
  _Follow71? _follow;
  void _open({_Follow71? follow}) {
    if (_writing || !canOpenPage(context) || !_readCommunity72(ref)) {
      return;
    }
    final state = ref.read(liveProvider);
    final b = state.board;
    if (b == null ||
        state.busy ||
        state.offline ||
        !_circleAnchorMatches(b, widget.root) ||
        !_circleAnchorMatches(b, widget.target) ||
        follow != null &&
            (b.me == null || !follow.current(b, widget.target, b.me!.id)) ||
        !_canPassage(b, widget.target)) {
      return;
    }
    setState(() {
      _published = null;
      _follow = follow;
      _writing = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = ref.watch(liveProvider.select((s) => s.board));
    final sent = b?.entries[_published];
    Widget? editor;
    if (_writing) {
      editor = _Inline68(
        root: widget.root,
        turn: widget.target,
        hidden: widget.hidden,
        partTarget: _follow == null ? widget.target : null,
        follow: _follow,
        onFinish: (id) {
          if (!mounted) return;
          setState(() {
            _published = id;
            _writing = false;
          });
        },
      );
    } else if (b != null &&
        sent != null &&
        sent.authorId == b.me?.id &&
        (_follow == null
                ? _passageIndex(b)[sent.id]?.source.id
                : _recentIndex(b)[sent.id]?.prompt.id) ==
            widget.target.id &&
        _circleIndex(b).visible(sent.id)) {
      editor = TextButton.icon(
        key: ValueKey(
          _follow == null
              ? 'portion-sent70-${widget.target.id}'
              : 'follow-sent71-${widget.target.id}',
        ),
        icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
        label: Text(context.tr('شوف ردّك في النقاش')),
        onPressed: () {
          final latest = ref.read(liveProvider).board;
          if (latest == null ||
              latest.me?.id != b.me?.id ||
              !_circleAnchorMatches(latest, sent) ||
              (_follow == null
                      ? _passageIndex(latest)[sent.id]?.source.id
                      : _recentIndex(latest)[sent.id]?.prompt.id) !=
                  widget.target.id) {
            return;
          }
          final reader = context.findAncestorStateOfType<_LiveThreadState>();
          if (reader != null) {
            reader._move(sent.id);
          } else {
            _thread(context, sent.id, hidden: widget.hidden);
          }
        },
      );
    }
    return widget.builder((
      part: _writing ? null : _open,
      editor: editor,
      ask: _writing || widget.follow == null
          ? null
          : () => _open(follow: widget.follow),
      reacting: _reacting,
      react: () => setState(() => _reacting = !_reacting),
    ));
  }
}

/// Shows only the selected sentence during review. The complete source and
/// its speaker stay on the original card; the quote opens that exact turn.
class _SourceLines70 extends StatelessWidget {
  const _SourceLines70({
    required this.source,
    required this.hidden,
    required this.selected,
    required this.choosing,
    required this.preview,
    required this.onChange,
  });
  final Entry source;
  final bool hidden, choosing, preview;
  final int? selected;
  final ValueChanged<int?>? onChange;

  @override
  Widget build(BuildContext context) {
    final lines = splitPassages(source.body);
    final c = Theme.of(context).colorScheme;
    final text = TextStyle(fontSize: 15, height: 1.65, color: c.onSurface);
    if (choosing) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('اختار الجملة اللي بتردّ عليها'),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: c.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          for (int i = 0; i < lines.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Semantics(
                selected: selected == i,
                button: true,
                child: Material(
                  shape: RoundedRectangleBorder(
                    side: BorderSide(
                      color: selected == i ? c.primary : c.outlineVariant,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  color: selected == i ? c.primaryContainer : c.surface,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('pick70-${source.id}-$i'),
                    onTap: onChange == null ? null : () => onChange!(i),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 50),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected == i
                                  ? Icons.check_circle_rounded
                                  : Icons.format_quote_rounded,
                              size: 20,
                              color: c.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                lines[i],
                                style: text,
                                textDirection: contentDirection(lines[i], null),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 15,
                              color: c.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }
    final snippet = lines[selected!];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(width: 3, color: c.primary),
            ),
            color: c.surface,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      key: ValueKey('person70-${source.id}'),
                      onPressed: onChange == null
                          ? null
                          : () => _profile(
                              context,
                              source.authorId,
                              revealed: !hidden,
                              fromEntry: source,
                            ),
                      icon: const Icon(Icons.format_quote_rounded, size: 20),
                      label: Text(
                        source.parent == null
                            ? context.tr('صاحب الموقف')
                            : context.tr('صاحب الردّ'),
                      ),
                    ),
                    if (!preview && lines.length > 1)
                      TextButton(
                        key: ValueKey('change70-${source.id}'),
                        onPressed: onChange == null
                            ? null
                            : () => onChange!(null),
                        child: Text(context.tr('غيّر الجملة')),
                      ),
                  ],
                ),
                Text(
                  snippet,
                  key: ValueKey('part70-${source.id}'),
                  textDirection: contentDirection(snippet, null),
                  style: text,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}
