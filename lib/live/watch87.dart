part of 'network.dart';

// The site owner's way to read an open group from its first word to its last,
// from a report or from the panel. It is a page for looking after the site and
// not a way into the talk: there is nowhere to write, and it leaves no mark
// inside the group. Members read that this is possible before they join.

Future<void> _openWatch87(
  BuildContext context,
  String room,
  String name, {
  String? line,
}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  if (scope.read(_playground) != null || !_owner83(state)) return;
  await pushPage<void>(
    context,
    (_) => _Watch87(state.me!.id, room, name, line: line),
    private: true,
  );
}

class _Watch87 extends ConsumerStatefulWidget {
  const _Watch87(this.viewer, this.room, this.name, {this.line});
  final String viewer, room, name;

  /// The reported words, where the page opens.
  final String? line;
  @override
  ConsumerState<_Watch87> createState() => _WatchState87();
}

class _WatchState87 extends ConsumerState<_Watch87> {
  final scroll = ScrollController();
  final spot = GlobalKey();
  List<Json> lines = const [];
  Map<String, Json> faces = const {};
  int? before, after;
  int total = 0;
  bool loaded = false, busy = false;
  String? error;

  bool get active =>
      mounted &&
      ref.read(liveProvider).me?.id == widget.viewer &&
      _owner83(ref.read(liveProvider));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> load({int? older, int? newer, bool latest = false}) async {
    if (!active || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await ref.read(liveProvider.notifier).groups({
        'op': 'watch',
        'room': widget.room,
        if (older != null) 'before': older,
        if (newer != null) 'after': newer,
        if (older == null && newer == null && !latest && widget.line != null)
          'line': widget.line,
      });
      if (!active) return;
      final from = scroll.hasClients ? scroll.position.maxScrollExtent : 0.0;
      final next = _tieItems(data['lines']);
      setState(() {
        busy = false;
        loaded = true;
        total = data['total'] as int;
        faces = {
          if (older != null || newer != null) ...faces,
          for (final face in _tieItems(data['faces']))
            face['id'] as String: face,
        };
        lines = [
          if (older != null) ...next,
          if (older != null || newer != null) ...lines,
          if (older == null) ...next,
        ];
        if (newer == null) before = data['before'] as int?;
        if (older == null) after = data['after'] as int?;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !scroll.hasClients) return;
        if (newer != null) {
          // The page is counted from its end, so what was being read moves up
          // by exactly what was added below it.
          final added = scroll.position.maxScrollExtent - from;
          scroll.jumpTo(scroll.offset + math.max(0, added));
        } else if (older == null) {
          final target = spot.currentContext;
          if (target != null) {
            unawaited(Scrollable.ensureVisible(target, alignment: .4));
          } else {
            scroll.jumpTo(0);
          }
        }
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = _liveError(e is CommunityError ? e.code : null);
      });
    }
  }

  Future<void> remove(Json line) async {
    if (!await _confirmAction(
          context,
          context.tr('حذف الرسالة من المجموعة؟'),
          context.tr('هتختفي من عند كل الأعضاء.'),
          context.tr('حذف'),
        ) ||
        !mounted) {
      return;
    }
    final done = await _groupAct87(context, ref, {
      'op': 'remove',
      'room': widget.room,
      'id': line['id'],
      'watch': true,
    });
    if (done == null || !mounted) return;
    setState(() {
      lines = [
        for (final l in lines)
          if (l['id'] != line['id']) l,
      ];
      total = math.max(0, total - 1);
    });
  }

  Widget _line(Json line, {required bool first}) {
    final c = Theme.of(context).colorScheme;
    final key = line['id'] as String, body = line['body'] as String;
    final face = faces[line['actor']];
    final name = face?['name'] as String? ?? context.tr('عضو');
    final hit = key == widget.line;
    final link = line['reply'] as Json?;
    final marks = [
      if (hit)
        context.tr('الرسالة المُبلّغ عنها')
      else if (line['reported'] == true)
        context.tr('عليها بلاغ'),
      if (line['hidden'] == true) context.tr('مخفية لحد القرار'),
    ];
    return Padding(
      key: hit ? spot : null,
      padding: EdgeInsets.only(top: first ? 14 : 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 42,
            child: first && face != null
                ? Semantics(
                    button: true,
                    label: context.tr('افتح شخصية {0}', [name]),
                    excludeSemantics: true,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () =>
                          _openFace87(context, ref, line['actor'] as String),
                      child: Align(
                        alignment: AlignmentDirectional.topStart,
                        child: PersonaAvatar(
                          index: face['avatar'] as int,
                          size: 34,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
          Expanded(
            child: Container(
              key: ValueKey('watch87-$key'),
              padding: const EdgeInsetsDirectional.fromSTEB(13, 8, 2, 10),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: hit ? c.error : c.outlineVariant,
                  width: hit ? 1.5 : 1,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          children: [
                            if (first)
                              Text(
                                name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: c.primary,
                                ),
                              ),
                            Text(
                              TimeOfDay.fromDateTime(
                                DateTime.parse(line['at'] as String).toLocal(),
                              ).format(context),
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.7,
                                color: c.onSurfaceVariant,
                              ),
                            ),
                            for (final mark in marks)
                              Text(
                                mark,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.7,
                                  fontWeight: FontWeight.w700,
                                  color: c.error,
                                ),
                              ),
                          ],
                        ),
                        if (link != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2, bottom: 4),
                            child: Text(
                              link['body'] == null
                                  ? context.tr('الرسالة دي مبقتش متاحة.')
                                  : context.tr('ردّ على: {0}', [link['body']]),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.5,
                                color: c.onSurfaceVariant,
                              ),
                            ),
                          ),
                        _MessageWords(
                          id: 'watch-$key',
                          body: body,
                          locked: false,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.6,
                            color: c.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: ValueKey('watch87-remove-$key'),
                    tooltip: context.tr('حذف'),
                    onPressed: busy ? null : () => remove(line),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: c.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _talk() {
    final c = Theme.of(context).colorScheme;
    final words = MaterialLocalizations.of(context);
    final rows = <Widget>[];
    DateTime? day;
    for (final (i, line) in lines.indexed) {
      final at = DateTime.parse(line['at'] as String).toLocal();
      final turned = day == null || !DateUtils.isSameDay(day, at);
      if (turned) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Text(
              words.formatMediumDate(at),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: c.onSurfaceVariant,
              ),
            ),
          ),
        );
      }
      day = at;
      rows.add(
        _line(line, first: turned || lines[i - 1]['actor'] != line['actor']),
      );
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    if (s.me?.id != widget.viewer || !_owner83(s)) return const Scaffold();
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      key: const ValueKey('watch87'),
      appBar: AppBar(
        title: Text(context.tr('كلام المجموعة كله')),
        actions: [
          IconButton(
            key: const ValueKey('watch87-refresh'),
            tooltip: context.tr('تحديث'),
            onPressed: busy ? null : () => load(latest: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textDirection: contentDirection(widget.name, null),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        [
                          if (loaded) context.tr('رسايل {0}', [words(total)]),
                          context.tr('قراية بس، وإنت مش ظاهر للأعضاء.'),
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.6,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (busy) const LinearProgressIndicator(minHeight: 2),
                const Divider(height: 1),
                if (error case final why?)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(why, style: TextStyle(color: c.error)),
                        ),
                        TextButton(
                          onPressed: busy ? null : load,
                          child: Text(context.tr('إعادة المحاولة')),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: loaded && lines.isEmpty
                      ? Center(child: Text(context.tr('لسه محدش كتب')))
                      : SingleChildScrollView(
                          key: const ValueKey('watch87-talk'),
                          controller: scroll,
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (before case final from?)
                                TextButton(
                                  key: const ValueKey('watch87-older'),
                                  onPressed: busy
                                      ? null
                                      : () => load(older: from),
                                  child: Text(context.tr('رسائل أقدم')),
                                ),
                              ..._talk(),
                              if (after case final from?)
                                Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: TextButton(
                                    key: const ValueKey('watch87-newer'),
                                    onPressed: busy
                                        ? null
                                        : () => load(newer: from),
                                    child: Text(context.tr('رسائل أحدث')),
                                  ),
                                ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String words(int value) =>
      MaterialLocalizations.of(context).formatDecimal(value);
}
