part of 'network.dart';

// Meeting a stranger is a way into a conversation. After the guesses there is
// room for one first message, and an answer to it opens an ordinary private
// chat between the two, without following anybody.

extension _Talks90 on LiveState {
  /// Whether a private conversation is open with this member.
  bool talksTo(String id) => mutual.contains(id) || talks90.contains(id);
}

/// Who can be written to in private, in one sentence.
String _chatRule90(BuildContext context, WidgetRef ref) => _meetOn88(ref)
    ? context.tr(
        'المحادثة بتتفتح لما تتابعوا بعض، أو لما غريب يكتبلك وتردّ عليه.',
      )
    : context.tr('الرسائل متاحة لما تتابعوا بعض.');

/// Opens the conversation that just began. The feed has to know about it
/// first, because a chat page closes itself without permission.
Future<void> _enterTalk90(
  BuildContext context,
  WidgetRef ref,
  String member,
) async {
  // The live stream may ask at the same moment, and then only the later of the
  // two readings counts. Look again instead of leaving the member here.
  for (var i = 0; i < 6 && !ref.read(liveProvider).talksTo(member); i++) {
    if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!context.mounted) return;
    await ref.read(liveProvider.notifier).refresh();
    if (!context.mounted) return;
  }
  if (!context.mounted || !canOpenPage(context)) return;
  if (ref.read(liveProvider).talksTo(member)) await _chat(context, member);
}

/// Somebody wrote, or somebody answered. This is worth more of the home page
/// than any game, so it comes before everything else.
class _HelloNote90 extends ConsumerWidget {
  const _HelloNote90();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final news = ref.watch(liveProvider.select((s) => s.meets88));
    final asked = news['asked'] as int? ?? 0, told = news['told'] as int? ?? 0;
    if (asked + told == 0) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final hello = asked == 1 ? news['hello'] as String? : null;
    final by = asked == 0 && told == 1 ? news['by'] as String? : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('hello90-note'),
          onTap: () => hello != null
              ? _openMeeting88(context, hello)
              : by != null
              ? _enterTalk90(context, ref, by)
              : _openMet88(context, came: asked > 0),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 12, 14),
            child: Row(
              children: [
                Icon(
                  Icons.mark_chat_unread_outlined,
                  color: c.onPrimaryContainer,
                  size: 28,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asked > 0
                            ? context.tr('غريب كتبلك')
                            : context.tr('الغريب اللي كتبتله ردّ عليك'),
                        style: TextStyle(
                          color: c.onPrimaryContainer,
                          fontSize: 17,
                          height: 1.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        asked > 0
                            ? context.tr('قابلك من إجاباتك وحابب يتكلم معاك.')
                            : context.tr('المحادثة بقت مفتوحة بينكم.'),
                        style: TextStyle(
                          color: c.onPrimaryContainer,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.onPrimaryContainer),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small round picture of somebody still in the fog. At this size only the
/// eyes say that anyone is there, and they are the same for everybody.
class _FogFace90 extends StatelessWidget {
  const _FogFace90({this.glimpse = const Glimpse(), this.size = 44});
  final Glimpse glimpse;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: FogScene(
          glimpse: glimpse,
          ghost: size * .86,
          child: const CustomPaint(painter: _Eyes90()),
        ),
      ),
    ),
  );
}

class _Eyes90 extends CustomPainter {
  const _Eyes90();

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = const Color(0xd02c2843);
    for (final x in const [.4, .6]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * x, size.height * .44),
          width: size.width * .095,
          height: size.height * .15,
        ),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_Eyes90 old) => false;
}

/// Waiting first messages, above the conversations they may turn into.
class _HelloDoor90 extends ConsumerWidget {
  const _HelloDoor90({required this.back});
  final Future<void> Function() back;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final news = ref.watch(liveProvider.select((s) => s.meets88));
    final asked = news['asked'] as int? ?? 0;
    if (asked == 0) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final hello = asked == 1 ? news['hello'] as String? : null;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: c.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const ValueKey('hello90-door'),
        leading: const _FogFace90(),
        title: Text(
          context.tr('رسايل من غرباء'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(context.tr('مستنيين ردّك: {0}', [_num88(asked)])),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          if (hello != null) {
            await _openMeeting88(context, hello);
          } else {
            await _openMet88(context, came: true);
          }
          await back();
        },
      ),
    );
  }
}

/// A few words in a conversation that is not open yet, from either side.
class _Line90 extends ConsumerWidget {
  const _Line90({
    super.key,
    required this.meet,
    required this.words,
    required this.mine,
    this.part,
  });
  final String meet, words;
  final bool mine;

  /// Set when the words can be reported: 'hello' or 'answer'.
  final String? part;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    if (part != null && ref.watch(_gone88).contains('$meet:$part')) {
      return const _Away88();
    }
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        margin: EdgeInsetsDirectional.only(
          start: mine ? 34 : 0,
          end: mine ? 0 : 34,
          bottom: 8,
        ),
        padding: EdgeInsetsDirectional.fromSTEB(
          14,
          9,
          part == null ? 14 : 2,
          10,
        ),
        decoration: BoxDecoration(
          color: mine ? c.primaryContainer : c.surface,
          border: Border.all(
            color: mine ? Colors.transparent : c.outlineVariant,
          ),
          borderRadius: BorderRadiusDirectional.only(
            topStart: Radius.circular(mine ? 18 : 4),
            topEnd: Radius.circular(mine ? 4 : 18),
            bottomStart: const Radius.circular(18),
            bottomEnd: const Radius.circular(18),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: _MessageWords(
                id: 'line90-$meet-$mine',
                body: words,
                locked: false,
                style: TextStyle(
                  fontSize: 16.5,
                  height: 1.6,
                  color: mine ? c.onPrimaryContainer : c.onSurface,
                ),
              ),
            ),
            if (part case final part?)
              IconButton(
                key: ValueKey('line90-flag-$part'),
                visualDensity: VisualDensity.compact,
                tooltip: context.tr('إبلاغ'),
                onPressed: () =>
                    _reportMeet88(context, ref, {'id': meet}, part),
                icon: Icon(
                  Icons.flag_outlined,
                  size: 19,
                  color: c.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Both sides of the first exchange, for whichever of the two is looking.
class _Hello90 extends ConsumerStatefulWidget {
  const _Hello90({super.key, required this.meet, this.changed});
  final Json meet;
  final ValueChanged<Json>? changed;
  @override
  ConsumerState<_Hello90> createState() => _HelloState90();
}

class _HelloState90 extends ConsumerState<_Hello90> {
  final words = TextEditingController();
  late Json meet = widget.meet;
  bool busy = false, editing = false;
  String? error;

  bool get guest => meet['side'] == 'guest';
  Json? get hello => meet['hello'] as Json?;
  String get person => (meet['person'] as Json)['id'] as String;

  @override
  void didUpdateWidget(_Hello90 old) {
    super.didUpdateWidget(old);
    if (!identical(old.meet, widget.meet)) meet = widget.meet;
  }

  @override
  void dispose() {
    words.dispose();
    super.dispose();
  }

  Future<bool> run(Json fields) async {
    if (busy) return false;
    setState(() {
      busy = true;
      error = null;
    });
    final control = ref.read(_meetProvider88.notifier);
    try {
      final reply = await control.ask({...fields, 'meet': meet['id']});
      control.take(reply);
      if (!mounted) return false;
      setState(() {
        busy = editing = false;
        meet = reply['meet'] as Json;
        words.clear();
      });
      widget.changed?.call(meet);
      if (reply['care'] == true) {
        ref.read(liveProvider.notifier).careOffer.value = true;
      }
      return true;
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = _liveError(e is CommunityError ? e.code : null);
        });
      }
      return false;
    }
  }

  Future<void> send() async {
    final String body;
    try {
      body = screenDemoText(words.text.trim());
    } on CommunityError catch (e) {
      setState(() => error = _liveError(e.code));
      return;
    }
    final sent = await run({'op': guest ? 'hello' : 'reply', 'body': body});
    // An answer is a yes, and the conversation goes on where chats live.
    if (sent && !guest && mounted) await _enterTalk90(context, ref, person);
  }

  Future<void> take() async {
    if (await run({'op': 'hello', 'body': null}) && mounted) {
      notice(context, context.tr('اتسحبت الرسالة.'));
    }
  }

  /// Ways to begin that come from what the two just learned.
  List<String> _starts(BuildContext context) {
    final rounds = _tieItems(meet['rounds']);
    String choice(Json r) =>
        context.tr(placeRounds69[r['scene']]!.choices[r['truth'] as int]);
    final surprise =
        rounds.where((r) => r['guess'] != r['truth']).firstOrNull ??
        rounds.first;
    final alike = rounds.where((r) => r['mine'] == r['truth']).firstOrNull;
    final different = rounds.where((r) => r['mine'] != r['truth']).firstOrNull;
    return [
      context.tr('ليه اخترت «{0}»؟', [choice(surprise)]),
      if (alike != null)
        context.tr('أنا كمان كنت هختار «{0}». حصل معاك قبل كده؟', [
          choice(alike),
        ]),
      if (different != null)
        context.tr('أنا اخترت «{0}» وإنت «{1}». إيه اللي فرق معاك؟', [
          context.tr(
            placeRounds69[different['scene']]!.choices[different['mine']
                as int],
          ),
          choice(different),
        ])
      else
        context.tr('إيه أكتر حاجة شاغلاك الأيام دي؟'),
    ];
  }

  Widget _field(BuildContext context, {required String hint}) => TextField(
    key: const ValueKey('hello90-words'),
    controller: words,
    enabled: !busy,
    minLines: 2,
    maxLines: 6,
    maxLength: _replyMost88,
    decoration: InputDecoration(hintText: hint),
    onChanged: (_) => setState(() => error = null),
  );

  Widget _button(String label) => FilledButton(
    key: const ValueKey('hello90-send'),
    onPressed: busy || words.text.trim().isEmpty ? null : send,
    child: Text(label),
  );

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final said = hello, id = meet['id'] as String;
    final body = said?['body'] as String?, answer = said?['answer'] as String?;
    final answered = said?['answered'] != null;
    if (!guest && said == null) return const SizedBox.shrink();
    final quiet = TextStyle(color: c.onSurfaceVariant, height: 1.6);
    final writing = guest
        ? !answered && (body == null || editing)
        : !answered && body != null;
    final waits = !guest && writing && said?['passed'] != true;
    return Container(
      key: const ValueKey('hello90'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(
          color: waits ? c.primary : c.outlineVariant,
          width: waits ? 1.6 : 1,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            answered
                ? context.tr('بدأتوا الكلام')
                : !guest
                ? context.tr('كتبلك')
                : editing
                ? context.tr('عدّل رسالتك')
                : writing
                ? context.tr('ابدأ الكلام معاه')
                : context.tr('رسالتك وصلت'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          if (guest && writing && !editing) ...[
            Text(
              context.tr(
                'رسالة واحدة بكلامك. لو ردّ، المحادثة تتفتح بينكم في الرسائل.',
              ),
              style: quiet,
            ),
            const SizedBox(height: 8),
            for (final (i, start) in _starts(context).indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton(
                    key: ValueKey('hello90-start-$i'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.standard,
                      minimumSize: const Size(48, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      side: BorderSide(color: c.outlineVariant),
                      foregroundColor: c.onSurface,
                    ),
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            words.text = start;
                            error = null;
                          }),
                    child: Text(
                      start,
                      style: const TextStyle(fontSize: 14.5, height: 1.5),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 4),
          ],
          if (!writing || !guest) ...[
            const SizedBox(height: 6),
            if (body != null)
              _Line90(
                key: const ValueKey('hello90-first'),
                meet: id,
                words: body,
                mine: guest,
                part: guest ? null : 'hello',
              )
            else if (said?['away'] == true)
              const _Away88(),
            if (answer != null)
              _Line90(
                key: const ValueKey('hello90-answer'),
                meet: id,
                words: answer,
                mine: !guest,
                part: guest ? 'answer' : null,
              )
            else if (said?['gone'] == true)
              const _Away88(),
          ],
          if (writing) ...[
            const _IntroNotice92(),
            _field(
              context,
              hint: guest
                  ? context.tr('اكتب أول رسالة')
                  : context.tr('ردّ عليه بكلامك'),
            ),
            const SizedBox(height: 4),
            _button(
              guest
                  ? context.tr('ابعت الرسالة')
                  : context.tr('ردّ وافتح المحادثة'),
            ),
            if (editing)
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        editing = false;
                        error = null;
                        words.clear();
                      }),
                child: Text(context.tr('إلغاء')),
              ),
            if (!guest && said?['passed'] != true)
              TextButton(
                key: const ValueKey('hello90-pass'),
                onPressed: busy ? null : () => run({'op': 'pass'}),
                child: Text(context.tr('مش دلوقتي')),
              ),
            const SizedBox(height: 6),
            if (!guest)
              Text(
                said?['passed'] == true
                    ? context.tr('عدّيتها، وهو مش هيعرف. تقدر تردّ في أي وقت.')
                    : context.tr('مش هيعرف إنك قريتها غير لو ردّيت.'),
                style: quiet.copyWith(fontSize: 13.5),
              ),
          ] else if (meet['talk'] == true)
            FilledButton.icon(
              key: const ValueKey('hello90-talk'),
              onPressed: () => _enterTalk90(context, ref, person),
              icon: const Icon(Icons.forum_outlined, size: 20),
              label: Text(context.tr('كمّلوا الكلام')),
            )
          else if (answered)
            Text(context.tr('المحادثة دي اتقفلت.'), style: quiet)
          else ...[
            Text(
              context.tr('لو ردّ، هتلاقي المحادثة في الرسائل.'),
              key: const ValueKey('hello90-sent'),
              style: quiet,
            ),
            Wrap(
              children: [
                TextButton(
                  key: const ValueKey('hello90-edit'),
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          editing = true;
                          words.text = body ?? '';
                        }),
                  child: Text(context.tr('تعديل')),
                ),
                TextButton(
                  key: const ValueKey('hello90-take'),
                  onPressed: busy ? null : take,
                  child: Text(context.tr('اسحبها')),
                ),
              ],
            ),
          ],
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error!,
                  key: const ValueKey('hello90-error'),
                  style: TextStyle(color: c.error, height: 1.6),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The words two strangers started with, above the rest of their chat.
class _Opening90 extends StatelessWidget {
  const _Opening90(this.opening);
  final Json opening;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('opening90'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          context.tr('اتعرّفتوا من «غريب النهارده»'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      for (final line in _tieItems(opening['lines']))
        _Line90(
          meet: opening['meet'] as String,
          words: line['body'] as String,
          mine: line['mine'] == true,
          part: line['mine'] == true ? null : line['part'] as String?,
        ),
    ],
  );
}

/// Ends a conversation that did not begin with a follow.
Future<void> _leaveTalk90(
  BuildContext context,
  WidgetRef ref,
  String member,
) async {
  final yes = await _confirmAction(
    context,
    context.tr('تقفل المحادثة دي؟'),
    context.tr('هتتقفل عندكم إنتوا الاتنين، ومش هتقدروا ترجعوا للكلام ده.'),
    context.tr('اقفل المحادثة'),
  );
  if (!yes || !context.mounted) return;
  final done = await _meetTry88(context, ref, {
    'op': 'leave',
    'member': member,
  }, success: context.tr('المحادثة دي اتقفلت.'));
  if (done == null || !context.mounted) return;
  unawaited(ref.read(liveProvider.notifier).refresh());
  closePage<void>(context);
}
