part of 'network.dart';

// Tonight's stranger, the page. One person a day, met from what they did in
// three situations, and then written to. The server sends an answer only after
// the guess, so the fog here is real: nothing hidden is already on the page.

const _rounds88 = 3, _whyMost88 = 140, _replyMost88 = 400;

/// The local trial has nobody to meet.
bool _meetOn88(WidgetRef ref) => _groupsOn87(ref);

/// Numbers the way the sentences around them write theirs. The Arabic zero is
/// a dot, too easy to miss beside words.
String _num88(Object? value) => displayMessages.code != 'ar'
    ? '$value'
    : value == 0
    ? 'صفر'
    : '$value'.replaceAllMapped(
        RegExp(r'\d'),
        (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
      );

int _meetAsked88(LiveState s) => s.meets88['asked'] as int? ?? 0;
int _meetTold88(LiveState s) => s.meets88['told'] as int? ?? 0;
int _meetNews88(LiveState s) => _meetAsked88(s) + _meetTold88(s);

/// Today's page: the card, the meeting, or whether somebody is waiting.
/// Null until it is read, and when this site cannot answer.
final _meetProvider88 = NotifierProvider<_MeetControl88, Json?>(
  _MeetControl88.new,
);

class _MeetControl88 extends Notifier<Json?> {
  bool _reading = false, _asked = false;
  DateTime? _next;

  @override
  Json? build() {
    ref.watch(liveProvider.select((s) => s.me?.id));
    _reading = _asked = false;
    _next = null;
    return null;
  }

  /// Waiting for the first answer, so the page can hold its place.
  bool get first => !_asked;

  Future<void> load({bool again = false}) async {
    final old = _next != null && !DateTime.now().isBefore(_next!);
    if (_reading || _asked && !again && !old) return;
    _reading = true;
    final viewer = ref.read(liveProvider).me?.id;
    Json? data;
    try {
      data = await ask({'op': 'home'});
    } on Object {
      // The rest of the page works without it. The next visit asks again.
    }
    if (!ref.mounted || ref.read(liveProvider).me?.id != viewer) return;
    _reading = false;
    _asked = true;
    if (data?['card'] is! Json) {
      state = {...?state};
      if (state!.isEmpty) state = null;
      return;
    }
    _next = DateTime.tryParse('${data!['next']}');
    state = data;
  }

  /// One request. What it says about the day or the card is kept.
  Future<Json> ask(Json fields) => ref.read(liveProvider.notifier).strangers({
    ...fields,
    if (const {'home', 'start'}.contains(fields['op']))
      'offset': DateTime.now().timeZoneOffset.inMinutes,
  });

  void take(Json reply) {
    final now = state;
    if (now == null) return;
    final meet = reply['meet'] as Json?;
    final today = (now['meet'] as Json?)?['id'];
    state = {
      ...now,
      if (reply['card'] case final Json card) 'card': card,
      if (meet != null && (today == null || today == meet['id'])) 'meet': meet,
    };
  }
}

/// Runs one request, and says in plain words why it was refused.
Future<Json?> _meetTry88(
  BuildContext context,
  WidgetRef ref,
  Json fields, {
  String? success,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final control = ref.read(_meetProvider88.notifier);
  void say(String text) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
    );
  try {
    final reply = await control.ask(fields);
    control.take(reply);
    if (context.mounted && success != null) say(success);
    return reply;
  } on Object catch (e) {
    if (context.mounted) say(_liveError(e is CommunityError ? e.code : null));
    return null;
  }
}

Glimpse _glimpse88(Json meet) {
  final look = meet['look'] as Json?, person = meet['person'] as Json?;
  return Glimpse(
    sky: look?['sky'] as int?,
    figure: look?['figure'] as int?,
    scene: look?['scene'] as int?,
    look: person?['avatar'] as int?,
  );
}

typedef _Pick88 = ({String scene, int vote, String? why});

/// Somebody the page knows without asking the server: a friend whose link was
/// opened, or a drawn example. It follows the same steps as a real meeting.
class _Local88 {
  const _Local88({
    required this.look,
    required this.picks,
    this.drawn = false,
    this.reply = false,
  });
  final int look;
  final List<_Pick88> picks;

  /// Made up by the team to try the idea, and always said to be.
  final bool drawn;

  /// The friend already played this visitor's own link.
  final bool reply;

  /// [known] holds what the member already answered elsewhere, by situation.
  Json view(
    List<int> mine,
    List<int> guess, {
    Map<String, int> known = const {},
  }) {
    final step = guess.length, done = step == picks.length;
    final face = Look.of(look);
    int count(List<int> list) => [
      for (final (i, v) in list.indexed)
        if (v == picks[i].vote) v,
    ].length;
    return {
      'id': '',
      'side': 'guest',
      'step': step,
      'of': picks.length,
      'rounds': [
        for (var i = 0; i < step; i++)
          {
            'scene': picks[i].scene,
            'truth': picks[i].vote,
            'mine': mine[i],
            'guess': guess[i],
            if (picks[i].why case final why?) 'why': why,
          },
      ],
      if (done) ...{
        'done': true,
        'person': {'avatar': look},
      } else ...{
        'scene': picks[step].scene,
        'look': {
          if (step > 0) 'sky': face.shownSky,
          if (step > 1) ...{'figure': face.figure, 'scene': face.scene},
        },
        if (known[picks[step].scene] case final own?) 'own': own,
      },
      'hits': count(guess),
      'same': count(mine),
    };
  }
}

/// Three drawn examples. Their questions exist in every language.
_Local88 _drawn88(BuildContext context, DateTime now) {
  _Pick88 pick(String scene, int vote, String why) =>
      (scene: scene, vote: vote, why: why);
  final all = [
    _Local88(
      drawn: true,
      look: const Look(figure: 2, sky: 5, scene: 1, item: 1).code,
      picks: [
        pick('friend', 1, context.tr('لو سكتّ هفضل زعلان وأنا بوصّله.')),
        pick('work', 0, context.tr('سكوتي هيبان كأني وافقت آخد الشكر.')),
        pick('trust', 2, context.tr('اللي في الصورة أهم من اللي نشرها.')),
      ],
    ),
    _Local88(
      drawn: true,
      look: const Look(figure: 3, sky: 10, scene: 5, item: 6).code,
      picks: [
        pick('street', 1, context.tr('الطابور مش بتاعي لوحدي.')),
        pick('friend', 0, context.tr('المقابلة مش هتستنى. العتاب يستنى.')),
        pick('work', 1, context.tr('يمكن عنده سبب مخلّيه ساكت.')),
      ],
    ),
    _Local88(
      drawn: true,
      look: const Look(figure: 5, sky: 4, scene: 2, item: 4).code,
      picks: [
        pick('trust', 1, context.tr('الكلام قدام الجروب بيزوّد الإحراج.')),
        pick('street', 0, context.tr('دقيقتين عندي ممكن يبقوا القطر عنده.')),
        pick('friend', 2, context.tr('مش هعرف أبقى كويس معاه وأنا متضايق.')),
      ],
    ),
  ];
  return all[now.difference(DateTime(2026, 12, 21)).inDays.abs() % all.length];
}

Future<void> _openMeet88(BuildContext context, {_Local88? local}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final viewer = scope.read(liveProvider).me?.id;
  if (viewer == null && local == null) return;
  await _detail94(context, (_) => _Meet88(viewer: viewer, local: local));
}

/// Somebody to meet today. Among people's posts this is one quiet [line], and
/// it leaves once there is nothing left to do. Explore has room for the fog.
class _Stranger88 extends ConsumerStatefulWidget {
  const _Stranger88({this.line = false});
  final bool line;
  @override
  ConsumerState<_Stranger88> createState() => _StrangerState88();
}

class _StrangerState88 extends ConsumerState<_Stranger88>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  void _load() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) unawaited(ref.read(_meetProvider88.notifier).load());
  });

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A new day may have started while the page was away.
    if (state == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(_meetProvider88);
    if (data == null) return const _DrawnDoor94();
    final meet = data['meet'] as Json?, ready = data['ready'] == true;
    if (widget.line) return _StrangerLine90(meet: meet, ready: ready);
    return meet?['done'] == true
        ? _Known88(meet!)
        : _Waiting88(meet: meet, ready: ready);
  }
}

class _StrangerLine90 extends StatelessWidget {
  const _StrangerLine90({required this.meet, required this.ready});
  final Json? meet;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final done = meet?['done'] == true;
    if (done && meet!['hello'] != null) return const _MetDoor88();
    if (meet == null && !ready) return const _DrawnDoor94();
    final c = Theme.of(context).colorScheme;
    final step = meet?['step'] as int? ?? 0;
    final person = meet?['person'] as Json?;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('stranger90-line'),
          onTap: () => done
              ? _openMeeting88(context, meet!['id'] as String)
              : _openMeet88(context),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 7, 8, 7),
            child: Row(
              children: [
                if (done)
                  PersonaAvatar(index: person!['avatar'] as int, size: 42)
                else
                  _FogFace90(
                    glimpse: meet == null ? const Glimpse() : _glimpse88(meet!),
                    size: 42,
                  ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        done
                            ? context.tr('{0} مبقاش غريب', [person!['name']])
                            : context.tr('غريب النهارده'),
                        style: const TextStyle(
                          fontSize: 15.5,
                          height: 1.45,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        done
                            ? context.tr('ابعتله أول رسالة.')
                            : step > 0
                            ? context.tr('فاضل {0} من ٣ مواقف وتعرفه.', [
                                _num88(_rounds88 - step),
                              ])
                            : context.tr('اعرفه من ٣ مواقف، وبعدها اكتبله.'),
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.5,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawnDoor94 extends StatelessWidget {
  const _DrawnDoor94();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const ValueKey('drawn94'),
        leading: const SizedBox(
          width: 42,
          height: 42,
          child: CharacterScene.invite(),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        title: Text(
          context.tr('غريب النهارده'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(context.tr('جرّب ٣ مواقف مع شخصية خيالية')),
        onTap: () =>
            _openMeet88(context, local: _drawn88(context, DateTime.now())),
      ),
    );
  }
}

class _Waiting88 extends ConsumerWidget {
  const _Waiting88({required this.meet, required this.ready});
  final Json? meet;
  final bool ready;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = meet?['step'] as int? ?? 0;
    final alone = meet == null && !ready;
    final (words, action) = alone
        ? (
            context.tr(
              'لسه مفيش غريب متاح ليك. جرّب الفكرة مع شخصية رسمها فريق غريب.',
            ),
            context.tr('جرّبها'),
          )
        : step > 0
        ? (
            context.tr('الضباب بدأ يخفّ. فاضل {0} من ٣ مواقف وتعرفه.', [
              _num88(_rounds88 - step),
            ]),
            context.tr('كمّل'),
          )
        : (
            context.tr(
              'فيه حد مستخبي في الضباب. توقّع هيعمل إيه في ٣ مواقف، وكل إجابة هتبيّنه أكتر.',
            ),
            context.tr('قابله'),
          );
    void open() => _openMeet88(
      context,
      local: alone ? _drawn88(context, DateTime.now()) : null,
    );
    return _FogCard88(
      key: const ValueKey('stranger88'),
      glimpse: meet == null ? const Glimpse() : _glimpse88(meet!),
      words: words,
      action: Text(action),
      button: const ValueKey('stranger88-open'),
      open: open,
    );
  }
}

/// Somebody in the fog on one side, and why to walk over on the other.
class _FogCard88 extends StatelessWidget {
  const _FogCard88({
    super.key,
    required this.words,
    required this.action,
    required this.button,
    required this.open,
    this.glimpse = const Glimpse(),
  });
  final Glimpse glimpse;
  final String words;
  final Widget action;
  final Key button;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final narrow =
        MediaQuery.sizeOf(context).width < 350 ||
        MediaQuery.textScalerOf(context).scale(16) > 21;
    return Semantics(
      container: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
          child: Stack(
            children: [
              Positioned.fill(
                child: FogScene(
                  glimpse: glimpse,
                  ghost: narrow ? 104 : 142,
                  // The words start on one side, and the ghost stands on the
                  // other.
                  at: Directionality.of(context) == TextDirection.rtl
                      ? const Alignment(-.86, .1)
                      : const Alignment(.86, .1),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.centerStart,
                        end: AlignmentDirectional.centerEnd,
                        colors: [
                          Color(0xf0221e38),
                          Color(0xcc221e38),
                          Color(0x00221e38),
                        ],
                        stops: [0, .5, .8],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  16,
                  14,
                  narrow ? 64 : 132,
                  14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('غريب النهارده'),
                      style: const TextStyle(
                        color: Color(0xffffd8aa),
                        fontSize: 18,
                        height: 1.4,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      words,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      key: button,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xffffd8aa),
                        foregroundColor: const Color(0xff2b2140),
                        minimumSize: const Size(96, 44),
                      ),
                      onPressed: open,
                      child: action,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The day's stranger, once the fog is gone.
class _Known88 extends StatelessWidget {
  const _Known88(this.meet);
  final Json meet;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final person = meet['person'] as Json;
    return Material(
      key: const ValueKey('stranger88-known'),
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 4, 8, 4),
        leading: PersonaAvatar(index: person['avatar'] as int, size: 48),
        title: Text(
          context.tr('{0} مبقاش غريب', [person['name']]),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          meet['hello'] == null
              ? context.tr('ابعتله أول رسالة.')
              : meet['talk'] == true
              ? context.tr('المحادثة بقت مفتوحة بينكم.')
              : context.tr('رسالتك وصلت. غريب جديد هيستناك بكرة.'),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _openMeeting88(context, meet['id'] as String),
      ),
    );
  }
}

String _tally88(BuildContext context, Json meet, {bool came = false}) {
  final apart = meet['same'] == 0;
  final n = [
    _num88(meet['hits']),
    _num88(meet['of']),
    if (!apart) _num88(meet['same']),
  ];
  return switch ((came, apart)) {
    (true, true) => context.tr(
      'قابلك وتوقّع {0} من {1} · اختياراتكم مختلفة',
      n,
    ),
    (true, false) => context.tr('قابلك وتوقّع {0} من {1} · اتفقتوا في {2}', n),
    (false, true) => context.tr('توقّعت {0} من {1} · اختياراتكم مختلفة', n),
    (false, false) => context.tr('توقّعت {0} من {1} · اتفقتوا في {2}', n),
  };
}

class _Meet88 extends ConsumerStatefulWidget {
  const _Meet88({required this.viewer, this.local});

  /// Nobody yet, for a visitor who opened a friend's link.
  final String? viewer;
  final _Local88? local;
  @override
  ConsumerState<_Meet88> createState() => _MeetState88();
}

class _MeetState88 extends ConsumerState<_Meet88> {
  final scroll = ScrollController();
  final _mine = <int>[], _guess = <int>[];
  Map<String, int> _known = const {};
  Json? meet;
  int? mine, guess;

  /// The answer just learned stays on the page until the visitor moves on.
  bool showing = false, busy = false;
  String? error;

  _Local88? get local => widget.local;

  @override
  void initState() {
    super.initState();
    if (local != null) {
      _recall();
      if (widget.viewer != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => unawaited(ref.read(_meetProvider88.notifier).load()),
        );
      }
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => start());
    }
  }

  /// A friend who sent a link gets one back about the same situations, and
  /// should not have to answer them again.
  void _recall() {
    final card = ref.read(_meetProvider88)?['card'] as Json?;
    _known = {
      for (final p in _tieItems(card?['picks']))
        p['scene'] as String: p['vote'] as int,
    };
    meet = local!.view(_mine, _guess, known: _known);
    mine = meet!['own'] as int?;
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> start() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final control = ref.read(_meetProvider88.notifier);
    try {
      final reply = await control.ask({'op': 'start'});
      control.take(reply);
      if (!mounted) return;
      setState(() {
        busy = false;
        meet = reply['meet'] as Json;
        mine = meet!['own'] as int?;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = _liveError(e is CommunityError ? e.code : null);
      });
      // Somebody else may have met them a moment ago.
      unawaited(control.load(again: true));
    }
  }

  Future<void> choose(int vote) async {
    if (busy || showing || meet == null) return;
    if (mine == null) {
      setState(() => mine = vote);
      return;
    }
    setState(() {
      guess = vote;
      busy = true;
      error = null;
    });
    if (local != null) {
      _mine.add(mine!);
      _guess.add(vote);
      return _learn(local!.view(_mine, _guess, known: _known));
    }
    final control = ref.read(_meetProvider88.notifier);
    try {
      final reply = await control.ask({
        'op': 'play',
        'meet': meet!['id'],
        'round': meet!['step'],
        'mine': mine,
        'guess': vote,
      });
      control.take(reply);
      if (mounted) _learn(reply['meet'] as Json);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        guess = null;
        error = _liveError(e is CommunityError ? e.code : null);
      });
    }
  }

  void _learn(Json next) {
    setState(() {
      busy = false;
      showing = true;
      meet = next;
    });
    // The fog is at the top, and it has just moved.
    if (scroll.hasClients && scroll.offset > 0) {
      if (MediaQuery.disableAnimationsOf(context)) {
        scroll.jumpTo(0);
      } else {
        unawaited(
          scroll.animateTo(
            0,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    }
  }

  void next() {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      showing = false;
      guess = null;
      mine = meet!['own'] as int?;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    if (s.me?.id != widget.viewer) return const Scaffold();
    ref.listen(_meetProvider88, (_, _) {
      // The card came in after the page. Whoever already began stays put.
      if (local != null && _mine.isEmpty && mine == null) setState(_recall);
    });
    final now = meet;
    final size = MediaQuery.sizeOf(context);
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final beside = size.width >= 760 && !large;
    final tall = beside
        ? double.infinity
        : (size.height * .275).clamp(large ? 120.0 : 140.0, 250.0);
    final fog = Semantics(
      image: true,
      liveRegion: true,
      label: _seen88(context, now),
      child: FogScene(
        key: const ValueKey('fog88'),
        drift: true,
        glimpse: now == null ? const Glimpse() : _glimpse88(now),
        ghost: beside ? 250 : tall * .76,
      ),
    );
    final finished = now?['done'] == true && !showing;
    final content = now == null
        ? _starting()
        : finished
        ? _Finale88(meet: now, local: local, mine: _mine)
        : _round(now, pinned: !beside);
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: content,
        ),
      ),
    );
    return Scaffold(
      key: const ValueKey('meet88'),
      appBar: AppBar(
        title: Text(
          local == null || local!.drawn
              ? context.tr('غريب النهارده')
              : context.tr('حد مستنيك تعرفه'),
        ),
      ),
      // Always in reach on a phone, however long the answer above it is.
      bottomNavigationBar: showing && !beside
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: _onward(now!),
              ),
            )
          : null,
      body: SafeArea(
        top: false,
        child: beside
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 5, child: fog),
                  Expanded(
                    flex: 6,
                    child: Center(
                      child: SingleChildScrollView(
                        controller: scroll,
                        child: body,
                      ),
                    ),
                  ),
                ],
              )
            : SingleChildScrollView(
                key: const ValueKey('meet88-page'),
                controller: scroll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: tall, child: fog),
                    body,
                  ],
                ),
              ),
      ),
    );
  }

  Widget _starting() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: error == null
          ? const CircularProgressIndicator()
          : Column(
              children: [
                Text(
                  error!,
                  key: const ValueKey('meet88-error'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(height: 1.6),
                ),
                TextButton(
                  onPressed: start,
                  child: Text(context.tr('إعادة المحاولة')),
                ),
              ],
            ),
    ),
  );

  Widget _onward(Json now) => FilledButton(
    key: const ValueKey('meet88-next'),
    style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
    onPressed: next,
    child: Text(
      now['done'] == true
          ? context.tr('شوف هو مين')
          : context.tr('الموقف اللي بعده'),
    ),
  );

  Widget _round(Json now, {required bool pinned}) {
    final c = Theme.of(context).colorScheme;
    final rounds = _tieItems(now['rounds']);
    // While showing an answer the page is still on the round it belongs to.
    final at = showing ? rounds.length - 1 : now['step'] as int;
    final of = now['of'] as int;
    final scene = showing
        ? rounds.last['scene'] as String
        : now['scene'] as String;
    final question = placeRounds69[scene];
    if (question == null) return const SizedBox.shrink();
    final truth = showing ? rounds.last['truth'] as int : null;
    final right = truth != null && truth == guess;
    final prompt = context.tr(question.prompt);
    final heading = !showing
        ? mine == null
              ? context.tr('إنت تعمل إيه؟')
              : context.tr('وتفتكر هو عمل إيه؟')
        : right
        ? context.tr('عرفته!')
        : context.tr('فاجئك.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (local?.drawn == true)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              context.tr('شخصية خيالية من فريق غريب، عشان تجرّب الفكرة.'),
              key: const ValueKey('meet88-drawn'),
              textAlign: TextAlign.center,
              style: TextStyle(color: c.onSurfaceVariant),
            ),
          ),
        Semantics(
          label: context.tr('موقف {0} من {1}', [_num88(at + 1), _num88(of)]),
          child: Row(
            children: [
              for (var i = 0; i < of; i++)
                Expanded(
                  child: Container(
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i <= at ? c.primary : c.outlineVariant,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          prompt,
          key: const ValueKey('meet88-prompt'),
          textDirection: contentDirection(prompt, null),
          style: const TextStyle(
            fontSize: 18,
            height: 1.65,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            heading,
            key: const ValueKey('meet88-heading'),
            style: TextStyle(
              fontSize: 17,
              height: 1.5,
              fontWeight: FontWeight.w800,
              color: c.primary,
            ),
          ),
        ),
        if (showing)
          Text(switch ((right, rounds.last['mine'] == truth)) {
            (true, true) => context.tr('توقّعت صح، واخترتوا نفس التصرّف.'),
            (true, false) => context.tr('توقّعت صح، واختيارك كان مختلف.'),
            (false, true) => context.tr(
              'اتّفقتوا في التصرّف، رغم إن توقّعك كان مختلف.',
            ),
            (false, false) => context.tr(
              'اختيارك وتوقّعك الاتنين مختلفين عن تصرّفه.',
            ),
          }, style: TextStyle(color: c.onSurfaceVariant, height: 1.6))
        else if (at == 0 &&
            local == null &&
            (mine == null || now['own'] != null))
          Text(
            context.tr(
              'بعد ما تخلّص، هو كمان هيشوف لقبك واختياراتك في نفس المواقف.',
            ),
            key: const ValueKey('meet88-fair'),
            style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
          ),
        const SizedBox(height: 10),
        for (var i = 0; i < _rounds88; i++)
          // Once the answer is known, only what somebody chose is left.
          if (truth == null || truth == i || mine == i || guess == i)
            _Choice88(
              key: ValueKey('meet88-option-$i'),
              label: context.tr(question.choices[i]),
              mine: mine == i,
              guess: guess == i,
              truth: truth == i,
              open: truth == null,
              busy: busy && guess == i,
              onTap: showing || busy ? null : () => choose(i),
            ),
        if (!showing && mine != null && now['own'] == null && guess == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('meet88-mine'),
              onPressed: () => setState(() => mine = null),
              child: Text(context.tr('غيّر اختيارك')),
            ),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(error!, style: TextStyle(color: c.error)),
            ),
          ),
        if (showing) ...[
          if (rounds.last['why'] case final String why)
            _Why88(why, quiet: local != null, meet: now, part: at),
          if (!pinned) ...[const SizedBox(height: 14), _onward(now)],
        ],
      ],
    );
  }
}

String _seen88(BuildContext context, Json? meet) {
  if (meet == null) return context.tr('حد واقف في الضباب');
  final g = _glimpse88(meet);
  final look = g.look == null ? null : Look.of(g.look!);
  final sky = look?.shownSky ?? g.sky, scene = look?.scene ?? g.scene ?? 0;
  if (sky == null) return context.tr('حد واقف في الضباب');
  return _listed91(context, [
    look == null ? context.tr('الضباب بيخفّ') : context.tr('الضباب راح خالص'),
    context.tr(Look.skyNames[sky]),
    if (scene > 0) context.tr(Look.sceneNames[scene]),
    if (look != null && look.item > 0) context.tr(Look.itemNames[look.item]),
  ]);
}

/// One thing somebody could do, and who did it. The marks are words as well as
/// colours.
class _Choice88 extends StatelessWidget {
  const _Choice88({
    super.key,
    required this.label,
    required this.mine,
    required this.guess,
    required this.truth,
    required this.open,
    required this.onTap,
    this.busy = false,
  });
  final String label;
  final bool mine, guess, truth, open, busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget mark(String text, IconData icon, Color back, Color ink) => Container(
      padding: const EdgeInsetsDirectional.fromSTEB(7, 2, 9, 2),
      decoration: BoxDecoration(
        color: back,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: ink),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: ink,
              fontSize: 13,
              height: 1.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    final marks = [
      if (truth)
        mark(
          context.tr('ده اللي عمله'),
          Icons.visibility_rounded,
          c.primary,
          c.onPrimary,
        ),
      if (mine)
        mark(
          context.tr('إنت'),
          Icons.person_rounded,
          c.secondaryContainer,
          c.onSecondaryContainer,
        ),
      if (guess && !open)
        mark(
          context.tr('توقّعك'),
          truth ? Icons.check_rounded : Icons.close_rounded,
          c.surfaceContainerHighest,
          c.onSurface,
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Semantics(
        button: onTap != null,
        child: Material(
          color: truth ? c.primaryContainer : c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: truth || busy ? c.primary : c.outlineVariant,
              width: truth || busy ? 1.8 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 11,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      label,
                      textDirection: contentDirection(label, null),
                      style: TextStyle(
                        fontSize: 16.5,
                        height: 1.45,
                        color: truth ? c.onPrimaryContainer : c.onSurface,
                        fontWeight: truth ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                    if (marks.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Wrap(spacing: 6, runSpacing: 5, children: marks),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Words reported on this page, by meeting and part. The server keeps them
/// away from the next answer on.
final _gone88 = NotifierProvider<_Gone88, Set<String>>(_Gone88.new);

class _Gone88 extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(liveProvider.select((s) => s.me?.id));
    return const {};
  }

  void add(String words) => state = {...state, words};
}

class _Away88 extends StatelessWidget {
  const _Away88();

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('gone88'),
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      context.tr('الكلام ده مبقاش متاح.'),
      style: TextStyle(
        height: 1.6,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

/// The person's own reason, with a way to report it.
class _Why88 extends ConsumerWidget {
  const _Why88(
    this.words, {
    required this.quiet,
    this.own = false,
    this.meet,
    this.part,
  });
  final String words;

  /// Nothing to report: a drawn example, a friend's link, or one's own words.
  final bool quiet;
  final bool own;
  final Json? meet;
  final int? part;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    if (ref.watch(_gone88).contains('${meet?['id']}:$part')) {
      return const _Away88();
    }
    return Container(
      key: ValueKey('why88-$part'),
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 10),
      decoration: BoxDecoration(
        color: c.secondaryContainer.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  own ? context.tr('ليه؟ بكلامك') : context.tr('ليه؟ بكلامه'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: c.onSurfaceVariant,
                  ),
                ),
                _MessageWords(
                  id: 'why88-${meet?['id']}-$part',
                  body: words,
                  locked: false,
                  style: TextStyle(
                    fontSize: 16.5,
                    height: 1.6,
                    color: c.onSurface,
                  ),
                ),
              ],
            ),
          ),
          if (!quiet)
            IconButton(
              key: ValueKey('why88-flag-$part'),
              visualDensity: VisualDensity.compact,
              tooltip: context.tr('إبلاغ'),
              onPressed: () => _reportMeet88(context, ref, meet!, part!),
              icon: Icon(
                Icons.flag_outlined,
                size: 19,
                color: c.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

/// [part] is a round's number, 'hello' for a first message, or 'answer'.
Future<void> _reportMeet88(
  BuildContext context,
  WidgetRef ref,
  Json meet,
  Object part,
) async {
  final reason = await showPageDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(dialog.tr('إبلاغ عن الكلام ده')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            dialog.tr('هيوصل للإدارة، وهيختفي من عندك. مش هنقول مين بلّغ.'),
            style: const TextStyle(height: 1.6),
          ),
          const SizedBox(height: 6),
          for (final code in _reportReasons87)
            ListTile(
              key: ValueKey('report88-$code'),
              contentPadding: EdgeInsets.zero,
              title: Text(_helpReason75(dialog, code)),
              onTap: () => closePage(dialog, code),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => closePage<String>(dialog),
          child: Text(dialog.tr('إلغاء')),
        ),
      ],
    ),
  );
  if (reason == null || !context.mounted) return;
  final gone = ref.read(_gone88.notifier);
  final sent = await _meetTry88(context, ref, {
    'op': 'report',
    'meet': meet['id'],
    'id': _newId(),
    'part': part,
    'reason': reason,
  }, success: context.tr('اتسجّل البلاغ للمراجعة.'));
  if (sent != null) gone.add('${meet['id']}:$part');
}

/// The end of a meeting: who they are, a first message, and whose turn is next.
class _Finale88 extends ConsumerWidget {
  const _Finale88({
    required this.meet,
    required this.local,
    required this.mine,
  });
  final Json meet;
  final _Local88? local;
  final List<int> mine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final person = meet['person'] as Json;
    final signed = ref.watch(liveProvider.select((s) => s.me != null));
    final card = ref.watch(_meetProvider88)?['card'] as Json?;
    final name = person['name'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            name != null
                ? context.tr('{0} مبقاش غريب', [name])
                : local?.drawn == true
                ? context.tr('كده الضباب راح')
                : context.tr('ده صاحبك اللي بعتلك اللينك'),
            key: const ValueKey('meet88-end'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 21,
              height: 1.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          _tally88(context, meet),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            height: 1.6,
            color: c.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        _Recap93(
          key: ValueKey('recap93-${meet['id']}'),
          meet: meet,
          local: local != null,
        ),
        if (local == null) ...[
          _Hello90(key: ValueKey(meet['id']), meet: meet),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('meet88-face'),
                onPressed: () =>
                    _openFace87(context, ref, person['id'] as String),
                icon: const Icon(Icons.auto_stories_outlined, size: 19),
                label: Text(context.tr('شوف مواقفه')),
              ),
              OutlinedButton.icon(
                key: const ValueKey('meet89-send'),
                onPressed: () => _sendResult89(context, meet),
                icon: Icon(
                  canSend82 ? Icons.ios_share_rounded : Icons.copy_rounded,
                  size: 19,
                ),
                label: Text(
                  canSend82
                      ? context.tr('ابعت النتيجة')
                      : context.tr('انسخ النتيجة'),
                ),
              ),
            ],
          ),
          if (card != null && card['open'] != true) ...[
            const SizedBox(height: 18),
            const _YourTurn88(),
          ],
        ] else ...[
          Text(
            local!.drawn
                ? context.tr(
                    'كده بالظبط بتقابل عضو حقيقي: غريب واحد كل يوم، وفي الآخر تكتبله أول رسالة.',
                  )
                : context.tr(
                    'اسأله بنفسك اختار كده ليه. السؤال بيعرّفك على الناس أكتر من التخمين.',
                  ),
            textAlign: TextAlign.center,
            style: const TextStyle(height: 1.7, fontSize: 16),
          ),
          const SizedBox(height: 16),
          if (!local!.drawn) ...[
            _SendBack89(meet: meet, local: local!, mine: mine),
            const SizedBox(height: 18),
          ],
        ],
        if (local != null && !signed) _JoinAfter88(local: local!, mine: mine),
        if (local != null && signed) ...[
          if (card != null && card['open'] != true)
            _YourTurn88(local: local, mine: mine)
          else
            FilledButton.tonal(
              onPressed: () => closePage<void>(context),
              child: Text(context.tr('تمام')),
            ),
        ],
      ],
    );
  }
}

/// Opening the card is the visitor's own choice, made after seeing what it is.
class _YourTurn88 extends ConsumerStatefulWidget {
  const _YourTurn88({this.local, this.mine = const []});

  /// Answers given to an example or a friend's link, not yet on the card.
  final _Local88? local;
  final List<int> mine;
  @override
  ConsumerState<_YourTurn88> createState() => _YourTurnState88();
}

class _YourTurnState88 extends ConsumerState<_YourTurn88> {
  bool busy = false;

  Future<void> open() async {
    if (busy) return;
    setState(() => busy = true);
    if (widget.local case final local?) {
      for (final (i, vote) in widget.mine.indexed) {
        if (!mounted ||
            await _meetTry88(context, ref, {
                  'op': 'pick',
                  'scene': local.picks[i].scene,
                  'vote': vote,
                }) ==
                null) {
          if (mounted) setState(() => busy = false);
          return;
        }
      }
    }
    if (!mounted) return;
    final done = await _meetTry88(context, ref, {
      'op': 'open',
      'enabled': true,
    });
    if (!mounted) return;
    setState(() => busy = false);
    if (done != null) await _openCard88(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('turn88'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.primaryContainer.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('دورك تبقى إنت الغريب'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr(
              'إجاباتك بقت على كارتك. افتحه، وكل يوم حد يحاول يعرفك منها. لقبك بيظهر له في الآخر بس، وتقدر تقفله في أي وقت.',
            ),
            style: const TextStyle(height: 1.65),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const ValueKey('turn88-open'),
            onPressed: busy ? null : open,
            child: Text(context.tr('خلّي الغرباء يقابلوني')),
          ),
        ],
      ),
    );
  }
}

/// For a visitor without an account. Their answers wait for them in this tab.
class _JoinAfter88 extends ConsumerWidget {
  const _JoinAfter88({required this.local, required this.mine});
  final _Local88 local;
  final List<int> mine;

  /// After a friend's link, answering the friend comes first.
  Widget _join({
    required Key key,
    required ButtonStyle style,
    required VoidCallback onPressed,
    required Widget child,
  }) => local.drawn
      ? FilledButton(key: key, style: style, onPressed: onPressed, child: child)
      : FilledButton.tonal(
          key: key,
          style: style,
          onPressed: onPressed,
          child: child,
        );

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!local.drawn) ...[
        Text(
          context.tr(
            'عايز تقابل غريب جديد كل يوم؟ اعمل حساب، وإجاباتك هتبقى على كارتك.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(height: 1.7, fontSize: 16),
        ),
        const SizedBox(height: 12),
      ],
      _join(
        key: const ValueKey('meet88-join'),
        style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
        onPressed: () {
          final pending = ref.read(_pending75);
          pending.played = [
            for (final (i, vote) in mine.indexed)
              (scene: local.picks[i].scene, vote: vote, why: null),
          ];
          closePage<void>(context);
          pending.done.value++;
        },
        child: Text(context.tr('اعمل شخصيتي')),
      ),
    ],
  );
}

/// Keep the original index for reporting, even when only one turn is open.
class _Recap93 extends StatefulWidget {
  const _Recap93({super.key, required this.meet, required this.local});
  final Json meet;
  final bool local;
  @override
  State<_Recap93> createState() => _RecapState93();
}

class _RecapState93 extends State<_Recap93> {
  int? selected;
  @override
  Widget build(BuildContext context) {
    final rounds = _tieItems(widget.meet['rounds']);
    final ids = [
      for (final (i, r) in rounds.indexed)
        if (placeRounds69.containsKey(r['scene'])) i,
    ];
    if (ids.isEmpty) return const SizedBox.shrink();
    bool together(int i) => rounds[i]['mine'] == rounds[i]['truth'];
    final at = ids.contains(selected)
        ? selected!
        : ids
                  .where((i) => !together(i) && rounds[i]['why'] != null)
                  .firstOrNull ??
              ids.where((i) => rounds[i]['why'] != null).firstOrNull ??
              ids.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (final i in ids)
              ChoiceChip(
                key: ValueKey('recap93-turn-$i'),
                selected: at == i,
                showCheckmark: false,
                label: Text(
                  together(i)
                      ? context.tr('{0} · اتّفقنا', [_num88(i + 1)])
                      : context.tr('{0} · اختلفنا', [_num88(i + 1)]),
                ),
                onSelected: (_) => setState(() => selected = i),
              ),
          ],
        ),
        const SizedBox(height: 6),
        _MeetRounds88(meet: widget.meet, only: at, local: widget.local),
      ],
    );
  }
}

/// The three situations side by side, for either of the two.
class _MeetRounds88 extends StatelessWidget {
  const _MeetRounds88({required this.meet, this.only, this.local = false});
  final Json meet;
  final int? only;
  final bool local;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final guest = meet['side'] == 'guest';
    Widget line(String who, String what, {bool strong = false}) => Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$who: ',
              style: TextStyle(color: c.onSurfaceVariant),
            ),
            TextSpan(
              text: what,
              style: TextStyle(
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
        style: const TextStyle(height: 1.55, fontSize: 15.5),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, r) in _tieItems(meet['rounds']).indexed)
          if (only == null || i == only)
            if (placeRounds69[r['scene']] case final question?)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Paper(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.tr(question.prompt),
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          height: 1.6,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      line(
                        guest ? context.tr('هو') : context.tr('إنت'),
                        context.tr(question.choices[r['truth'] as int]),
                        strong: true,
                      ),
                      line(
                        guest ? context.tr('إنت') : context.tr('هو'),
                        context.tr(question.choices[r['mine'] as int]),
                      ),
                      line(
                        guest ? context.tr('توقّعك') : context.tr('توقّعه ليك'),
                        context.tr(question.choices[r['guess'] as int]),
                      ),
                      if (r['why'] case final String why)
                        _Why88(
                          why,
                          quiet: local || !guest,
                          own: !guest,
                          meet: local ? null : meet,
                          part: i,
                        ),
                    ],
                  ),
                ),
              ),
      ],
    );
  }
}
