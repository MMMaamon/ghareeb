part of 'network.dart';

/// Below this many people a number says more about chance than about anyone.
const _enough89 = 3;

/// The way in, from the card and from the people who came.
class _MirrorDoor89 extends StatelessWidget {
  const _MirrorDoor89(this.card);
  final Json card;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final met = card['met'] as int;
    final ready = met >= _enough89;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const ValueKey('mirror89-door'),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 4, 10, 4),
        leading: Icon(Icons.visibility_outlined, color: c.primary),
        title: Text(
          context.tr('الغرباء شايفينك إزاي'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          ready
              ? context.tr('توقّعاتهم قدام اختياراتك')
              : context.tr('هتظهر بعد ما ٣ يقابلوك. قابلك {0}.', [_num88(met)]),
        ),
        trailing: ready ? const Icon(Icons.chevron_right_rounded) : null,
        onTap: ready ? () => _openMirror89(context) : null,
      ),
    );
  }
}

Future<void> _openMirror89(BuildContext context) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final me = scope.read(liveProvider).me;
  if (me == null || scope.read(_playground) != null) return;
  await pushPage<void>(context, (_) => _Mirror89(me.id), private: true);
}

/// How strangers picture this member, one situation at a time. What they
/// expected stands beside what the member chose. Nobody is named, nothing is
/// compared with other members, and a surprise is never called a mistake.
class _Mirror89 extends ConsumerStatefulWidget {
  const _Mirror89(this.viewer);
  final String viewer;
  @override
  ConsumerState<_Mirror89> createState() => _MirrorState89();
}

class _MirrorState89 extends ConsumerState<_Mirror89> {
  Json? mirror;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(load()));
  }

  Future<void> load() async {
    if (failed) setState(() => failed = false);
    try {
      final reply = await ref.read(_meetProvider88.notifier).ask({
        'op': 'mirror',
      });
      if (mounted) setState(() => mirror = reply['mirror'] as Json);
    } on Object {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(liveProvider).me;
    if (me?.id != widget.viewer || !_meetOn88(ref)) return const Scaffold();
    final data = mirror;
    return Scaffold(
      key: const ValueKey('mirror89'),
      appBar: AppBar(title: Text(context.tr('الغرباء شايفينك إزاي'))),
      body: SafeArea(
        top: false,
        child: data != null
            ? _seen(me!, data)
            : Center(
                child: failed
                    ? TextButton(
                        onPressed: load,
                        child: Text(context.tr('إعادة المحاولة')),
                      )
                    : const CircularProgressIndicator(),
              ),
      ),
    );
  }

  Widget _seen(Member me, Json data) {
    final c = Theme.of(context).colorScheme;
    final people = data['people'] as int;
    final of = data['of'] as int, hits = data['hits'] as int;
    final scenes = [
      for (final s in _tieItems(data['scenes']))
        if (placeRounds69.containsKey(s['scene'])) _Pictured89(s),
    ];
    final enough = people >= _enough89 && of > 0;
    final known = [
      for (final s in scenes)
        if (s.people >= _enough89) s,
    ];
    // The two that say the most: least expected, and most expected.
    known.sort((a, b) => a.share.compareTo(b.share));
    final surprise = known.isNotEmpty && known.first.share < .5
        ? known.first
        : null;
    final plain = known.isNotEmpty && known.last.share >= .5
        ? known.last
        : null;
    // The member's own drawing, as clear as strangers' guesses were right.
    final look = Look.of(me.avatar);
    final clear = !enough ? 0 : hits * 3 ~/ of;
    final fog = Glimpse(
      sky: clear > 0 ? look.shownSky : null,
      figure: clear > 1 ? look.figure : null,
      scene: clear > 1 ? look.scene : null,
      look: clear > 2 || enough && hits * 5 >= of * 4 ? me.avatar : null,
    );
    final quiet = TextStyle(color: c.onSurfaceVariant, height: 1.6);
    final size = MediaQuery.sizeOf(context), wide = size.width > 640;
    return ListView(
      key: const ValueKey('mirror89-page'),
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 608),
            height: (size.height * .26).clamp(130.0, 230.0),
            margin: EdgeInsets.only(top: wide ? 16 : 0),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(wide ? 22 : 0),
            ),
            child: Semantics(
              image: true,
              label: context.tr('شخصيتك، وضبابها بيخفّ كل ما الناس تتوقّعك صح'),
              child: FogScene(glimpse: fog, ghost: 150),
            ),
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      enough
                          ? context.tr('توقّعوك صح {0} من {1}', [
                              _num88(hits),
                              _num88(of),
                            ])
                          : context.tr('لسه بدري'),
                      key: const ValueKey('mirror89-heading'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 21,
                        height: 1.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    enough
                        ? context.tr(
                            'من {0} قابلوك. الضباب بيخفّ كل ما حد يتوقّعك صح.',
                            [_num88(people)],
                          )
                        : context.tr('هتظهر بعد ما ٣ يقابلوك. قابلك {0}.', [
                            _num88(people),
                          ]),
                    textAlign: TextAlign.center,
                    style: quiet,
                  ),
                  if (enough) ...[
                    const SizedBox(height: 18),
                    if (surprise != null)
                      _Insight89(
                        key: const ValueKey('mirror89-surprise'),
                        title: context.tr('أكتر حاجة فاجئتهم'),
                        words: context.tr(
                          '{0} من {1} افتكروك هتختار «{2}». إنت اخترت «{3}».',
                          [
                            _num88(surprise.guess[surprise.expected]),
                            _num88(surprise.people),
                            surprise.choice(context, surprise.expected),
                            surprise.choice(context, surprise.vote),
                          ],
                        ),
                        pictured: surprise,
                      ),
                    if (plain != null)
                      _Insight89(
                        key: const ValueKey('mirror89-plain'),
                        title: context.tr('أكتر حاجة واضحة فيك'),
                        words: context
                            .tr('{0} من {1} عرفوا إنك هتختار «{2}».', [
                              _num88(plain.guess[plain.vote]),
                              _num88(plain.people),
                              plain.choice(context, plain.vote),
                            ]),
                        pictured: plain,
                      ),
                    const SizedBox(height: 8),
                    Semantics(
                      header: true,
                      child: Text(
                        context.tr('كل موقف على كارتك'),
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.6,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (scenes.isEmpty)
                      Text(
                        context.tr(
                          'غيّرت إجاباتك بعد ما قابلوك. التوقّعات الجديدة هتظهر هنا.',
                        ),
                        style: quiet,
                      ),
                    for (final s in scenes) _Scene89(s),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One situation: how many expected each choice, and which one is mine.
class _Pictured89 {
  _Pictured89(Json row)
    : scene = row['scene'] as String,
      vote = row['vote'] as int,
      people = row['people'] as int,
      alike = row['alike'] as int,
      guess = (row['guess'] as List).cast<int>();
  final String scene;
  final int vote, people, alike;
  final List<int> guess;

  double get share => people == 0 ? 0 : guess[vote] / people;

  /// What most of those who were surprised had expected.
  int get expected {
    var most = vote == 0 ? 1 : 0;
    for (var i = 0; i < guess.length; i++) {
      if (i != vote && guess[i] > guess[most]) most = i;
    }
    return most;
  }

  String choice(BuildContext context, int i) =>
      context.tr(placeRounds69[scene]!.choices[i]);
  String prompt(BuildContext context) =>
      context.tr(placeRounds69[scene]!.prompt);
}

class _Insight89 extends StatelessWidget {
  const _Insight89({
    super.key,
    required this.title,
    required this.words,
    required this.pictured,
  });
  final String title, words;
  final _Pictured89 pictured;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(15, 12, 15, 14),
      decoration: BoxDecoration(
        color: c.primaryContainer.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(color: c.primary, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            words,
            style: const TextStyle(
              fontSize: 16.5,
              height: 1.6,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            pictured.prompt(context),
            style: TextStyle(
              fontSize: 14.5,
              height: 1.6,
              color: c.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Scene89 extends StatelessWidget {
  const _Scene89(this.pictured);
  final _Pictured89 pictured;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final p = pictured;
    return Padding(
      key: ValueKey('mirror89-${p.scene}'),
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            p.prompt(context),
            style: const TextStyle(height: 1.6, fontWeight: FontWeight.w600),
          ),
          for (var i = 0; i < p.guess.length; i++)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(top: 9),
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
                              Text(
                                p.choice(context, i),
                                style: TextStyle(
                                  height: 1.5,
                                  fontWeight: i == p.vote
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              ),
                              if (i == p.vote)
                                Text(
                                  context.tr('اختيارك'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: c.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          p.guess[i] == 0
                              ? context.tr('محدش')
                              : context.tr('{0} من {1}', [
                                  _num88(p.guess[i]),
                                  _num88(p.people),
                                ]),
                          style: TextStyle(color: c.onSurfaceVariant),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ExcludeSemantics(
                      child: _Bar89(
                        share: p.guess[i] / p.people,
                        color: i == p.vote ? c.primary : c.outline,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 7),
          Text(
            p.alike == 0
                ? context.tr('محدش منهم اختار زيك.')
                : context.tr('{0} من {1} اختاروا زيك.', [
                    _num88(p.alike),
                    _num88(p.people),
                  ]),
            style: TextStyle(
              fontSize: 14,
              height: 1.6,
              color: c.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Divider(height: 1, color: c.outlineVariant),
        ],
      ),
    );
  }
}

class _Bar89 extends StatelessWidget {
  const _Bar89({required this.share, required this.color});
  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 8,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(4),
      ),
      child: FractionallySizedBox(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: share.clamp(0, 1),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    ),
  );
}

/// A ghost for a guess that was right and fog for a surprise, in the order of
/// the situations. It says how it went and spoils nothing.
String _marks89(Json meet) => [
  for (final r in _tieItems(meet['rounds']))
    r['guess'] == r['truth'] ? '👻' : '🌫️',
].join();

Future<void> _send89(BuildContext context, List<String> lines) async {
  final text = lines.join('\n');
  if (canSend82 && await send82(text)) return;
  if (context.mounted) await _copy75(context, text);
}

/// After a real stranger. No nickname, no situation and no answer leaves the
/// page, so whoever receives it only learns that the place exists.
Future<void> _sendResult89(BuildContext context, Json meet) =>
    _send89(context, [
      '${context.tr('غريب النهارده')} ${_marks89(meet)}',
      context.tr('عرفته في {0} من {1}. كل يوم حد جديد مستخبي في الضباب.', [
        _num88(meet['hits']),
        _num88(meet['of']),
      ]),
      _site75,
    ]);

/// After a friend's link: the result goes back to them, together with a link
/// made of the answers just given. The two of them can go on without either
/// having an account, and the server never hears about it.
class _SendBack89 extends ConsumerWidget {
  const _SendBack89({
    required this.meet,
    required this.local,
    required this.mine,
  });
  final Json meet;
  final _Local88 local;
  final List<int> mine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final me = ref.watch(liveProvider.select((s) => s.me));
    return Container(
      key: const ValueKey('back89'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.primaryContainer.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            local.reply
                ? context.tr('قوله عرفته قد إيه')
                : context.tr('دوره يحاول يعرفك'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            local.reply
                ? context.tr(
                    'هو جرّب يعرفك، وإنت جرّبت تعرفه. قارنوا النتيجتين.',
                  )
                : context.tr(
                    'إنت كمان جاوبت على نفس المواقف. ابعتله نتيجتك ولينك فيه إجاباتك، وشوف يعرفك ولا لأ.',
                  ),
            style: const TextStyle(height: 1.65),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('back89-send'),
            onPressed: () => _send89(context, [
              '${context.tr('عرفتك في {0} من {1}', [_num88(meet['hits']), _num88(meet['of'])])} ${_marks89(meet)}',
              if (local.reply)
                _site75
              else ...[
                context.tr('دورك: تعرف تعرفني؟'),
                meetLink88(me?.avatar ?? ref.read(_pending75).figure, [
                  for (final (i, vote) in mine.indexed)
                    (id: local.picks[i].scene, vote: vote),
                ], reply: true),
              ],
            ]),
            icon: Icon(
              canSend82 ? Icons.ios_share_rounded : Icons.copy_rounded,
              size: 20,
            ),
            label: Text(switch ((canSend82, local.reply)) {
              (true, true) => context.tr('ابعت النتيجة'),
              (false, true) => context.tr('انسخ النتيجة'),
              (true, false) => context.tr('ابعت النتيجة ولينكي'),
              (false, false) => context.tr('انسخ النتيجة ولينكي'),
            }),
          ),
        ],
      ),
    );
  }
}
