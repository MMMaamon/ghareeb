part of 'network.dart';

// The link grammar admits only official scenarios. No free text, server-side
// resource, author, draft, user ID, session token or recovery information.
const _site75 = 'https://$siteHost/';
typedef _QuizPick75 = ({String id, int vote});

String scenarioLink75(String id) {
  if (!placeRounds69.containsKey(id)) throw ArgumentError('scenario');
  // The short page shows the question in a chat, then opens the app.
  return '${_site75}q/$id';
}

String? scenarioFocus75(Uri uri) {
  if (uri.pathSegments case ['q', final id] when !uri.hasQuery) {
    return placeRounds69.containsKey(id) ? id : null;
  }
  final q = uri.queryParametersAll;
  if (uri.fragment.startsWith('guess=') ||
      q.containsKey('post') ||
      q.containsKey('person') ||
      q['scenario']?.length != 1) {
    return null;
  }
  final id = q['scenario']!.single;
  return placeRounds69.containsKey(id) ? id : null;
}

// Five intentionally public challenge-only choices. These are not fetched
// from poll answers. The fragment is visible to link recipients and never
// sent to a server. This is a friendly game, not a secret or proof.
String challengeLink75(List<({String id, int vote})> picks) {
  if (picks.map((p) => p.id).toSet().length != 5 ||
      picks.length != 5 ||
      picks.any(
        (p) => !placeRounds69.containsKey(p.id) || p.vote < 0 || p.vote >= 3,
      )) {
    throw ArgumentError('quiz');
  }
  return '$_site75#guess=1.${picks.map((p) => "${p.id}-${p.vote}").join(".")}';
}

List<({String id, int vote})>? challengeFocus75(Uri uri) {
  if (uri.fragment.length > 120 ||
      !uri.fragment.startsWith('guess=1.') ||
      ['person', 'post', 'scenario'].any(uri.queryParametersAll.containsKey)) {
    return null;
  }
  final parts = uri.fragment.substring(8).split('.');
  if (parts.length != 5) return null;
  final result = <_QuizPick75>[];
  for (final part in parts) {
    final pair = part.split('-');
    if (pair.length != 2 ||
        !placeRounds69.containsKey(pair.first) ||
        !const {'0', '1', '2'}.contains(pair.last)) {
      return null;
    }
    result.add((id: pair.first, vote: int.parse(pair.last)));
  }
  return result.map((p) => p.id).toSet().length == 5
      ? List.unmodifiable(result)
      : null;
}

/// Three answers and a drawing, for a friend to guess. [reply] marks the link
/// that answers another one, so it is not answered with a third.
typedef MeetLink88 = ({
  int look,
  List<({String id, int vote})> picks,
  bool reply,
});

/// Like the older game, all of it is in the part of the link that never
/// reaches a server.
String meetLink88(
  int look,
  List<({String id, int vote})> picks, {
  bool reply = false,
}) {
  if (look < 0 ||
      look >= Look.count ||
      picks.length != 3 ||
      picks.map((p) => p.id).toSet().length != 3 ||
      picks.any(
        (p) => !placeRounds69.containsKey(p.id) || p.vote < 0 || p.vote >= 3,
      )) {
    throw ArgumentError('meet');
  }
  return '$_site75#meet=${reply ? 2 : 1}.$look.${picks.map((p) => "${p.id}-${p.vote}").join(".")}';
}

MeetLink88? meetFocus88(Uri uri) {
  if (uri.fragment.length > 90 ||
      !RegExp(r'^meet=[12]\.').hasMatch(uri.fragment) ||
      [
        'person',
        'post',
        'scenario',
        'group',
      ].any(uri.queryParametersAll.containsKey)) {
    return null;
  }
  final parts = uri.fragment.substring(7).split('.');
  final look = parts.length == 4 && RegExp(r'^\d{1,4}$').hasMatch(parts.first)
      ? int.parse(parts.first)
      : -1;
  if (look < 0 || look >= Look.count) return null;
  final result = <_QuizPick75>[];
  for (final part in parts.skip(1)) {
    final pair = part.split('-');
    if (pair.length != 2 ||
        !placeRounds69.containsKey(pair.first) ||
        !const {'0', '1', '2'}.contains(pair.last)) {
      return null;
    }
    result.add((id: pair.first, vote: int.parse(pair.last)));
  }
  return result.map((p) => p.id).toSet().length == 3
      ? (
          look: look,
          picks: List.unmodifiable(result),
          reply: uri.fragment.startsWith('meet=2'),
        )
      : null;
}

/// The number of an open group in a shared link, and nothing else with it.
String? groupFocus87(Uri uri) {
  final q = uri.queryParametersAll;
  if (uri.fragment.startsWith('guess=') ||
      ['scenario', 'post', 'person'].any(q.containsKey) ||
      q['group']?.length != 1) {
    return null;
  }
  final id = q['group']!.single;
  return _uuid.hasMatch(id) ? id.toLowerCase() : null;
}

class _Pending75 {
  _Pending75(Uri uri)
    : scenario = scenarioFocus75(uri),
      quiz = challengeFocus75(uri),
      group = groupFocus87(uri),
      meet = meetFocus88(uri);

  /// A friend's three answers, and what this visitor answered to them.
  MeetLink88? meet;
  List<_Pick88>? played;

  /// Rings when [played] arrives, so the page moves on to joining.
  final done = ValueNotifier(0);

  /// The ghost a visitor sends back to a friend, and starts with on joining.
  final figure = math.Random().nextInt(Look.figures);

  /// Kept until the member has signed in or joined.
  String? group;
  bool get empty =>
      scenario == null &&
      quiz == null &&
      group == null &&
      meet == null &&
      played == null;
  String? scenario;
  List<_QuizPick75>? quiz;

  /// Marked before joining. Never sent until the member confirms it.
  int? choice;
}

final _pending75 = Provider<_Pending75>(
  (ref) => _Pending75(ref.watch(liveLocationProvider)),
);

_Local88 _linked88(MeetLink88 link) => _Local88(
  look: link.look,
  reply: link.reply,
  picks: [for (final p in link.picks) (scene: p.id, vote: p.vote, why: null)],
);

class _Preview75 extends ConsumerWidget {
  const _Preview75();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(_pending75);
    return ListenableBuilder(
      listenable: pending.done,
      builder: (context, _) => _show(context, ref, pending),
    );
  }

  Widget _show(BuildContext context, WidgetRef ref, _Pending75 pending) {
    final seed = placeRounds69[pending.scenario];
    if (pending.empty) return const SizedBox.shrink();
    if (seed != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: _GuestRound82(
          id: pending.scenario!,
          signed: ref.watch(liveProvider.select((s) => s.signedIn)),
        ),
      );
    }
    if (pending.meet != null || pending.played != null) {
      final meet = pending.meet;
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: pending.played != null || meet == null
            ? const _Played88()
            : _GuestMeet88(_linked88(meet)),
      );
    }
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        color: c.primaryContainer.withValues(alpha: .45),
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              pending.group != null
                  ? context.tr('فيه مجموعة مستنياك')
                  : context.tr('تفتكر عارفني؟'),
              style: TextStyle(
                color: c.primary,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            Text(
              context.tr('كمّل الدخول عشان تفتح الدعوة.'),
              style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _openInvite75(BuildContext context, WidgetRef ref) async {
  final pending = ref.read(_pending75);
  final scenario = pending.scenario;
  final quiz = pending.quiz;
  final choice = pending.choice;
  final group = pending.group;
  final meet = pending.meet;
  final played = pending.played;
  final viewer = ref.read(liveProvider).me?.id;
  if (viewer == null ||
      !_readCommunity72(ref) ||
      pending.empty ||
      !canOpenPage(context)) {
    return;
  }
  pending.scenario = null;
  pending.quiz = null;
  pending.choice = null;
  pending.group = null;
  pending.meet = null;
  pending.played = null;
  if (ref.read(_playground) == null) clearSharedRoute();
  if (scenario != null) {
    await _openPlace69(context, scenario: scenario, choice: choice);
  } else if (meet != null || played != null) {
    if (ref.read(_playground) != null) return;
    if (played != null) {
      await _keepPlayed88(context, ref, played);
    } else {
      await _openMeet88(context, local: _linked88(meet!));
    }
  } else if (group != null) {
    if (ref.read(_playground) == null) {
      await _followGroup87(context, ref, group);
    }
  } else if (quiz != null) {
    await pushPage<void>(
      context,
      (_) => _Five75(
        viewer: viewer,
        ids: quiz.map((p) => p.id).toList(),
        target: quiz,
      ),
      private: true,
    );
  }
}

Future<void> _copy75(BuildContext context, String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) notice(context, context.tr('اتنسخ رابط المشاركة.'));
  } catch (_) {
    if (!context.mounted) return;
    await showPageDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('تعذّر النسخ.')),
        content: SingleChildScrollView(
          child: SelectableText(text, textDirection: TextDirection.ltr),
        ),
        actions: [
          TextButton(
            onPressed: () => closePage(ctx),
            child: Text(ctx.tr('إغلاق')),
          ),
        ],
      ),
    );
  }
}

Future<void> _shareScenario75(BuildContext context, String id) async {
  if (!canOpenPage(context) || !placeRounds69.containsKey(id)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final viewer = scope.read(liveProvider).me?.id;
  if (viewer == null || !_scopeCommunity72(scope)) return;
  await pushPage<void>(
    context,
    (_) => _InviteCard75(viewer, id),
    private: true,
  );
}

class _CardMatrix75 extends CustomPainter {
  _CardMatrix75(this.link)
    : qr = qr75.QrImage(
        qr75.QrCode.fromData(
          data: link,
          errorCorrectLevel: qr75.QrErrorCorrectLevel.Q,
        ),
      );
  final String link;
  final qr75.QrImage qr;
  @override
  void paint(Canvas canvas, Size size) {
    final step = size.shortestSide / (qr.moduleCount + 8);
    final ink = Paint()
      ..isAntiAlias = false
      ..color = Colors.white;
    canvas.drawRect(Offset.zero & size, ink);
    ink.color = Colors.black;
    for (var y = 0; y < qr.moduleCount; y++) {
      for (var x = 0; x < qr.moduleCount; x++) {
        if (qr.isDark(y, x)) {
          canvas.drawRect(
            Rect.fromLTWH((x + 4) * step, (y + 4) * step, step, step),
            ink,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CardMatrix75 oldDelegate) => link != oldDelegate.link;
}

class _InviteCard75 extends ConsumerStatefulWidget {
  const _InviteCard75(this.viewer, this.id);
  final String viewer, id;
  @override
  ConsumerState<_InviteCard75> createState() => _InviteCardState75();
}

class _InviteCardState75 extends ConsumerState<_InviteCard75> {
  final image = GlobalKey();
  late final link = scenarioLink75(widget.id);
  late final matrix = _CardMatrix75(link);
  bool saving = false;
  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final layer =
          image.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final picture = await layer.toImage(pixelRatio: 1080 / layer.size.width);
      try {
        final png = await picture.toByteData(format: ui75.ImageByteFormat.png);
        if (png == null) throw StateError('png');
        if (mounted && ref.read(liveProvider).me?.id == widget.viewer) {
          saveCard75(
            base64Encode(
              png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
            ),
          );
        }
      } finally {
        picture.dispose();
      }
    } catch (_) {
      if (mounted) {
        notice(
          context,
          context.tr('تعذّر حفظ الصورة. انسخ الرابط بدلًا منها.'),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(liveProvider.select((s) => s.me?.id)) != widget.viewer ||
        !_community72(ref)) {
      return const Scaffold();
    }
    final prompt = context.tr(placeRounds69[widget.id]!.prompt);
    final heading = context.tr('لو كنت مكاني');
    final theme = Theme.of(context);
    return Scaffold(
      key: const ValueKey('card75'),
      appBar: AppBar(title: Text(context.tr('شارك الموقف'))),
      body: SafeArea(
        child: SingleChildScrollView(
          // Keep the challenge accessible above the clipboard confirmation.
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RepaintBoundary(
                    key: image,
                    child: ColoredBox(
                      color: const Color(0xff321967),
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    heading,
                                    style: const TextStyle(
                                      color: Color(0xffb7efdc),
                                      fontWeight: FontWeight.w800,
                                      fontSize: 21,
                                    ),
                                  ),
                                ),
                                const SizedBox(
                                  width: 70,
                                  height: 56,
                                  child: CharacterScene.invite(),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              prompt,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                height: 1.65,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Row(
                              children: [
                                CustomPaint(
                                  size: const Size.square(94),
                                  painter: matrix,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.tr('غريب'),
                                        style: const TextStyle(
                                          fontSize: 24,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      Text(
                                        context.tr('امسح الكود وجاوب'),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: Color(0xffddd1f2),
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    context.tr(
                      'البطاقة فيها السؤال ورابط غريب بس، من غير لقبك أو إجابتك.',
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 10),
                  if (canSend82) ...[
                    FilledButton.icon(
                      key: const ValueKey('card82-send'),
                      onPressed: () => _send82(context, widget.id),
                      icon: const Icon(Icons.send_rounded),
                      label: Text(context.tr('ابعت الموقف لصاحبك')),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('card75-link'),
                      onPressed: () => _copy75(context, link),
                      icon: const Icon(Icons.link),
                      label: Text(context.tr('انسخ الرابط')),
                    ),
                  ] else
                    FilledButton.icon(
                      key: const ValueKey('card75-link'),
                      onPressed: () => _copy75(context, link),
                      icon: const Icon(Icons.link),
                      label: Text(context.tr('انسخ الرابط')),
                    ),
                  OutlinedButton.icon(
                    key: const ValueKey('card75-text'),
                    onPressed: () =>
                        _copy75(context, '$heading\n$prompt\n$link'),
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(context.tr('انسخ السؤال والرابط')),
                  ),
                  if (canSaveCard75)
                    OutlinedButton.icon(
                      key: const ValueKey('card75-save'),
                      onPressed: saving ? null : save,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(context.tr('نزّل البطاقة')),
                    ),
                  const SizedBox(height: 12),
                  if (placeRounds69.length >= 5)
                    TextButton.icon(
                      key: const ValueKey('card75-quiz'),
                      icon: const Icon(Icons.quiz_outlined),
                      label: Text(context.tr('تفتكر عارفني؟')),
                      onPressed: () {
                        final other =
                            placeRounds69.keys
                                .where((id) => id != widget.id)
                                .toList()
                              ..shuffle();
                        pushPage<void>(
                          context,
                          (_) => _Five75(
                            viewer: widget.viewer,
                            ids: [widget.id, ...other.take(4)],
                          ),
                          private: true,
                        );
                      },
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

/// No answers are prefilled or written back to a community round. The host
/// reviews the entire handoff before copying. Guesses stay on this screen.
class _Five75 extends ConsumerStatefulWidget {
  const _Five75({required this.viewer, required this.ids, this.target});
  final String viewer;
  final List<String> ids;
  final List<_QuizPick75>? target;
  @override
  ConsumerState<_Five75> createState() => _FiveState75();
}

class _FiveState75 extends ConsumerState<_Five75> {
  final answers = List<int?>.filled(5, null);
  late final ids = List<String>.of(widget.ids);
  int index = 0;
  bool consent = false, revealed = false;
  final scroll = ScrollController();

  void move(int next) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      consent = false;
      index = next;
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(liveProvider.select((s) => s.me?.id)) != widget.viewer ||
        !_community72(ref)) {
      return const Scaffold();
    }
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final target = widget.target;
    final quiz = target != null;
    final options = placeRounds69[ids[index % 5]]!;
    final score = target == null
        ? 0
        : target.indexed.where((p) => answers[p.$1] == p.$2.vote).length;
    final review = index == 5;
    return Scaffold(
      key: const ValueKey('quiz75'),
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(context.tr('تفتكر عارفني؟')),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 62, child: CharacterScene.listen()),
                  Text(
                    quiz
                        ? context.tr(
                            'الرابط فيه اختيارات صاحب الدعوة الخمسة. خمّنها وشوفها مع النتيجة. توقعاتك هتفضل عندك.',
                          )
                        : context.tr(
                            'اختار تصرّف لكل موقف من الخمسة. دي لعبة منفصلة عن إجاباتك في غريب.',
                          ),
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.65),
                  ),
                  const SizedBox(height: 14),
                  if (!review) ...[
                    Text(
                      '${index + 1} / 5',
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 9),
                    LinearProgressIndicator(
                      value: (index + 1) / 5,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      context.tr(options.prompt),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                        color: c.onSurface,
                        height: 1.65,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (int j = 0; j < 3; j++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton(
                          key: ValueKey('quiz75-option-$j'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            backgroundColor: answers[index] == j
                                ? c.primaryContainer.withValues(alpha: .55)
                                : null,
                          ),
                          onPressed: () => setState(() => answers[index] = j),
                          child: Row(
                            children: [
                              Icon(
                                answers[index] == j
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                size: 21,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(context.tr(options.choices[j])),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (!quiz && placeRounds69.length > 5)
                      TextButton(
                        key: const ValueKey('quiz75-change'),
                        onPressed: () => setState(() {
                          final pool =
                              placeRounds69.keys
                                  .where((id) => !ids.contains(id))
                                  .toList()
                                ..shuffle();
                          ids[index] = pool.first;
                          answers[index] = null;
                        }),
                        child: Text(context.tr('بدّل الموقف')),
                      ),
                    FilledButton(
                      key: const ValueKey('quiz75-next'),
                      onPressed: answers[index] == null
                          ? null
                          : () => move(index + 1),
                      child: Text(context.tr('التالي')),
                    ),
                    if (index > 0)
                      TextButton(
                        onPressed: () => move(index - 1),
                        child: Text(context.tr('السابق')),
                      ),
                  ] else ...[
                    if (revealed)
                      Padding(
                        key: const ValueKey('quiz75-score'),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          context.tr('توقّعت {0} من ٥ صح', [score.toString()]),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: c.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    for (final (i, id) in ids.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Paper(
                          padding: const EdgeInsets.all(13),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                context.tr(placeRounds69[id]!.prompt),
                                style: const TextStyle(
                                  height: 1.6,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                context.tr(
                                  placeRounds69[id]!.choices[answers[i]!],
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: c.primary,
                                ),
                              ),
                              if (!revealed)
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: TextButton(
                                    key: ValueKey('quiz75-edit-$i'),
                                    onPressed: () => move(i),
                                    child: Text(context.tr('تعديل')),
                                  ),
                                ),
                              if (revealed && target != null)
                                Text(
                                  context.tr('اختيار صاحب الدعوة: {0}', [
                                    context.tr(
                                      placeRounds69[id]!.choices[target[i]
                                          .vote],
                                    ),
                                  ]),
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (target == null) ...[
                      CheckboxListTile(
                        key: const ValueKey('quiz75-consent'),
                        value: consent,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (v) => setState(() => consent = v == true),
                        title: Text(
                          context.tr(
                            'موافق إن أي حد معاه الرابط يقدر يعرف الاختيارات الخمسة. الرابط من غير لقبي، ومش هقدر ألغيه.',
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        key: const ValueKey('quiz75-link'),
                        icon: const Icon(Icons.link),
                        onPressed: !consent
                            ? null
                            : () => _copy75(
                                context,
                                challengeLink75([
                                  for (final (i, id) in ids.indexed)
                                    (id: id, vote: answers[i]!),
                                ]),
                              ),
                        label: Text(context.tr('انسخ رابط التحدي')),
                      ),
                    ] else if (!revealed)
                      FilledButton(
                        key: const ValueKey('quiz75-reveal'),
                        onPressed: () {
                          if (scroll.hasClients) scroll.jumpTo(0);
                          setState(() => revealed = true);
                        },
                        child: Text(context.tr('شوف النتيجة')),
                      ),
                    if (revealed)
                      FilledButton(
                        onPressed: () => closePage(context),
                        child: Text(context.tr('إغلاق')),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
