part of 'network.dart';

// The people a member has met, and the card others meet them by.

Future<void> _openMet88(BuildContext context, {bool came = false}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final me = scope.read(liveProvider).me;
  if (me == null || scope.read(_playground) != null) return;
  await pushPage<void>(
    context,
    (_) => _Met88(me.id, came: came),
    private: true,
  );
}

/// The way in from Explore, with what waits there.
class _MetDoor88 extends ConsumerWidget {
  const _MetDoor88();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final asked = ref.watch(liveProvider.select(_meetAsked88));
    final told = ref.watch(liveProvider.select(_meetTold88));
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const ValueKey('met88-door'),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 6, 10, 6),
        leading: Badge(
          isLabelVisible: asked + told > 0,
          smallSize: 10,
          child: const ClipRRect(
            borderRadius: BorderRadius.all(Radius.circular(13)),
            child: SizedBox.square(
              dimension: 44,
              child: FogScene(glimpse: Glimpse(sky: 0), ghost: 36),
            ),
          ),
        ),
        title: Text(
          context.tr('ناس مبقوش غرباء'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          asked > 0
              ? context.tr('فيه غريب سألك سؤال ومستني ردّك')
              : told > 0
              ? context.tr('الغريب اللي سألته ردّ عليك')
              : context.tr('اللي قابلتهم، واللي قابلوك، وكارتك'),
          style: asked + told > 0 ? TextStyle(color: c.primary) : null,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _openMet88(context, came: asked > 0),
      ),
    );
  }
}

class _Met88 extends ConsumerStatefulWidget {
  const _Met88(this.viewer, {required this.came});
  final String viewer;
  final bool came;
  @override
  ConsumerState<_Met88> createState() => _MetState88();
}

class _MetState88 extends ConsumerState<_Met88> {
  late bool came = widget.came;
  List<Json>? people;
  int? before;
  bool busy = false, failed = false;
  int epoch = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(_meetProvider88.notifier).load());
      unawaited(load());
    });
  }

  Future<void> load({bool more = false}) async {
    final run = ++epoch;
    setState(() {
      busy = true;
      failed = false;
      if (!more) people = null;
    });
    try {
      final data = await ref.read(_meetProvider88.notifier).ask({
        'op': 'list',
        'who': came ? 'came' : 'met',
        if (more && before != null) 'before': before,
      });
      if (!mounted || run != epoch) return;
      setState(() {
        people = [...?people, ..._tieItems(data['people'])];
        before = data['next'] as int?;
      });
    } on Object {
      if (mounted && run == epoch) setState(() => failed = true);
    } finally {
      if (mounted && run == epoch) setState(() => busy = false);
    }
  }

  Future<void> open(Json row) async {
    await _openMeeting88(context, row['id'] as String);
    if (!mounted) return;
    unawaited(ref.read(liveProvider.notifier)._look());
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    if (s.me?.id != widget.viewer || !_meetOn88(ref)) return const Scaffold();
    final c = Theme.of(context).colorScheme;
    final card = ref.watch(_meetProvider88)?['card'] as Json?;
    final rows = people;
    final asked = _meetAsked88(s), told = _meetTold88(s);
    Widget tab(bool value, String label, int news) => ChoiceChip(
      key: ValueKey(value ? 'met88-came' : 'met88-met'),
      showCheckmark: false,
      selected: came == value,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          if (news > 0) ...[
            const SizedBox(width: 6),
            Badge(
              label: Text(
                MaterialLocalizations.of(context).formatDecimal(news),
              ),
            ),
          ],
        ],
      ),
      onSelected: (_) {
        if (came == value) return;
        setState(() => came = value);
        unawaited(load());
      },
    );
    return Scaffold(
      key: const ValueKey('met88'),
      appBar: AppBar(title: Text(context.tr('ناس مبقوش غرباء'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              children: [
                if (card != null) _CardDoor88(card),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    tab(false, context.tr('قابلتهم'), told),
                    tab(true, context.tr('قابلوك'), asked),
                  ],
                ),
                const SizedBox(height: 10),
                if (came && card != null && card['met'] != 0) ...[
                  _MirrorDoor89(card),
                  const SizedBox(height: 12),
                ],
                if (failed)
                  TextButton(
                    onPressed: load,
                    child: Text(context.tr('إعادة المحاولة')),
                  )
                else if (rows == null)
                  const Padding(
                    padding: EdgeInsets.all(36),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 26),
                    child: Text(
                      came
                          ? (card?['open'] == true)
                                ? context.tr(
                                    'كارتك مفتوح. أول ما حد يقابلك هتلاقيه هنا.',
                                  )
                                : context.tr(
                                    'كارتك مقفول، فمحدش بيقابلك. افتحه لما تحب.',
                                  )
                          : context.tr(
                              'كل يوم بتقابل غريب واحد، وبعدها هتلاقيه هنا.',
                            ),
                      key: const ValueKey('met88-empty'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        height: 1.7,
                        fontSize: 16,
                      ),
                    ),
                  )
                else ...[
                  LayoutBuilder(
                    builder: (context, box) {
                      final scale = MediaQuery.textScalerOf(context).scale(1);
                      final columns = (box.maxWidth / (164 * scale))
                          .floor()
                          .clamp(1, 4);
                      final width =
                          (box.maxWidth - 10 * (columns - 1)) / columns;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final row in rows)
                            SizedBox(
                              width: width,
                              child: _MetTile88(
                                row: row,
                                came: came,
                                open: () => open(row),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  if (before != null)
                    TextButton(
                      key: const ValueKey('met88-more'),
                      onPressed: busy ? null : () => load(more: true),
                      child: Text(context.tr('عرض المزيد')),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetTile88 extends StatelessWidget {
  const _MetTile88({required this.row, required this.came, required this.open});
  final Json row;
  final bool came;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final person = row['person'] as Json;
    final sky = Look.colors[Look.of(person['avatar'] as int).shownSky];
    final waits = row['asked'] == true && row['answered'] != true;
    final (note, strong) = switch ((came, waits, row['answered'] == true)) {
      (true, true, _) => (context.tr('سألك ومستني ردّك'), true),
      (false, true, _) => (context.tr('سألته ولسه ما ردّش'), false),
      (false, _, true) => (context.tr('ردّ على سؤالك'), row['fresh'] == true),
      _ => (
        came
            ? context.tr('توقّع {0} من {1} ليك', [
                _num88(row['hits']),
                _num88(row['of']),
              ])
            : row['same'] == 0
            ? context.tr('اختياراتكم مختلفة')
            : context.tr('اتفقتوا في {0} من {1}', [
                _num88(row['same']),
                _num88(row['of']),
              ]),
        false,
      ),
    };
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: strong ? c.primary : c.outlineVariant,
          width: strong ? 1.6 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('met88-${row['id']}'),
        onTap: open,
        child: Column(
          children: [
            Container(
              height: 104,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    sky.$1.withValues(alpha: .32),
                    sky.$2.withValues(alpha: .20),
                  ],
                ),
              ),
              child: PersonaAvatar(index: person['avatar'] as int, size: 78),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 11),
              child: Column(
                children: [
                  Text(
                    person['name'] as String,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    note,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: strong ? c.primary : c.onSurfaceVariant,
                      fontWeight: strong ? FontWeight.w700 : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _openMeeting88(BuildContext context, String id) async {
  if (!canOpenPage(context)) return;
  final viewer = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(liveProvider).me?.id;
  if (viewer == null) return;
  await pushPage<void>(
    context,
    (_) => _Meeting88(viewer: viewer, id: id),
    private: true,
  );
}

/// One finished meeting, seen from either side.
class _Meeting88 extends ConsumerStatefulWidget {
  const _Meeting88({required this.viewer, required this.id});
  final String viewer, id;
  @override
  ConsumerState<_Meeting88> createState() => _MeetingState88();
}

class _MeetingState88 extends ConsumerState<_Meeting88> {
  final words = TextEditingController();
  Json? meet;
  String? error;
  bool busy = false, editing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  void dispose() {
    words.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() => error = null);
    final control = ref.read(_meetProvider88.notifier);
    try {
      final reply = await control.ask({'op': 'one', 'meet': widget.id});
      control.take(reply);
      if (!mounted) return;
      setState(() => meet = reply['meet'] as Json);
      // The mark that led here is out of date now.
      unawaited(ref.read(liveProvider.notifier)._look());
    } on Object catch (e) {
      if (mounted) {
        setState(() => error = _liveError(e is CommunityError ? e.code : null));
      }
    }
  }

  Future<void> answer(String? body) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final reply = await ref.read(_meetProvider88.notifier).ask({
        'op': 'reply',
        'meet': widget.id,
        'body': body == null ? null : screenDemoText(body),
      });
      if (!mounted) return;
      setState(() {
        busy = editing = false;
        meet = reply['meet'] as Json;
        words.clear();
      });
      if (reply['care'] == true) {
        ref.read(liveProvider.notifier).careOffer.value = true;
      }
    } on CommunityError catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = _liveError(e.code);
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          busy = false;
          error = _liveError(null);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(liveProvider.select((s) => s.me?.id)) != widget.viewer) {
      return const Scaffold();
    }
    final c = Theme.of(context).colorScheme;
    final now = meet;
    final person = now?['person'] as Json?;
    final guest = now?['side'] == 'guest';
    final ask = now?['ask'] as Json?;
    return Scaffold(
      key: const ValueKey('meeting88'),
      appBar: AppBar(title: Text(person?['name'] as String? ?? '')),
      body: SafeArea(
        top: false,
        child: now == null
            ? Center(
                child: error == null
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(error!, textAlign: TextAlign.center),
                      ),
              )
            : ListView(
                children: [
                  SizedBox(
                    height: (MediaQuery.sizeOf(context).height * .28).clamp(
                      130.0,
                      230.0,
                    ),
                    child: Semantics(
                      image: true,
                      label: _seen88(context, now),
                      child: FogScene(
                        glimpse: _glimpse88(now),
                        ghost: (MediaQuery.sizeOf(context).height * .21).clamp(
                          100.0,
                          172.0,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _tally88(context, now, came: !guest),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 17,
                                height: 1.6,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (guest)
                              _Ask88(
                                meet: now,
                                changed: (next) => setState(() => meet = next),
                              )
                            else if (ask != null)
                              _asked(now, ask),
                            if (guest || ask != null)
                              const SizedBox(height: 14),
                            _MeetRounds88(meet: now),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  key: const ValueKey('meeting88-face'),
                                  onPressed: () => _openFace87(
                                    context,
                                    ref,
                                    person!['id'] as String,
                                  ),
                                  icon: const Icon(
                                    Icons.auto_stories_outlined,
                                    size: 19,
                                  ),
                                  label: Text(context.tr('شوف مواقفه')),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                context.tr(
                                  'لو تابعتوا بعض، تقدروا تكمّلوا في الرسائل الخاصة.',
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: c.onSurfaceVariant,
                                  height: 1.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// The question somebody asked this member, and room for one answer.
  Widget _asked(Json now, Json ask) {
    final c = Theme.of(context).colorScheme;
    final said = ask['answer'] as String?;
    final round = _tieItems(now['rounds'])[ask['round'] as int];
    final choice = context.tr(
      placeRounds69[round['scene']]!.choices[round['truth'] as int],
    );
    return Container(
      key: const ValueKey('asked88'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(
          color: said == null ? c.primary : c.outlineVariant,
          width: said == null ? 1.6 : 1,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _question88(context, ask['kind'] as int),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          Text(
            context.tr('عن اختيارك «{0}»', [choice]),
            style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
          ),
          const SizedBox(height: 10),
          if (ask['gone'] == true)
            const _Away88()
          else if (said != null && !editing) ...[
            _Answer88(meet: now, words: said),
            Wrap(
              children: [
                TextButton(
                  key: const ValueKey('asked88-edit'),
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          editing = true;
                          words.text = said;
                        }),
                  child: Text(context.tr('تعديل')),
                ),
                TextButton(
                  key: const ValueKey('asked88-remove'),
                  onPressed: busy ? null : () => answer(null),
                  child: Text(context.tr('اسحب الردّ')),
                ),
              ],
            ),
          ] else ...[
            TextField(
              key: const ValueKey('asked88-words'),
              controller: words,
              enabled: !busy,
              minLines: 2,
              maxLines: 6,
              maxLength: _replyMost88,
              decoration: InputDecoration(
                hintText: context.tr('احكيله بكلامك. هو بس اللي هيشوف ردّك.'),
              ),
              onChanged: (_) => setState(() => error = null),
            ),
            const SizedBox(height: 6),
            FilledButton(
              key: const ValueKey('asked88-send'),
              onPressed: busy || words.text.trim().isEmpty
                  ? null
                  : () => answer(words.text),
              child: Text(context.tr('ابعت الردّ')),
            ),
          ],
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(error!, style: TextStyle(color: c.error)),
              ),
            ),
        ],
      ),
    );
  }
}

class _CardDoor88 extends StatelessWidget {
  const _CardDoor88(this.card);
  final Json card;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final open = card['open'] == true;
    final count = (card['picks'] as List).length;
    return Material(
      color: open ? c.primaryContainer.withValues(alpha: .5) : c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: open ? Colors.transparent : c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const ValueKey('card88-door'),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 4, 10, 4),
        leading: Icon(
          open ? Icons.door_front_door_outlined : Icons.lock_outline_rounded,
          color: c.primary,
        ),
        title: Text(
          context.tr('كارتك للغرباء'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          open && card['met'] == 0
              ? context.tr('مفتوح · فيه {0} مواقف · لسه محدش قابلك', [
                  _num88(count),
                ])
              : open
              ? context.tr('مفتوح · فيه {0} مواقف · قابلك {1}', [
                  _num88(count),
                  _num88(card['met']),
                ])
              : count >= _rounds88
              ? context.tr('جاهز ومقفول. افتحه عشان حد يقابلك.')
              : context.tr('جاوب على ٣ مواقف عشان حد يقابلك.'),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _openCard88(context),
      ),
    );
  }
}

Future<void> _openCard88(BuildContext context) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final me = scope.read(liveProvider).me;
  if (me == null || scope.read(_playground) != null) return;
  await pushPage<void>(context, (_) => _Card88(me.id), private: true);
}

/// The answers others meet this member by. Each is the member's own to change,
/// explain or take off, and the whole card opens and closes with one switch.
class _Card88 extends ConsumerStatefulWidget {
  const _Card88(this.viewer);
  final String viewer;
  @override
  ConsumerState<_Card88> createState() => _CardState88();
}

class _CardState88 extends ConsumerState<_Card88> {
  bool busy = false;

  /// Answers from "If you were me" that could join the card in one tap.
  int earlier = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(_meetProvider88.notifier).load());
      unawaited(_older());
    });
  }

  Future<void> _older() async {
    try {
      final reply = await ref.read(_meetProvider88.notifier).ask({
        'op': 'earlier',
      });
      if (mounted) setState(() => earlier = reply['earlier'] as int? ?? 0);
    } on Object {
      // Only a shortcut. The card works without it.
    }
  }

  Future<void> bring() async {
    if (busy) return;
    setState(() => busy = true);
    final done = await _meetTry88(context, ref, {'op': 'bring'});
    if (!mounted) return;
    setState(() {
      busy = false;
      if (done != null) earlier = 0;
    });
  }

  Future<void> act(Json fields) async {
    if (busy) return;
    setState(() => busy = true);
    await _meetTry88(context, ref, fields);
    if (mounted) setState(() => busy = false);
  }

  Future<void> edit(String scene, {Json? pick}) => showPageSheet<void>(
    context: context,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _PickSheet88(scene: scene, pick: pick),
  );

  /// The next situation from the team that is not on the card yet.
  void add(List<Json> picks) {
    final used = {for (final p in picks) p['scene']};
    final all = displayMessages.code == 'ar'
        ? [...starterRounds69.keys, ...officialRounds75.keys]
        : starterRounds69.keys.toList();
    final free = all.where((id) => !used.contains(id)).toList();
    if (free.isEmpty) {
      notice(context, context.tr('جاوبت على كل المواقف المتاحة.'));
      return;
    }
    edit(free[math.Random().nextInt(math.min(free.length, 24))]);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final me = s.me;
    if (me?.id != widget.viewer || !_meetOn88(ref)) return const Scaffold();
    final c = Theme.of(context).colorScheme;
    final card = ref.watch(_meetProvider88)?['card'] as Json?;
    final picks = _tieItems(
      card?['picks'],
    ).where((p) => placeRounds69.containsKey(p['scene'])).toList();
    final ready = picks.length >= _rounds88;
    return Scaffold(
      key: const ValueKey('card88'),
      appBar: AppBar(title: Text(context.tr('كارتك للغرباء'))),
      body: SafeArea(
        child: card == null
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
                    children: [
                      Text(
                        context.tr(
                          'كل واحد بيقابلك بيشوف ٣ مواقف من دول ويحاول يعرف اخترت إيه. لقبك بيظهر له في الآخر بس.',
                        ),
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          height: 1.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        key: const ValueKey('card88-open'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          context.tr('خلّي الغرباء يقابلوني'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          ready
                              ? context.tr('تقدر تقفله في أي وقت.')
                              : context.tr('محتاج ٣ مواقف على الأقل.'),
                        ),
                        value: card['open'] == true,
                        onChanged: busy || !ready && card['open'] != true
                            ? null
                            : (value) => act({'op': 'open', 'enabled': value}),
                      ),
                      if (ready) ...[
                        const SizedBox(height: 4),
                        FilledButton.tonalIcon(
                          key: const ValueKey('card88-share'),
                          onPressed: () => _sendMeet88(context, me!, picks),
                          icon: const Icon(Icons.send_rounded),
                          label: Text(context.tr('خلّي صاحبك يحاول يعرفك')),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            context.tr(
                              'اللينك فيه ٣ من إجاباتك وشكل شخصيتك، من غير لقبك أو كلامك. يقدر يجرّبه قبل ما يعمل حساب.',
                            ),
                            style: TextStyle(
                              fontSize: 13.5,
                              color: c.onSurfaceVariant,
                              height: 1.6,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (card['met'] != 0) ...[
                        _MirrorDoor89(card),
                        const SizedBox(height: 12),
                      ],
                      if (earlier > 0) ...[
                        _Earlier89(count: earlier, bring: busy ? null : bring),
                        const SizedBox(height: 12),
                      ],
                      for (final pick in picks)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _pick(pick),
                        ),
                      if (picks.length < 24)
                        OutlinedButton.icon(
                          key: const ValueKey('card88-add'),
                          onPressed: busy ? null : () => add(picks),
                          icon: const Icon(Icons.add_rounded),
                          label: Text(context.tr('جاوب على موقف جديد')),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _pick(Json pick) {
    final c = Theme.of(context).colorScheme;
    final scene = pick['scene'] as String, question = placeRounds69[scene]!;
    final why = pick['why'] as String?;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('card88-pick-$scene'),
        onTap: () => edit(scene, pick: pick),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(15, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(question.prompt),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        height: 1.55,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr(question.choices[pick['vote'] as int]),
                      style: const TextStyle(
                        fontSize: 16.5,
                        height: 1.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      why ?? context.tr('زوّد «ليه» عشان يعرفوك أكتر'),
                      style: TextStyle(
                        height: 1.55,
                        color: why == null ? c.primary : c.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('card88-remove-$scene'),
                tooltip: context.tr('شيله من الكارت'),
                onPressed: busy
                    ? null
                    : () => act({'op': 'pick', 'scene': scene, 'vote': null}),
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: c.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Earlier89 extends StatelessWidget {
  const _Earlier89({required this.count, required this.bring});
  final int count;
  final VoidCallback? bring;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('earlier89'),
      padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
      decoration: BoxDecoration(
        color: c.primaryContainer.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('إجاباتك القديمة في «لو كنت مكاني»: {0}', [
              _num88(count),
            ]),
            style: const TextStyle(height: 1.6, fontWeight: FontWeight.w700),
          ),
          Text(
            context.tr(
              'اختيارك بس هو اللي بيتنقل، من غير الكلام اللي كتبته هناك.',
            ),
            style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
          ),
          const SizedBox(height: 8),
          FilledButton.tonal(
            key: const ValueKey('earlier89-bring'),
            onPressed: bring,
            child: Text(context.tr('حطّهم على الكارت')),
          ),
        ],
      ),
    );
  }
}

class _PickSheet88 extends ConsumerStatefulWidget {
  const _PickSheet88({required this.scene, this.pick});
  final String scene;
  final Json? pick;
  @override
  ConsumerState<_PickSheet88> createState() => _PickSheetState88();
}

class _PickSheetState88 extends ConsumerState<_PickSheet88> {
  late final why = TextEditingController(text: widget.pick?['why'] as String?);
  late int? vote = widget.pick?['vote'] as int?;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    why.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || vote == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    final control = ref.read(_meetProvider88.notifier);
    try {
      final words = why.text.trim();
      final reply = await control.ask({
        'op': 'pick',
        'scene': widget.scene,
        'vote': vote,
        'why': words.isEmpty ? null : screenDemoText(words),
      });
      control.take(reply);
      if (mounted) closePage<void>(context);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = _liveError(e is CommunityError ? e.code : null);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final question = placeRounds69[widget.scene]!;
    return SingleChildScrollView(
      key: const ValueKey('pick88'),
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(question.prompt),
            style: const TextStyle(
              fontSize: 17,
              height: 1.65,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _rounds88; i++) ...[
            _Option82(
              key: ValueKey('pick88-$i'),
              label: context.tr(question.choices[i]),
              selected: vote == i,
              onTap: busy ? null : () => setState(() => vote = i),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            key: const ValueKey('pick88-why'),
            controller: why,
            enabled: !busy,
            maxLength: _whyMost88,
            maxLines: 2,
            minLines: 1,
            decoration: InputDecoration(
              labelText: context.tr('ليه؟ (اختياري)'),
              hintText: context.tr('سطر واحد بيقول عنك كتير'),
            ),
          ),
          if (error != null)
            Text(error!, style: TextStyle(color: c.error, height: 1.6)),
          const SizedBox(height: 8),
          FilledButton(
            key: const ValueKey('pick88-save'),
            onPressed: busy || vote == null ? null : save,
            child: Text(context.tr('احفظ على الكارت')),
          ),
        ],
      ),
    );
  }
}

/// Sends three answers and the drawing in the link itself, for a friend who
/// may have no account. Nothing about it is stored.
Future<void> _sendMeet88(
  BuildContext context,
  Member me,
  List<Json> picks,
) async {
  final chosen = [...picks]..shuffle();
  final text = [
    context.tr('أنا مستخبي في الضباب. تعرف تعرفني من ٣ مواقف؟'),
    meetLink88(me.avatar, [
      for (final p in chosen.take(_rounds88))
        (id: p['scene'] as String, vote: p['vote'] as int),
    ]),
  ].join('\n');
  if (canSend82 && await send82(text)) return;
  if (context.mounted) await _copy75(context, text);
}

/// After playing, before joining.
class _Played88 extends StatelessWidget {
  const _Played88();

  @override
  Widget build(BuildContext context) => Text(
    context.tr(
      'إجاباتك مستنياك. اعمل حساب وهتبقى على كارتك، وتبعت لينكك لصاحبك.',
    ),
    key: const ValueKey('guest88-next'),
    style: TextStyle(
      color: Theme.of(context).colorScheme.onSurface,
      height: 1.7,
    ),
  );
}

/// What a friend's link shows before signing in: the fog, and a way to try.
class _GuestMeet88 extends StatelessWidget {
  const _GuestMeet88(this.link);
  final _Local88 link;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      key: const ValueKey('guest88'),
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(
            height: 150,
            child: FogScene(glimpse: Glimpse(), ghost: 118),
          ),
          ColoredBox(
            color: c.primaryContainer.withValues(alpha: .55),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.tr('صاحبك مستخبي هنا. تعرف تعرفه؟'),
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    context.tr(
                      'توقّع عمل إيه في ٣ مواقف. كل إجابة بتخفّف الضباب. من غير حساب.',
                    ),
                    style: const TextStyle(height: 1.65),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const ValueKey('guest88-start'),
                    onPressed: () => _openMeet88(context, local: link),
                    child: Text(context.tr('ابدأ')),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The answers a visitor gave before joining, put on their new card.
Future<void> _keepPlayed88(
  BuildContext context,
  WidgetRef ref,
  List<_Pick88> played,
) async {
  final control = ref.read(_meetProvider88.notifier);
  await control.load();
  for (final pick in played) {
    if (!context.mounted ||
        await _meetTry88(context, ref, {
              'op': 'pick',
              'scene': pick.scene,
              'vote': pick.vote,
            }) ==
            null) {
      return;
    }
  }
  if (context.mounted) await _openCard88(context);
}
