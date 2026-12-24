part of 'network.dart';

// The conversation inside one open group. The page holds only what it shows:
// words are fetched for this group alone and dropped when it is closed.

Future<void> _openRoom87(BuildContext context, _Group87 group) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final me = scope.read(liveProvider).me;
  if (me == null || scope.read(_playground) != null) return;
  await pushPage<void>(context, (_) => _Room87(me.id, group), private: true);
}

/// Opens a persona met in a group, even one the feed has never shown.
Future<void> _openFace87(
  BuildContext context,
  WidgetRef ref,
  String member,
) async {
  final control = ref.read(liveProvider.notifier);
  bool known() =>
      ref.read(liveProvider).board?.members.containsKey(member) == true;
  final looked = !known();
  if (looked) await control.meet(member);
  if (!context.mounted) return;
  if (known()) {
    await _profile(context, member, revealed: true);
  } else {
    notice(context, context.tr('الشخصية دي مش متاحة حاليًا.'));
  }
  if (looked) control.endFocus();
}

class _Room87 extends ConsumerStatefulWidget {
  const _Room87(this.viewer, this.group);
  final String viewer;
  final _Group87 group;
  @override
  ConsumerState<_Room87> createState() => _RoomState87();
}

class _RoomState87 extends ConsumerState<_Room87> with WidgetsBindingObserver {
  final text = TextEditingController();
  final focus = FocusNode();
  final scroll = ScrollController();
  late _Group87 group = widget.group;
  late final LiveController control = ref.read(liveProvider.notifier);
  late final Timer _timer;

  /// Oldest first. [held] waits below the page while someone reads above.
  List<Json> lines = const [], held = const [];
  Map<String, Json> faces = const {};
  int? version, before;
  int until = 0;
  bool loaded = false, loading = false, sending = false, hidden = false;
  bool _again = false, gone = false, failed = false, rulesRead = false;
  Json? reply;
  String? _draftId, _draftBody;

  /// Why the last message was not sent, beside the words it kept.
  String? trouble;

  String get id => widget.group.id;
  bool get current =>
      mounted &&
      !hidden &&
      !gone &&
      canOpenPage(context) &&
      ref.read(liveProvider).me?.id == widget.viewer;

  /// Someone reading older words is never pulled down by a new message.
  bool get above => scroll.hasClients && scroll.offset > 180;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    hidden = state != null && state != AppLifecycleState.resumed;
    control._pulse
      ..follow(control, id)
      ..room.addListener(_moved);
    scroll.addListener(_landed);
    // The live stream reports each change. Ask often only without it.
    _timer = Timer.periodic(const Duration(seconds: 6), (timer) {
      if (control._pulse.live && timer.tick % 5 != 0) return;
      if (current) unawaited(load());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    control._pulse
      ..room.removeListener(_moved)
      ..follow(control, null);
    _timer.cancel();
    text.dispose();
    focus.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final next = state != AppLifecycleState.resumed;
    if (!mounted || next == hidden) return;
    setState(() => hidden = next);
    if (!next) unawaited(load());
  }

  void _moved() {
    if (current) unawaited(load());
  }

  void _landed() {
    if (held.isNotEmpty && !above) setState(_settle);
  }

  void _settle() {
    lines = [...lines, ...held];
    held = const [];
  }

  Future<void> load({bool restart = false}) async {
    if (!current) return;
    if (loading) {
      _again = true;
      return;
    }
    loading = true;
    try {
      final data = await control.groups({
        'op': 'read',
        'room': id,
        if (version != null && !restart) ...{'since': version, 'after': until},
      });
      if (!mounted) return;
      final first = !loaded;
      setState(() => _take(data));
      // The mark on the way here is out of date once this page was read.
      if (first && widget.group.fresh) unawaited(control._look());
    } on Object catch (e) {
      if (!mounted) return;
      final code = e is CommunityError ? e.code : null;
      setState(() {
        failed = true;
        if (const {'gh_missing', 'gh_session', 'gh_login'}.contains(code)) {
          gone = true;
          lines = held = const [];
        }
      });
    } finally {
      loading = false;
      if (_again && mounted) {
        _again = false;
        unawaited(load());
      }
    }
  }

  void _take(Json data) {
    failed = false;
    if (data['same'] == true) return;
    group = _Group87(data['group'] as Json);
    version = data['version'] as int;
    until = data['until'] as int;
    final next = _tieItems(data['lines']);
    faces = {
      if (data['added'] == true) ...faces,
      for (final face in _tieItems(data['faces'])) face['id'] as String: face,
    };
    if (data['added'] == true) {
      final known = {for (final l in lines.followedBy(held)) l['id']};
      final fresh = [
        for (final l in next)
          if (!known.contains(l['id'])) l,
      ];
      if (above && fresh.every((l) => l['actor'] != widget.viewer)) {
        held = [...held, ...fresh];
      } else {
        lines = [...lines, ...held, ...fresh];
        held = const [];
      }
    } else {
      lines = next;
      held = const [];
      before = data['before'] as int?;
      loaded = true;
    }
    final target = reply?['id'];
    if (target != null &&
        !lines.followedBy(held).any((l) => l['id'] == target)) {
      reply = null;
    }
  }

  Future<void> older() async {
    final from = before;
    if (from == null || loading || !current) return;
    loading = true;
    try {
      final data = await control.groups({
        'op': 'read',
        'room': id,
        'before': from,
      });
      if (!mounted || before != from) return;
      setState(() {
        lines = [..._tieItems(data['lines']), ...lines];
        faces = {
          for (final face in _tieItems(data['faces']))
            face['id'] as String: face,
          ...faces,
        };
        before = data['before'] as int?;
      });
    } on Object catch (e) {
      if (mounted) {
        notice(context, _liveError(e is CommunityError ? e.code : null));
      }
    } finally {
      loading = false;
    }
  }

  void down() {
    setState(_settle);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> send() async {
    final typed = text.text;
    if (sending || typed.trim().isEmpty || !current) return;
    final String body;
    try {
      body = screenDemoText(typed);
    } on CommunityError catch (e) {
      setState(() => trouble = errorText(e));
      return;
    }
    // A repeated attempt keeps its number, so it can never appear twice.
    if (body != _draftBody) {
      _draftBody = body;
      _draftId = _newId();
    }
    setState(() {
      sending = true;
      trouble = null;
    });
    try {
      final answered = await control.groups({
        'op': 'send',
        'room': id,
        'id': _draftId,
        'body': body,
        if (reply case final to?) 'reply': to['id'],
      });
      if (!mounted) return;
      setState(() {
        sending = false;
        // Words typed meanwhile belong to the next message.
        text.text = text.text.startsWith(typed)
            ? text.text.substring(typed.length).trimLeft()
            : text.text;
        _draftBody = _draftId = null;
        reply = null;
      });
      if (answered['care'] == true) control.careOffer.value = true;
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        sending = false;
        trouble = _liveError(e is CommunityError ? e.code : null);
      });
      return;
    }
    await load();
    if (mounted) down();
  }

  Future<void> remove(Json line) async {
    final mine = line['actor'] == widget.viewer;
    if (!await _confirmAction(
          context,
          mine
              ? context.tr('حذف الرسالة؟')
              : context.tr('حذف الرسالة من المجموعة؟'),
          context.tr('هتختفي من عند كل الأعضاء.'),
          context.tr('حذف'),
        ) ||
        !mounted) {
      return;
    }
    if (await _groupAct87(context, ref, {
          'op': 'remove',
          'room': id,
          'id': line['id'],
        }, lift: _composerRoom87) !=
        null) {
      await load();
    }
  }

  Future<void> report(Json line) async {
    if (await _reportGroup87(context, ref, id, line: line['id'] as String) &&
        mounted) {
      await load(restart: true);
    }
  }

  Future<void> info() async {
    final left = await pushPage<bool>(
      context,
      (_) => _RoomInfo87(widget.viewer, group),
      private: true,
    );
    if (!mounted) return;
    if (left == true) return finishPage<void>(context);
    await load(restart: true);
  }

  void answer(Json? line) {
    setState(() => reply = line);
    if (line != null) focus.requestFocus();
  }

  String _day(DateTime date) {
    final words = MaterialLocalizations.of(context), now = DateTime.now();
    return DateUtils.isSameDay(date, now)
        ? context.tr('النهارده')
        : DateUtils.isSameDay(date, now.subtract(const Duration(days: 1)))
        ? context.tr('إمبارح')
        : words.formatMediumDate(date);
  }

  Widget _quote(Json link, Color ink) {
    final c = Theme.of(context).colorScheme;
    final body = link['body'] as String?;
    final from = faces[link['actor']]?['name'] as String?;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: .6),
        borderRadius: BorderRadius.circular(10),
        border: BorderDirectional(
          start: BorderSide(color: c.primary, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (body != null && from != null)
            Text(
              link['actor'] == widget.viewer ? context.tr('إنت') : from,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: c.primary,
              ),
            ),
          Text(
            body ?? context.tr('الرسالة دي مبقتش متاحة.'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textDirection: body == null ? null : contentDirection(body, null),
            style: TextStyle(fontSize: 14, height: 1.5, color: c.onSurface),
          ),
        ],
      ),
    );
  }

  Widget _bubble(Json line, {required bool first, required bool last}) {
    final c = Theme.of(context).colorScheme;
    final mine = line['actor'] == widget.viewer;
    final face = faces[line['actor']];
    final ink = mine ? c.onPrimaryContainer : c.onSurface;
    final key = line['id'] as String, body = line['body'] as String;
    final moderates =
        group.runs && line['actor'] != group.owner?['id'] ||
        _owner83(ref.read(liveProvider));
    final name = face?['name'] as String? ?? context.tr('عضو');
    final box = Container(
      key: ValueKey('line87-$key'),
      padding: const EdgeInsetsDirectional.fromSTEB(13, 9, 6, 1),
      decoration: BoxDecoration(
        color: mine ? c.primaryContainer : c.surface,
        border: Border.all(color: mine ? Colors.transparent : c.outlineVariant),
        borderRadius: BorderRadiusDirectional.only(
          topStart: Radius.circular(!mine && first ? 5 : 17),
          topEnd: Radius.circular(mine && first ? 5 : 17),
          bottomStart: const Radius.circular(17),
          bottomEnd: const Radius.circular(17),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mine && first)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8, bottom: 2),
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                  // An early answer is what brings a newcomer back.
                  if (line['opening'] == true)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: c.tertiaryContainer,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        context.tr('أول رسالة هنا'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.onTertiaryContainer,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (line['reply'] case final Json link)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 7),
              child: _quote(link, ink),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: _MessageWords(
              id: 'room-$key',
              body: body,
              locked: false,
              style: TextStyle(fontSize: 16, height: 1.6, color: ink),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                TimeOfDay.fromDateTime(
                  DateTime.parse(line['at'] as String).toLocal(),
                ).format(context),
                style: TextStyle(
                  fontSize: 12.5,
                  color: ink.withValues(alpha: .75),
                ),
              ),
              const SizedBox(width: 4),
              if (!group.stopped)
                IconButton(
                  key: ValueKey('answer87-$key'),
                  visualDensity: VisualDensity.compact,
                  tooltip: context.tr('ردّ على {0}', [
                    mine ? context.tr('رسالتك') : name,
                  ]),
                  onPressed: () => answer(line),
                  icon: Icon(Icons.reply_rounded, size: 20, color: ink),
                ),
              PopupMenuButton<String>(
                key: ValueKey('more87-$key'),
                tooltip: context.tr('عرض القائمة'),
                icon: Icon(Icons.more_horiz_rounded, size: 20, color: ink),
                onSelected: (value) => switch (value) {
                  'remove' => remove(line),
                  'report' => report(line),
                  _ => _openFace87(context, ref, line['actor'] as String),
                },
                itemBuilder: (_) => [
                  if (!mine)
                    PopupMenuItem(
                      value: 'face',
                      child: Text(context.tr('افتح الشخصية')),
                    ),
                  if (!mine)
                    PopupMenuItem(
                      key: ValueKey('flag87-$key'),
                      value: 'report',
                      child: Text(context.tr('إبلاغ')),
                    ),
                  if (mine || moderates)
                    PopupMenuItem(
                      key: ValueKey('remove87-$key'),
                      value: 'remove',
                      child: Text(context.tr('حذف')),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 12 : 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!mine)
            SizedBox(
              width: 42,
              child: first && face != null
                  ? InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () =>
                          _openFace87(context, ref, line['actor'] as String),
                      child: Semantics(
                        button: true,
                        label: context.tr('افتح شخصية {0}', [name]),
                        excludeSemantics: true,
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
          Flexible(
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: mine ? 42 : 0,
                end: mine ? 0 : 28,
              ),
              child: box,
            ),
          ),
        ],
      ),
    );
  }

  Widget _history() {
    final c = Theme.of(context).colorScheme;
    if (!loaded) {
      return Center(
        child: failed
            ? TextButton.icon(
                onPressed: () => load(restart: true),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(context.tr('إعادة المحاولة')),
              )
            : const CircularProgressIndicator(),
      );
    }
    final total = lines.length;
    return ListView.builder(
      key: const ValueKey('talk87'),
      controller: scroll,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      itemCount: total + 1,
      itemBuilder: (context, i) {
        if (i == total) {
          if (before != null) {
            return TextButton(
              key: const ValueKey('older87'),
              onPressed: older,
              child: Text(context.tr('رسائل أقدم')),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                _Mark87(group.mark, size: 56),
                const SizedBox(height: 8),
                Text(
                  group.about,
                  textAlign: TextAlign.center,
                  textDirection: contentDirection(group.about, null),
                  style: const TextStyle(height: 1.6),
                ),
                const SizedBox(height: 4),
                Text(
                  total == 0
                      ? context.tr('اكتب أول رسالة، عشان اللي يدخل يلاقي كلام.')
                      : context.tr('ده أول الكلام في المجموعة.'),
                  key: const ValueKey('talk87-start'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.onSurfaceVariant),
                ),
              ],
            ),
          );
        }
        final at = total - 1 - i, line = lines[at];
        final date = DateTime.parse(line['at'] as String).toLocal();
        final prior = at == 0 ? null : lines[at - 1];
        final after = at == total - 1 ? null : lines[at + 1];
        bool joins(Json? a, Json? b) {
          if (a == null || b == null || a['actor'] != b['actor']) return false;
          final from = DateTime.parse(a['at'] as String).toLocal();
          final to = DateTime.parse(b['at'] as String).toLocal();
          return DateUtils.isSameDay(from, to) &&
              to.difference(from) < const Duration(minutes: 5);
        }

        final newDay =
            prior == null ||
            !DateUtils.isSameDay(
              DateTime.parse(prior['at'] as String).toLocal(),
              date,
            );
        final bubble = _bubble(
          line,
          first: !joins(prior, line),
          last: !joins(line, after),
        );
        if (!newDay) return bubble;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _day(date),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.onSurfaceVariant,
                ),
              ),
            ),
            bubble,
          ],
        );
      },
    );
  }

  Widget _composer() {
    final c = Theme.of(context).colorScheme;
    final short = MediaQuery.sizeOf(context).height < 580;
    return Material(
      color: c.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Named, so the field below keeps its words and its focus.
          if (reply case final to?)
            Padding(
              key: const ValueKey('answering87'),
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 0),
              child: Row(
                children: [
                  Expanded(
                    child: _quote({
                      'actor': to['actor'],
                      'body': to['body'],
                    }, c.onSurface),
                  ),
                  IconButton(
                    key: const ValueKey('answer87-none'),
                    tooltip: context.tr('إلغاء الردّ'),
                    onPressed: sending ? null : () => answer(null),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          if (trouble case final why?)
            Padding(
              key: const ValueKey('trouble87'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Semantics(
                liveRegion: true,
                child: Text(why, style: TextStyle(color: c.error, height: 1.5)),
              ),
            ),
          Padding(
            key: const ValueKey('writing87'),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('write87'),
                    controller: text,
                    focusNode: focus,
                    minLines: 1,
                    maxLines: short ? 1 : 4,
                    maxLength: 600,
                    onChanged: (_) {
                      if (trouble != null) setState(() => trouble = null);
                    },
                    decoration: InputDecoration(
                      hintText: context.tr('اكتب للمجموعة'),
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  key: const ValueKey('send87'),
                  onPressed: sending || !loaded ? null : send,
                  tooltip: context.tr('إرسال الرسالة'),
                  icon: sending
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    if (s.me?.id != widget.viewer || hidden) return const Scaffold();
    if (gone) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              context.tr('المجموعة دي مبقتش متاحة ليك.'),
              key: const ValueKey('room-gone87'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      key: const ValueKey('room87'),
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          key: const ValueKey('room-title87'),
          borderRadius: BorderRadius.circular(12),
          onTap: info,
          child: Row(
            children: [
              _Mark87(group.mark, size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      group.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      _peopleWords87(context, group.people),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            key: const ValueKey('room-info87'),
            tooltip: context.tr('عن المجموعة والأعضاء'),
            onPressed: info,
            icon: Badge(
              isLabelVisible: group.asked > 0,
              child: const Icon(Icons.group_outlined),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                if (group.asked > 0)
                  Material(
                    color: c.primaryContainer,
                    child: ListTile(
                      key: const ValueKey('room-asked87'),
                      dense: true,
                      title: Text(
                        context.tr('طلبات دخول مستنياك: {0}', [
                          MaterialLocalizations.of(
                            context,
                          ).formatDecimal(group.asked),
                        ]),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: c.onPrimaryContainer,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: info,
                    ),
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(child: _history()),
                      if (held.isNotEmpty)
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: FilledButton.icon(
                              key: const ValueKey('new87'),
                              onPressed: down,
                              icon: const Icon(
                                Icons.arrow_downward_rounded,
                                size: 18,
                              ),
                              label: Text(context.tr('رسائل جديدة')),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (group.stopped)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      context.tr('المجموعة دي متوقفة من إدارة غريب.'),
                      key: const ValueKey('room-stopped87'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.error),
                    ),
                  )
                else ...[
                  // Until the first message, the rules stay in sight.
                  if (group.newcomer &&
                      loaded &&
                      !rulesRead &&
                      group.role != 'owner')
                    _RulesLine87(
                      group.rules,
                      close: () => setState(() => rulesRead = true),
                    ),
                  _composer(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Everything about one group: its people, its settings and the way out.
class _RoomInfo87 extends ConsumerStatefulWidget {
  const _RoomInfo87(this.viewer, this.group);
  final String viewer;
  final _Group87 group;
  @override
  ConsumerState<_RoomInfo87> createState() => _RoomInfoState87();
}

class _RoomInfoState87 extends ConsumerState<_RoomInfo87> {
  late _Group87 group = widget.group;
  List<Json>? people;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<Json?> act(Json fields, {String? success}) async {
    if (busy) return null;
    setState(() => busy = true);
    final reply = await _groupAct87(context, ref, {
      'room': group.id,
      ...fields,
    }, success: success);
    if (mounted) {
      setState(() {
        busy = false;
        if (reply?['people'] case final List<dynamic> rows) {
          people = _tieItems(rows);
          group = _Group87({
            ...group.raw,
            'people': people!.where((p) => _inside(p)).length,
            'asked': people!.where((p) => p['role'] == 'asked').length,
            'role': people!
                .where((p) => p['id'] == widget.viewer)
                .firstOrNull?['role'],
          });
        }
        if (reply?['group'] case final Json next) group = _Group87(next);
      });
    }
    return reply;
  }

  static bool _inside(Json p) =>
      const {'owner', 'helper', 'member'}.contains(p['role']);

  Future<void> load() => act({'op': 'people'});

  Future<void> person(Json who, String step) async {
    final name = who['name'] as String;
    final question = switch (step) {
      'out' => (
        context.tr('إخراج {0}؟', [name]),
        context.tr('مش هيقدر يدخل تاني غير لما تسمح له. كلامه القديم هيفضل.'),
        context.tr('إخراج'),
      ),
      'owner' => (
        context.tr('تسليم المجموعة لـ{0}؟', [name]),
        context.tr('هيبقى هو اللي بيديرها، وإنت هتبقى مساعد.'),
        context.tr('تسليم'),
      ),
      _ => null,
    };
    if (question != null &&
        !await _confirmAction(context, question.$1, question.$2, question.$3)) {
      return;
    }
    if (mounted) await act({'op': 'person', 'member': who['id'], 'act': step});
  }

  Future<void> edit() async {
    final next = await pushPage<Json>(
      context,
      (_) => _GroupForm87(widget.viewer, group: group),
      private: true,
    );
    if (next == null || !mounted) return;
    setState(() => group = _Group87(next));
    await load();
  }

  Future<void> leave() async {
    var wipe = false;
    final alone = group.people <= 1;
    final sure = await showPageDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, update) => AlertDialog(
          scrollable: true,
          title: Text(dialog.tr('الخروج من المجموعة؟')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                group.role != 'owner'
                    ? dialog.tr('تقدر ترجع تدخل بعدين.')
                    : alone
                    ? dialog.tr('مفيش حد غيرك، فالمجموعة هتتحذف.')
                    : dialog.tr(
                        'المجموعة هتكمل، وهيديرها مساعد أو أقدم عضو فيها.',
                      ),
                style: const TextStyle(height: 1.6),
              ),
              if (!alone)
                CheckboxListTile(
                  key: const ValueKey('leave87-wipe'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: wipe,
                  title: Text(dialog.tr('امسح كلامي منها كمان')),
                  onChanged: (value) => update(() => wipe = value == true),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => closePage(dialog, false),
              child: Text(dialog.tr('إلغاء')),
            ),
            FilledButton(
              key: const ValueKey('leave87-sure'),
              onPressed: () => closePage(dialog, true),
              child: Text(dialog.tr('خروج')),
            ),
          ],
        ),
      ),
    );
    if (sure != true || !mounted) return;
    if (await act({'op': 'leave', if (wipe) 'wipe': true}) != null && mounted) {
      finishPage(context, true);
    }
  }

  Future<void> end() async {
    if (!await _confirmAction(
          context,
          context.tr('إنهاء المجموعة؟'),
          context.tr('المجموعة وكل كلامها هيتحذفوا من عند الكل. مفيش رجوع.'),
          context.tr('إنهاء المجموعة'),
        ) ||
        !mounted) {
      return;
    }
    if (await act({'op': 'end'}) != null && mounted) finishPage(context, true);
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 6),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    ),
  );

  Widget _person(Json who) {
    final c = Theme.of(context).colorScheme;
    final role = who['role'], self = who['id'] == widget.viewer;
    final owner = group.role == 'owner';
    final steps = <(String, String)>[
      if (!self && group.runs) ...[
        if (owner && role == 'member') ('helper', context.tr('خلّيه مساعد')),
        if (owner && role == 'helper') ('member', context.tr('شيل المساعدة')),
        if (owner && _inside(who)) ('owner', context.tr('سلّمه المجموعة')),
        if (role == 'member' || owner && role == 'helper')
          ('out', context.tr('إخراج من المجموعة')),
        if (role == 'out') ('return', context.tr('اسمح له يرجع')),
      ],
    ];
    return ListTile(
      key: ValueKey('person87-${who['id']}'),
      contentPadding: EdgeInsets.zero,
      leading: PersonaAvatar(index: who['avatar'] as int, size: 42),
      title: Text(
        self ? context.tr('{0} (إنت)', [who['name']]) : who['name'] as String,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: switch (role) {
        'owner' => Text(context.tr('بيدير المجموعة')),
        'helper' => Text(context.tr('مساعد')),
        'out' => Text(context.tr('خرج بقرار الإدارة')),
        _ => null,
      },
      trailing: role == 'asked'
          ? Wrap(
              spacing: 2,
              children: [
                TextButton(
                  key: ValueKey('refuse87-${who['id']}'),
                  onPressed: busy ? null : () => person(who, 'refuse'),
                  child: Text(
                    context.tr('رفض'),
                    style: TextStyle(color: c.onSurfaceVariant),
                  ),
                ),
                FilledButton(
                  key: ValueKey('accept87-${who['id']}'),
                  onPressed: busy ? null : () => person(who, 'accept'),
                  child: Text(context.tr('قبول')),
                ),
              ],
            )
          : steps.isEmpty
          ? null
          : PopupMenuButton<String>(
              key: ValueKey('steps87-${who['id']}'),
              enabled: !busy,
              tooltip: context.tr('عرض القائمة'),
              onSelected: (step) => person(who, step),
              itemBuilder: (_) => [
                for (final (step, label) in steps)
                  PopupMenuItem(
                    key: ValueKey('step87-$step'),
                    value: step,
                    child: Text(label),
                  ),
              ],
            ),
      onTap: self ? null : () => _openFace87(context, ref, who['id'] as String),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    if (s.me?.id != widget.viewer) return const Scaffold();
    final c = Theme.of(context).colorScheme;
    final rows = people ?? const <Json>[];
    final asked = rows.where((p) => p['role'] == 'asked').toList();
    final out = rows.where((p) => p['role'] == 'out').toList();
    return Scaffold(
      key: const ValueKey('info87'),
      appBar: AppBar(
        title: Text(context.tr('عن المجموعة')),
        actions: [
          if (group.role == 'owner')
            IconButton(
              key: const ValueKey('info87-edit'),
              tooltip: context.tr('تعديل المجموعة'),
              onPressed: busy ? null : edit,
              icon: const Icon(Icons.edit_outlined),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                if (busy) const LinearProgressIndicator(minHeight: 2),
                const SizedBox(height: 8),
                Center(child: _Mark87(group.mark, size: 76)),
                const SizedBox(height: 10),
                Text(
                  group.name,
                  textAlign: TextAlign.center,
                  textDirection: contentDirection(group.name, null),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  '${topics[group.topic]!.label} · '
                  '${group.open ? context.tr('أي عضو يدخل') : context.tr('الدخول بموافقة')}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Text(
                  group.about,
                  textAlign: TextAlign.center,
                  textDirection: contentDirection(group.about, null),
                  style: const TextStyle(fontSize: 16, height: 1.7),
                ),
                const SizedBox(height: 14),
                FilledButton.tonalIcon(
                  key: const ValueKey('info87-share'),
                  onPressed: group.stopped
                      ? null
                      : () => _shareResource(context, 'group', group.id),
                  icon: const Icon(Icons.link_rounded),
                  label: Text(context.tr('انسخ لينك المجموعة')),
                ),
                SwitchListTile(
                  key: const ValueKey('info87-quiet'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('كتم المجموعة')),
                  subtitle: Text(
                    context.tr('من غير علامة كلام جديد أو تنبيه بالردود.'),
                  ),
                  value: group.muted,
                  onChanged: busy
                      ? null
                      : (value) => act({'op': 'quiet', 'enabled': value}),
                ),
                const SizedBox(height: 6),
                _Rules87(group.rules),
                if (asked.isNotEmpty) ...[
                  _title(context.tr('عايزين يدخلوا')),
                  for (final who in asked) _person(who),
                ],
                _title(_peopleWords87(context, group.people)),
                if (people == null && !busy)
                  TextButton(
                    onPressed: load,
                    child: Text(context.tr('إعادة المحاولة')),
                  ),
                for (final who in rows)
                  if (_inside(who)) _person(who),
                if (out.isNotEmpty) ...[
                  _title(context.tr('اتخرجوا من المجموعة')),
                  for (final who in out) _person(who),
                ],
                const Divider(height: 34),
                ListTile(
                  key: const ValueKey('info87-leave'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.logout_rounded),
                  title: Text(context.tr('الخروج من المجموعة')),
                  onTap: busy ? null : leave,
                ),
                if (group.role == 'owner')
                  ListTile(
                    key: const ValueKey('info87-end'),
                    contentPadding: EdgeInsets.zero,
                    iconColor: c.error,
                    textColor: c.error,
                    leading: const Icon(Icons.delete_outline_rounded),
                    title: Text(context.tr('إنهاء المجموعة')),
                    onTap: busy ? null : end,
                  )
                else
                  ListTile(
                    key: const ValueKey('info87-report'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.flag_outlined),
                    title: Text(context.tr('إبلاغ عن المجموعة')),
                    onTap: busy
                        ? null
                        : () => _reportGroup87(context, ref, group.id),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
