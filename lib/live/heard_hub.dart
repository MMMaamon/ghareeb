part of 'network.dart';

enum _HeardScope { all, waiting, mine }

class _HeardHub extends ConsumerStatefulWidget {
  const _HeardHub({required this.viewer, required this.hidden, this.person});
  final String viewer;
  final bool hidden;
  final String? person;
  @override
  ConsumerState<_HeardHub> createState() => _HeardHubState();
}

class _HeardHubState extends ConsumerState<_HeardHub> {
  _HeardScope scope = _HeardScope.all;
  @override
  Widget build(BuildContext context) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    if (board == null || board.me?.id != widget.viewer || !_community72(ref)) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final index = _heardIndex(board);
    final person = widget.person;
    final owner = person ?? widget.viewer;
    final rows = person != null || scope == _HeardScope.mine
        ? index.started.where((e) => e.wrote(owner)).toList()
        : scope == _HeardScope.waiting || index.started.isEmpty
        ? index.waiting
        : index.started;
    final pending =
        person == null &&
        (scope == _HeardScope.waiting ||
            (scope == _HeardScope.all && index.started.isEmpty));
    final c = Theme.of(context).colorScheme;
    Widget tab(_HeardScope value, String label) => ChoiceChip(
      key: ValueKey('heard-tab-${value.name}'),
      label: Text(label),
      showCheckmark: false,
      selected: scope == value,
      onSelected: (_) => setState(() => scope = value),
    );
    final title = person == null
        ? context.tr('من ردّ لردّ')
        : owner == widget.viewer
        ? context.tr('حواراتي')
        : context.tr('حواراته');
    return Scaffold(
      key: const ValueKey('heard-hub'),
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 38),
              itemCount: rows.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const SizedBox(
                            width: 66,
                            height: 55,
                            child: CharacterScene.listen(),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              pending
                                  ? context.tr('الردّ اختياري في أي وقت.')
                                  : context.tr(
                                      'كل حوار هنا بيبيّن إزاي الكلام اتغيّر بعد ما كل طرف سمع التاني.',
                                    ),
                              style: TextStyle(
                                height: 1.65,
                                fontSize: 16,
                                color: c.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (person == null) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            tab(_HeardScope.all, context.tr('الكل')),
                            tab(_HeardScope.waiting, context.tr('دوري')),
                            tab(
                              _HeardScope.mine,
                              context.tr('حوارات شاركت فيها'),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      if (rows.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 36),
                          child: Text(
                            pending
                                ? context.tr('لسه مفيش ردود مستنية منك حاجة.')
                                : context.tr('لسه مفيش حوارات هنا.'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                    ],
                  );
                }
                final row = rows[i - 1];
                return _HeardPreview(
                  row: row,
                  action: index.actions[row.latest.id],
                  hidden: widget.hidden,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _HeardPreview extends StatelessWidget {
  const _HeardPreview({
    required this.row,
    required this.action,
    required this.hidden,
  });
  final _HeardRow row;
  final Heard? action;
  final bool hidden;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[row.source.topic];
    final ink = _heardInk(context);
    Widget quote(String label, Entry entry, Color color) {
      final line = entry.isVoice
          ? entry.spokenLine
          : entry.body.split('\n\n').first;
      return Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsetsDirectional.only(start: 12),
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: color.withValues(alpha: .5), width: 3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: color,
              ),
            ),
            Text(
              line,
              textDirection: contentDirection(line, null),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, height: 1.65, color: c.onSurface),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('heard-open-${row.peer.id}'),
            borderRadius: BorderRadius.circular(20),
            onTap: () => _openHeardRow(context, row, hidden),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          row.complete
                              ? context.tr('قبل وبعد')
                              : row.note == null
                              ? context.tr('ردّ على كلامي')
                              : context.tr('الكلام وصله إزاي'),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                      ),
                      if (topic != null)
                        Flexible(
                          child: Text(
                            topic.label,
                            style: TextStyle(
                              color: topicInk(context, topic),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (row.note == null)
                    quote(context.tr('من كلامي'), row.source, c.tertiary),
                  quote(context.tr('الردّ الأول'), row.peer, c.primary),
                  if (row.again case final again?)
                    quote(context.tr('قالها بشكل تاني'), again, ink)
                  else if (row.note case final note?)
                    quote(context.tr('زي ما وصلتني'), note, c.tertiary),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          action?.label ?? context.tr('شوف الحوار'),
                          style: TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      Icon(Icons.arrow_forward_rounded, color: ink, size: 20),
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

class _HeardDialogue extends ConsumerStatefulWidget {
  const _HeardDialogue({
    required this.viewer,
    required this.source,
    required this.peer,
    required this.hidden,
  });
  final String viewer;
  final _ReadTurn source, peer;
  final bool hidden;
  @override
  ConsumerState<_HeardDialogue> createState() => _HeardDialogueState();
}

class _HeardDialogueState extends ConsumerState<_HeardDialogue> {
  late bool hidden = widget.hidden;
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final board = s.board;
    final index =
        board != null && board.me?.id == widget.viewer && _community72(ref)
        ? _heardIndex(board)
        : null;
    final row = index?.byTurn[widget.peer.id];
    if (row == null ||
        board == null ||
        _readTurn(row.source) != widget.source ||
        _readTurn(row.peer) != widget.peer) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.tr('الحوار ده مش متاح دلوقتي.'))),
      );
    }
    final mode = index!.actions[row.latest.id];
    final c = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 420;
    Widget step(Entry e, String label) {
      final member = board.members[e.authorId]!;
      final first = e.authorId == row.source.authorId;
      final who = e.authorId == widget.viewer
          ? context.tr('أنت')
          : !hidden
          ? member.name
          : first
          ? context.tr('صاحب الموقف')
          : context.tr('صاحب الردّ');
      final color = first ? c.tertiary : _heardInk(context);
      final indent = narrow ? 12.0 : 46.0;
      return Padding(
        key: ValueKey('heard-step-${e.id}'),
        padding: EdgeInsetsDirectional.only(
          start: first ? 0 : indent,
          end: first ? indent : 0,
          bottom: 14,
        ),
        child: Paper(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          color: Color.alphaBlend(color.withValues(alpha: .045), c.surface),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _profile(
                  context,
                  e.authorId,
                  revealed: !hidden,
                  fromEntry: e,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      if (hidden)
                        SizedBox(
                          width: 40,
                          height: 34,
                          child: first
                              ? const CharacterScene.listen()
                              : const CharacterScene.repair(),
                        )
                      else
                        PersonaAvatar(index: member.avatar, size: 34),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              who,
                              style: TextStyle(
                                color: color,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              label,
                              style: TextStyle(
                                color: c.onSurfaceVariant,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              if (e.heard != null)
                _HeardWords(e)
              else if (e.isVoice)
                _VoiceText(e)
              else if (e.ground != null)
                _GroundText(e)
              else
                _EntryWords(
                  e,
                  child: Text(
                    e.body,
                    textDirection: contentDirection(e.body, null),
                    style: TextStyle(
                      height: 1.65,
                      fontSize: 16,
                      color: c.onSurface,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      key: const ValueKey('heard-dialogue'),
      appBar: AppBar(
        title: Text(context.tr('من ردّ لردّ')),
        actions: [
          if (widget.hidden)
            IconButton(
              tooltip: hidden
                  ? context.tr('إظهار الألقاب')
                  : context.tr('إخفاء الألقاب'),
              onPressed: () => setState(() => hidden = !hidden),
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  step(
                    row.source,
                    row.source.parent == null
                        ? context.tr('بداية الموقف')
                        : context.tr('الردّ من تعليق'),
                  ),
                  step(row.peer, context.tr('الردّ الأول')),
                  if (row.note case final note?)
                    step(note, context.tr('وصلني كده')),
                  if (row.again case final again?)
                    step(again, context.tr('أقولها بشكل تاني')),
                  if (mode != null)
                    FilledButton(
                      key: const ValueKey('heard-add'),
                      onPressed: s.busy
                          ? null
                          : () => _writeHeard(context, row.latest, mode),
                      child: Text(mode.label),
                    ),
                  if (row.note != null)
                    _EntryActions(
                      entryId: row.latest.id,
                      inThread: true,
                      hidden: hidden,
                      includeHeardLink: false,
                      includeVoiceLink: false,
                    ),
                  TextButton(
                    onPressed: () =>
                        _thread(context, row.latest.id, hidden: hidden),
                    child: Text(context.tr('افتح النقاش كامل')),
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
