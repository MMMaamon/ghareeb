part of 'network.dart';

/// The server re-evaluates these scopes on each poll, write and account
/// change. We keep only cursors for back navigation, never copies of posts.
class _HistoryPane92 extends ConsumerStatefulWidget {
  _HistoryPane92(this.scope, this.child, {this.anchor})
    : super(key: ValueKey(scope));
  final String scope;
  final String? anchor;
  final Widget child;
  @override
  ConsumerState<_HistoryPane92> createState() => _HistoryPaneState92();
}

class _HistoryPaneState92 extends ConsumerState<_HistoryPane92> {
  LiveController? _control;
  final _back = <String, List<List<dynamic>>>{};
  bool pending = false;
  @override
  void initState() {
    super.initState();
    if (ref.read(liveProvider).history92 != null) {
      _control = ref.read(liveProvider.notifier);
      scheduleMicrotask(_read);
    }
  }

  Future<void> _read() async {
    if (!mounted || pending) return;
    final control = _control;
    if (control == null) return;
    control._archives92[this] = {
      'key': widget.scope,
      if (widget.anchor != null) 'anchor': widget.anchor,
      for (final e in _back.entries)
        if (e.value.isNotEmpty) e.key: e.value.last,
    };
    setState(() => pending = true);
    await control.refresh();
    if (mounted) setState(() => pending = false);
  }

  void page(String field, List<dynamic>? cursor) {
    if (pending || ref.read(liveProvider).busy) return;
    final trail = _back.putIfAbsent(field, () => []);
    if (cursor == null) {
      if (trail.isEmpty) return;
      trail.removeLast();
    } else {
      trail.add(cursor);
    }
    unawaited(_read());
  }

  @override
  void dispose() {
    final control = _control;
    control?._release92(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_control == null) return widget.child;
    final state = ref.watch(liveProvider);
    final page = state.history92?[widget.scope];
    if (state.me == null) return widget.child;
    if (state.offline && !pending) {
      return Material(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.tr('تعذّر عرض البيانات. حاول تاني')),
              FilledButton(
                onPressed: _read,
                child: Text(context.tr('إعادة المحاولة')),
              ),
              TextButton(
                onPressed: () => Navigator.maybePop(context),
                child: Text(context.tr('رجوع')),
              ),
            ],
          ),
        ),
      );
    }
    if (page == null) {
      return const Material(child: Center(child: CircularProgressIndicator()));
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (pending)
          const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(),
          ),
      ],
    );
  }
}

class _Pager92 extends ConsumerWidget {
  const _Pager92(this.field, {this.footer = false});
  final String field;
  final bool footer;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pane = context.findAncestorStateOfType<_HistoryPaneState92>();
    if (pane == null || pane._control == null) return const SizedBox.shrink();
    final state = ref.watch(liveProvider);
    final page = state.history92?[pane.widget.scope] as Json?;
    final before = pane._back[field]?.isNotEmpty ?? false;
    final cursor = (page?[field] as Json?)?['next'] as List?;
    if (!before && cursor == null) return const SizedBox.shrink();
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: [
        if (before)
          TextButton.icon(
            key: ValueKey(footer ? 'footer-newer92' : 'history-newer92'),
            onPressed: state.busy ? null : () => pane.page(field, null),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: Text(context.tr('صفحة أحدث')),
          ),
        if (cursor != null)
          TextButton.icon(
            key: ValueKey(footer ? 'footer-older92' : 'history-older92'),
            onPressed: state.busy ? null : () => pane.page(field, cursor),
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: Text(context.tr('صفحة أقدم')),
          ),
      ],
    );
  }
}

class _IntroNotice92 extends StatelessWidget {
  const _IntroNotice92();
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('intro-privacy92'),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: c.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        context.tr(
          'غريب بيحفظ رسالة التعارف والردّ عليها. التشفير من طرف لطرف بيبدأ بعدهم.',
        ),
        style: TextStyle(
          color: c.onSecondaryContainer,
          fontSize: 14,
          height: 1.6,
        ),
      ),
    );
  }
}

typedef _Moment92 = ({Entry start, Entry response, Entry? again});

/// Only the public, directly addressed turns currently visible to this reader.
/// No labels derived from tone, popularity, private chat or a person's alias.
List<_Moment92> _moments92(Community board, String person) {
  final examples = <_Moment92>[];
  final roots = <String>{};
  final circle = _circleIndex(board);
  for (final row in _profileReturns(board, person, const [])) {
    final feedback = row.feedback, again = row.next;
    if (feedback == null ||
        again == null ||
        ![row.first, feedback, again].every((e) => circle.visible(e.id))) {
      continue;
    }
    if (roots.add(row.root.id)) {
      examples.add((start: row.first, response: feedback, again: again));
    }
    if (examples.length == 6) break;
  }
  for (final row in _publicReplies(board)) {
    if (examples.length >= 6) break;
    if (row.response.authorId != person ||
        row.prompt.authorId == person ||
        !circle.visible(row.prompt.id) ||
        !circle.visible(row.response.id) ||
        !roots.add(row.root.id)) {
      continue;
    }
    examples.add((start: row.prompt, response: row.response, again: null));
  }
  if (examples.length > 2) {
    String partner(_Moment92 m) =>
        m.start.authorId == person ? m.response.authorId : m.start.authorId;
    final other = examples.indexWhere(
      (r) => partner(r) != partner(examples.first),
    );
    if (other > 1) examples.insert(1, examples.removeAt(other));
  }
  return examples;
}

class _Conversations92 extends ConsumerStatefulWidget {
  final Map<_Lens93, List<_Moment92>> groups;
  final String? origin;
  const _Conversations92({
    super.key,
    required this.groups,
    this.origin,
    required this.board,
    required this.person,
    required this.hidden,
  });
  final Community board;
  final String person;
  final bool hidden;
  @override
  ConsumerState<_Conversations92> createState() => _ConversationsState92();
}

class _ConversationsState92 extends ConsumerState<_Conversations92> {
  String? _anchor;
  _Lens93 _lens = _Lens93.all;
  final _expanded = <String>{};
  bool _reported = false;
  ScrollPosition? _viewport;

  // Only two opt-in flags, once per consenting reader. No subject identifier,
  // excerpt, page URL or history is included in a measurement.
  void _count(bool second) {
    if (!mounted) return;
    final state = ref.read(liveProvider);
    if (state.safety67['compare92'] != true ||
        state.me?.id == widget.person ||
        state.me?.id != widget.board.me?.id ||
        state.offline ||
        state.safety67[second ? 'opened92' : 'saw92'] == true) {
      return;
    }
    final control = ref.read(liveProvider.notifier);
    unawaited(control._count92(second));
  }

  void _checkView() {
    if (!mounted || _reported || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) return;
    final top = box.localToGlobal(Offset.zero).dy;
    if (top + box.size.height < 100 ||
        top > MediaQuery.sizeOf(context).height - 100) {
      return;
    }
    _reported = true;
    _viewport?.removeListener(_checkView);
    _count(false);
  }

  @override
  void dispose() {
    _viewport?.removeListener(_checkView);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = widget.groups;
    if (groups.isEmpty) return const SizedBox.shrink();
    final active = groups.containsKey(_lens) ? _lens : groups.keys.first;
    final examples = groups[active]!;
    if (examples.isEmpty) return const SizedBox.shrink();
    if (!_reported &&
        examples.length > 1 &&
        ref.watch(
          liveProvider.select((s) => s.safety67['compare92'] == true),
        )) {
      _viewport?.removeListener(_checkView);
      _viewport = Scrollable.maybeOf(context)?.position;
      _viewport?.addListener(_checkView);
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkView());
    }
    final index = math.max(
      0,
      examples.indexWhere(
        (m) => _anchor != null
            ? m.response.id == _anchor
            : widget.origin != null &&
                  [
                    m.response.id,
                    m.start.id,
                    m.again?.id,
                  ].contains(widget.origin),
      ),
    );
    final now = examples[index];
    final next = examples[(index + 1) % examples.length];
    final speaker = [
      now.start,
      now.response,
      ?now.again,
    ].lastWhere((entry) => entry.authorId == widget.person);
    final root = speaker.parent ?? speaker.id;
    final ask =
        widget.board.entries[root]?.intent != PostIntent.listen &&
        _community72(ref) &&
        _canDiscussWith(widget.board, speaker);
    final c = Theme.of(context).colorScheme;
    Widget line(Entry e) {
      // A fixed line clamp could hide the second paragraph of a short
      // answer (including the reason the other person replied). Keep a
      // complete short turn and let the reader expand long ones in place.
      final words = e.body.characters;
      final long = words.length > 180 || '\n'.allMatches(e.body).length > 5;
      final open = _expanded.contains(e.id);
      final preview = long && !open;
      final excerpt = preview
          ? e.body.replaceAll(RegExp(r'\s+'), ' ').trim()
          : e.body;
      final text = preview && excerpt.characters.length > 180
          ? '${excerpt.characters.take(180)}…'
          : excerpt;
      final theirs = e.authorId == widget.person;
      final label = theirs
          ? widget.board.members[widget.person]!.name
          : e.authorId == widget.board.me?.id
          ? context.tr('أنت')
          : context.tr('الطرف التاني');
      return Container(
        margin: EdgeInsetsDirectional.only(
          start: theirs ? 0 : 16,
          end: theirs ? 16 : 0,
          top: 7,
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 9),
        decoration: BoxDecoration(
          color: theirs
              ? c.primaryContainer.withValues(alpha: .62)
              : c.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theirs ? c.onPrimaryContainer : c.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            Text(
              text,
              textDirection: contentDirection(e.body, null),
              style: TextStyle(fontSize: 15, height: 1.58, color: c.onSurface),
            ),
            if (long)
              TextButton(
                key: ValueKey('moment-expand92-${e.id}'),
                onPressed: () => setState(() {
                  if (open) {
                    _expanded.remove(e.id);
                  } else {
                    _expanded.add(e.id);
                  }
                }),
                child: Text(
                  open ? context.tr('اختصر الموقف') : context.tr('عرض المزيد'),
                ),
              ),
          ],
        ),
      );
    }

    return Padding(
      key: const ValueKey('public-dialogue92'),
      padding: const EdgeInsets.only(bottom: 16),
      child: Paper(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 40,
                  height: 35,
                  child: CharacterScene.listen(),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.tr('في الحوار'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.onSurface,
                    ),
                  ),
                ),
                if (examples.length > 1)
                  Text(
                    context.tr('{0} من {1}', [
                      _num88(index + 1),
                      _num88(examples.length),
                    ]),
                    style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
                  ),
              ],
            ),
            if (groups.length > 1)
              Wrap(
                spacing: 6,
                runSpacing: 2,
                children: [
                  for (final group in _Lens93.values)
                    if (groups.containsKey(group))
                      ChoiceChip(
                        key: ValueKey('lens93-${group.name}'),
                        showCheckmark: false,
                        selected: active == group,
                        label: Text(_lensTitle93(context, group)),
                        onSelected: (_) => setState(() {
                          _lens = group;
                          _anchor = null;
                          _expanded.clear();
                        }),
                      ),
                ],
              ),
            line(now.start),
            line(now.response),
            if (now.again case final last?) line(last),
            const SizedBox(height: 5),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  key: const ValueKey('moment-thread92'),
                  onPressed: () => _thread(
                    context,
                    (now.again ?? now.response).id,
                    hidden: widget.hidden,
                  ),
                  child: Text(context.tr('افتح النقاش كامل')),
                ),
                if (ask)
                  TextButton(
                    key: const ValueKey('moment-ask93'),
                    onPressed: () {
                      final state = ref.read(liveProvider);
                      if (state.board == null ||
                          state.busy ||
                          state.offline ||
                          !_circleAnchorMatches(state.board!, speaker) ||
                          !_canDiscussWith(state.board!, speaker)) {
                        return;
                      }
                      _composeLive(
                        context,
                        parent: root,
                        replyTo: speaker.parent == null ? null : speaker.id,
                        initialStyle: ReplyStyle.ask,
                      );
                    },
                    child: Text(ReplyStyle.ask.label),
                  ),
                if (_community72(ref)) _Track93(root),
                if (examples.length > 1)
                  FilledButton.tonal(
                    key: const ValueKey('moment-next92'),
                    onPressed: () {
                      _count(true);
                      setState(() => _anchor = next.response.id);
                    },
                    child: Text(context.tr('موقف تاني')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
