part of 'network.dart';

/// The launch point is a particular contribution. If it is withdrawn,
/// don't silently substitute a different example or a different writer.
bool _circleAnchorMatches(Community board, Entry anchor) {
  final current = board.entries[anchor.id];
  return current != null &&
      current.parent == anchor.parent &&
      current.topic == anchor.topic &&
      current.quoteId == anchor.quoteId &&
      current.passage == anchor.passage &&
      _readTurn(current) == _readTurn(anchor) &&
      _circleIndex(board).visible(anchor.id);
}

Future<void> _openCircle(
  BuildContext context,
  bool hidden, {
  Entry? anchor,
}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  final board = state.board;
  final viewer = board?.me?.id;
  if (board == null || viewer == null || !_scopeCommunity72(scope)) {
    return;
  }
  final index = _circleIndex(board);
  if (anchor != null &&
      (anchor.authorId == viewer ||
          !_circleAnchorMatches(board, anchor) ||
          index.examples(anchor.authorId, anchor: anchor.id).length < 2)) {
    return;
  }
  // Following a writer while reading shouldn't reshuffle the next page.
  final order = List<String>.unmodifiable(
    index.people.where((id) => id != viewer),
  );
  final first =
      anchor?.authorId ??
      order.where((id) => !state.following.contains(id)).firstOrNull ??
      order.firstOrNull;
  await pushPage<void>(
    context,
    (_) => _CircleDiscovery(
      viewer: viewer,
      hidden: hidden,
      order: order,
      first: first,
      anchor: anchor,
    ),
    private: true,
  );
}

class _CircleDiscovery extends ConsumerStatefulWidget {
  const _CircleDiscovery({
    required this.viewer,
    required this.hidden,
    required this.order,
    required this.first,
    required this.anchor,
  });

  final String viewer;
  final bool hidden;
  final List<String> order;
  final String? first;
  final Entry? anchor;

  @override
  ConsumerState<_CircleDiscovery> createState() => _CircleDiscoveryState();
}

class _CircleDiscoveryState extends ConsumerState<_CircleDiscovery> {
  late String? person = widget.first;
  late bool hidden = widget.hidden;

  void changePerson(String id) {
    if (!canOpenPage(context) || person == id) return;
    final state = ref.read(liveProvider);
    final board = state.board;
    if (board == null ||
        state.busy ||
        state.me?.id != widget.viewer ||
        !_circleIndex(board).people.contains(id)) {
      return;
    }
    setState(() {
      person = id;
      // Revealing one writer does not opt into revealing the next.
      hidden = hidden || widget.hidden;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final board = state.board;
    if (board == null || board.me?.id != widget.viewer || !_community72(ref)) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final index = _circleIndex(board);
    final id = person;
    final anchor = widget.anchor;
    final anchored = anchor != null && anchor.authorId == id;
    final examples =
        id == null || (anchored && !_circleAnchorMatches(board, anchor))
        ? const <Entry>[]
        : index.examples(id, anchor: anchored ? anchor.id : null);
    final member = board.members[id];
    final title = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(context.tr('ناس من المواقف'), maxLines: 1),
    );
    if (member == null ||
        examples.length < 2 ||
        (anchored && examples.first.id != anchor.id)) {
      return Scaffold(
        key: const ValueKey('circle-discovery'),
        appBar: AppBar(titleSpacing: 8, title: title),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Text(
                id == null
                    ? context.tr('لسه مفيش شخص عنده موقفين متاحين.')
                    : context.tr('المواقف دي مبقتش متاحة.'),
                key: const ValueKey('circle-unavailable'),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }
    final available = index.people.toSet();
    final order = widget.order
        .where(available.contains)
        .toList(growable: false);
    final position = order.indexOf(member.id);
    final c = Theme.of(context).colorScheme;

    Widget changeButton(bool next) {
      final label = next
          ? context.tr('الشخصية التالية')
          : context.tr('الشخصية السابقة');
      final icon = Icon(
        next ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
      );
      final key = ValueKey(next ? 'circle-next' : 'circle-prev');
      void move() {
        final step = next ? 1 : -1;
        changePerson(order[(position + step) % order.length]);
      }

      if (MediaQuery.sizeOf(context).width >= 650 &&
          MediaQuery.textScalerOf(context).scale(14) <= 17) {
        return SizedBox(
          width: 174,
          child: TextButton.icon(
            key: key,
            onPressed: state.busy ? null : move,
            label: Text(label, textAlign: TextAlign.center),
            icon: icon,
            iconAlignment: next ? IconAlignment.end : IconAlignment.start,
          ),
        );
      }
      return IconButton.filledTonal(
        key: key,
        tooltip: label,
        icon: icon,
        onPressed: state.busy ? null : move,
      );
    }

    final canMove = position >= 0 && order.length > 1;
    return Scaffold(
      key: const ValueKey('circle-discovery'),
      appBar: AppBar(
        titleSpacing: 8,
        title: title,
        actions: [
          if (widget.hidden)
            IconButton(
              key: const ValueKey('circle-reveal'),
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
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: SingleChildScrollView(
              // New writer, new scroll position. A reaction or a mask change
              // should leave the reader at the same example.
              key: ValueKey('circle-reader-${member.id}'),
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const ValueKey('circle-profile'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: () =>
                          _profile(context, member.id, revealed: !hidden),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 4,
                        ),
                        child: Row(
                          children: [
                            if (hidden)
                              const SizedBox(
                                width: 60,
                                height: 46,
                                child: CharacterScene.invite(),
                              )
                            else
                              PersonaAvatar(index: member.avatar, size: 46),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hidden
                                        ? context.tr(
                                            'نفس الشخص في مواقف مختلفة',
                                          )
                                        : member.name,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  Text(
                                    context.tr('عرض مشاركات الشخصية'),
                                    style: TextStyle(
                                      color: c.primary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: c.primary),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in examples)
                    _CircleExample(
                      key: ValueKey('circle-example-${entry.id}'),
                      entry: entry,
                      prompt: index.contextFor(entry),
                      hidden: hidden,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Material(
        color: c.surface,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Divider(),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 740),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (canMove) changeButton(false),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Center(
                            child: _CircleFollow(
                              entry: examples.first,
                              hidden: hidden,
                              placement: 'discovery',
                            ),
                          ),
                        ),
                      ),
                      if (canMove) changeButton(true),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleExample extends StatelessWidget {
  const _CircleExample({
    required super.key,
    required this.entry,
    required this.prompt,
    required this.hidden,
  });
  final Entry entry;
  final Entry? prompt;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[entry.topic];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(14, 5, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (topic != null)
                        Text(
                          topic.label,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: topicInk(context, topic),
                          ),
                        ),
                      Text(
                        _age(context, entry.created),
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: TextButton(
                    key: ValueKey('circle-thread-${entry.id}'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => _thread(context, entry.id, hidden: hidden),
                    child: Text(context.tr('افتح النقاش كامل')),
                  ),
                ),
              ],
            ),
            if (entry.quoteId != null && entry.quoteId != prompt?.id)
              _SourceQuote(story: entry, hidden: hidden),
            if (prompt case final source?) ...[
              _CircleContext(source, hidden: hidden),
              const SizedBox(height: 10),
            ],
            Text(
              entry.parent == null
                  ? context.tr('موقف حكاه')
                  : context.tr('ردّه هنا'),
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: c.tertiary,
                fontWeight: FontWeight.w700,
              ),
            ),
            _CircleWords(entry),
            const SizedBox(height: 8),
            const Divider(),
            _EntryActions(
              entryId: entry.id,
              inThread: true,
              hidden: hidden,
              includeCircleLink: false,
              includeVoiceLink: false,
              includeHeardLink: false,
            ),
          ],
        ),
      ),
    );
  }
}
