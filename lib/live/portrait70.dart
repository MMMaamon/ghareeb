part of 'network.dart';

/// A single unbroken public exchange. Require the profile author to speak,
/// hear back from a different writer, and reply to that exact writer again.
/// Multiple responses to a common parent never imply a conversation.
final class _PortraitPath70 {
  const _PortraitPath70(this.root, this.lines);

  final Entry root;
  final List<Entry> lines;
  String get writer => lines.last.authorId;
  String get other => lines[lines.length - 2].authorId;

  bool available(Community board) =>
      _circleAnchorMatches(board, root) &&
      lines.every((e) => _circleAnchorMatches(board, e));
}

List<_PortraitPath70> _portraitPaths70(
  Community board,
  String person,
  List<Entry> recent,
) {
  final visible = _circleIndex(board);
  final used = <String>{};
  final paths = <_PortraitPath70>[];
  // The reader already provides newest-first, public responses. Walk a
  // complete chain only once per discussion. No popularity signals or private
  // reactions are used to choose a conversation.
  for (final last in recent) {
    if (last.authorId != person || used.contains(last.parent)) continue;
    final reply = visible.contextFor(last);
    if (reply == null || reply.authorId == person) continue;
    final first = visible.contextFor(reply);
    final root = board.entries[last.parent];
    if (first == null || first.authorId != person || root == null) continue;
    final path = [last, reply, first];
    var current = first;
    while (true) {
      final before = visible.contextFor(current);
      if (before == null ||
          before.authorId !=
              (current.authorId == person ? reply.authorId : person)) {
        break;
      }
      path.add(before);
      current = before;
    }
    used.add(root.id);
    paths.add(_PortraitPath70(root, List.unmodifiable(path.reversed)));
  }
  return List.unmodifiable(paths);
}

/// Keep the exchange tied to the displayed words when possible. If they
/// never received an answer, start with a different public conversation.
void _openPortraitPath70(
  BuildContext context,
  WidgetRef ref,
  List<_PortraitPath70> paths, {
  required String viewer,
  required int position,
}) {
  if (!canOpenPage(context) || paths.isEmpty || !_readCommunity72(ref)) {
    return;
  }
  final board = ref.read(liveProvider).board;
  if (board == null || board.me?.id != viewer) return;
  if (position < 0 || position >= paths.length) return;
  if (!paths[position].available(board)) return;
  pushPage<void>(
    context,
    (_) =>
        _PortraitConversation70(paths: paths, first: position, viewer: viewer),
    private: true,
  );
}

class _PortraitConversation70 extends ConsumerStatefulWidget {
  const _PortraitConversation70({
    required this.paths,
    required this.first,
    required this.viewer,
  });
  final List<_PortraitPath70> paths;
  final int first;
  final String viewer;
  @override
  ConsumerState<_PortraitConversation70> createState() =>
      _PortraitConversationState70();
}

class _PortraitConversationState70
    extends ConsumerState<_PortraitConversation70> {
  // Reading without names covers both sides of another exchange.
  late bool hidden = ref.read(_names91) == Names91.hidden;
  late int position = widget.first;
  final retired = <int>{};

  Community? _board(LiveState state) {
    final board = state.board;
    if (board == null || !state.signedIn || board.me?.id != widget.viewer) {
      retired.addAll(Iterable.generate(widget.paths.length));
      return null;
    }
    for (var i = 0; i < widget.paths.length; i++) {
      if (!retired.contains(i) && !widget.paths[i].available(board)) {
        retired.add(i);
      }
    }
    return retired.contains(position) ? null : board;
  }

  bool _current(_PortraitPath70 path) =>
      mounted &&
      canOpenPage(context) &&
      _readCommunity72(ref) &&
      identical(widget.paths[position], path) &&
      _board(ref.read(liveProvider)) != null;

  @override
  Widget build(BuildContext context) {
    ref.listen(liveProvider, (_, value) => _board(value));
    final board = _board(ref.watch(liveProvider));
    final path = widget.paths[position];
    final c = Theme.of(context).colorScheme;
    final topic = topics[path.root.topic];
    final remaining = [
      for (var i = 0; i < widget.paths.length; i++)
        if (!retired.contains(i)) i,
    ];
    final index = remaining.indexOf(position);
    void change(int delta) {
      if (!_current(path) || remaining.length < 2) return;
      final next = remaining[(index + delta) % remaining.length];
      if (retired.contains(next)) return;
      setState(() {
        position = next;
        hidden = ref.read(_names91) == Names91.hidden;
      });
    }

    void open(Entry e) {
      if (_current(path)) _thread(context, e.id);
    }

    void contributor(String id) {
      if (!_current(path)) return;
      if (id == path.writer) {
        closePage(context);
      } else {
        _profile(context, id, revealed: !hidden);
      }
    }

    final originalButton = TextButton.icon(
      key: const ValueKey('path70-thread'),
      label: Text(context.tr('افتح النقاش كامل')),
      icon: const Icon(Icons.forum_outlined, size: 18),
      onPressed: () => open(path.lines.last),
    );
    final peerButton = FilledButton.tonalIcon(
      key: const ValueKey('path70-peer'),
      label: Text(
        path.other == widget.viewer
            ? context.tr('شخصيتي')
            : context.tr('شوف مواقف الطرف التاني'),
      ),
      icon: const Icon(Icons.person_search_outlined, size: 19),
      onPressed: () => contributor(path.other),
    );

    return Scaffold(
      key: const ValueKey('portrait-path70'),
      appBar: AppBar(
        leading: BackButton(
          key: const ValueKey('path70-back'),
          onPressed: () => closePage(context),
        ),
        title: Text(
          context.tr('من أول ردّ لآخره'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (board != null)
            IconButton(
              key: const ValueKey('path70-mask'),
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
        child: board == null || !_community72(ref)
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    context.tr('المواقف دي مبقتش متاحة.'),
                    key: const ValueKey('path70-unavailable'),
                  ),
                ),
              )
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 710),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          14,
                          6,
                          12,
                          6,
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 50,
                                  height: 42,
                                  child: CharacterScene.listen(),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    topic?.label ?? context.tr('النقاش'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: topic == null
                                              ? c.primary
                                              : topicInk(context, topic),
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            if (remaining.length > 1)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (remaining.length > 2)
                                    IconButton(
                                      key: const ValueKey('path70-previous'),
                                      onPressed: () => change(-1),
                                      tooltip: context.tr('الموقف السابق'),
                                      icon: const Icon(
                                        Icons.arrow_back_rounded,
                                        size: 20,
                                      ),
                                    ),
                                  Flexible(
                                    child: FilledButton.tonalIcon(
                                      key: const ValueKey('path70-next'),
                                      onPressed: () => change(1),
                                      icon: const Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 19,
                                      ),
                                      label: Text(
                                        path.writer == widget.viewer
                                            ? context.tr('موقف تاني')
                                            : context.tr('شوفه في موقف تاني'),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          key: ValueKey('path70-scroll-${path.root.id}'),
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                          itemCount: path.lines.length + 1,
                          itemBuilder: (context, i) {
                            if (i == path.lines.length) {
                              return Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [peerButton, originalButton],
                              );
                            }
                            final entry = path.lines[i];
                            final member = board.members[entry.authorId]!;
                            final owner = entry.authorId == path.writer;
                            final label = entry.authorId == widget.viewer
                                ? context.tr('أنت')
                                : !hidden
                                ? member.name
                                : owner
                                ? context.tr('صاحب البروفايل')
                                : context.tr('الطرف التاني');
                            return _PortraitLine70(
                              entry: entry,
                              owner: owner,
                              label: label,
                              avatar: hidden ? null : member.avatar,
                              last: i == path.lines.length - 1,
                              open: () => open(entry),
                              contributor: () => contributor(entry.authorId),
                            );
                          },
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

class _PortraitLine70 extends StatelessWidget {
  const _PortraitLine70({
    required this.entry,
    required this.owner,
    required this.last,
    required this.avatar,
    required this.label,
    required this.open,
    required this.contributor,
  });
  final Entry entry;
  final bool owner, last;
  final int? avatar;
  final String label;
  final VoidCallback open, contributor;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final accent = owner ? c.primary : _heardInk(context);
    final surface = Color.alphaBlend(
      accent.withValues(alpha: c.brightness == Brightness.dark ? .13 : .058),
      c.surface,
    );
    final shape = BorderRadiusDirectional.only(
      topStart: Radius.circular(owner ? 5 : 20),
      topEnd: Radius.circular(owner ? 20 : 5),
      bottomStart: const Radius.circular(20),
      bottomEnd: const Radius.circular(20),
    );
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: owner ? 0 : 18,
        end: owner ? 18 : 0,
        bottom: 11,
      ),
      child: Material(
        key: ValueKey('path70-line-${entry.id}'),
        color: surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: shape,
          side: BorderSide(
            color: accent.withValues(alpha: last ? .45 : .12),
            width: last ? 1.4 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton(
                    key: ValueKey('path70-author-${entry.id}'),
                    onPressed: contributor,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: accent,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (avatar case final value?) ...[
                          PersonaAvatar(index: value, size: 32),
                          const SizedBox(width: 7),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                  ),
                  Text(
                    _age(context, entry.created),
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: c.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            InkWell(
              key: ValueKey('path70-open-${entry.id}'),
              onTap: open,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (last) ...[
                      Text(
                        context.tr('ورجع ردّ'),
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    _CircleWords(entry),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Only the reveal control may replace the shared expression with a
/// participant's own avatar.
class _PortraitScene70 extends StatelessWidget {
  const _PortraitScene70({required this.avatar, required this.lens});
  final int? avatar;
  final HighlightLens? lens;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      height: 68,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: .22),
                  Colors.white.withValues(alpha: .035),
                ],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: .25)),
            ),
          ),
          if (avatar case final index?)
            PersonaAvatar(index: index, size: 56)
          else
            SizedBox(
              width: 72,
              height: 58,
              child: lens == null
                  ? const CharacterScene.listen()
                  : _lensScene(lens!),
            ),
          const PositionedDirectional(
            top: 1,
            start: 3,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 15,
              color: Color(0xffffd5aa),
            ),
          ),
        ],
      ),
    );
  }
}
