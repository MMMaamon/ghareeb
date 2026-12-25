part of 'network.dart';

String _helpReason75(BuildContext context, Object? reason) => switch (reason) {
  'technical' => context.tr('مشكلة تقنية'),
  'idea' => context.tr('اقتراح'),
  'minor' => context.tr('اشتباه في حساب قاصر'),
  'privacy' => context.tr('خصوصية'),
  'abuse' => context.tr('إساءة'),
  _ => context.tr('إزعاج'),
};

String _helpTopic75(BuildContext context, Object? scope) => switch (scope) {
  'group' => context.tr('بلاغ من مجموعة'),
  'room' => context.tr('بلاغ من مجموعة مفتوحة'),
  'meet' => context.tr('بلاغ من لقاء غريب'),
  'direct' => context.tr('بلاغ من محادثة خاصة'),
  _ => context.tr('طلب مساعدة'),
};

Future<void> _openHelp75(BuildContext context) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final s = scope.read(liveProvider);
  if (scope.read(_playground) != null || !s.extended72 || s.me == null) return;
  await pushPage<void>(context, (_) => _Help75(owner: s.me!.id), private: true);
}

Future<bool> _reportPrivate75(
  BuildContext context,
  WidgetRef ref,
  Json message,
  String peer, {
  String? room,
  required Iterable<Json> before,
  required Future<Json> Function(String id) reveal,
}) async {
  final me = ref.read(liveProvider).me?.id;
  if (me == null ||
      me == peer ||
      ref.read(_playground) != null ||
      !canOpenPage(context)) {
    return false;
  }
  final submitted = await pushPage<bool>(
    context,
    (_) => _Help75(
      owner: me,
      peer: peer,
      room: room,
      message: message['id'] as String,
      handover: message['locked'] == true ? null : _Handover84(before, reveal),
    ),
    private: true,
  );
  if (submitted != true ||
      !context.mounted ||
      ref.read(liveProvider).me?.id != me) {
    return false;
  }
  await ref.read(liveProvider.notifier).refresh();
  return true;
}

class _Help75 extends ConsumerStatefulWidget {
  const _Help75({
    required this.owner,
    this.peer,
    this.room,
    this.message,
    this.handover,
    this.queue = false,
    this.part,
  });
  final String owner;

  /// Opens on the requests waiting for a reviewer.
  final bool queue;
  final String? peer, room, message;

  /// Readable messages the reporter may choose to include.
  final _Handover84? handover;

  /// Only `private` reports or `support` requests in the queue.
  final String? part;
  @override
  ConsumerState<_Help75> createState() => _HelpState75();
}

class _HelpState75 extends ConsumerState<_Help75> with WidgetsBindingObserver {
  final text = TextEditingController();
  String draftId = _newId();
  late bool queue = widget.queue;
  bool busy = false, hidden = false, composing = false;
  Json? detail, listing;
  String? id, error;
  int page = 0, epoch = 0;
  int? suspend;

  /// Takes the reported words, or the whole open group, off the site.
  bool remove = false;
  bool get reporting => widget.peer != null;

  /// How many messages go with the report, counting the reported one.
  late int shared = math.min(6, widget.handover?.lines.length ?? 0);
  late String reason = reporting ? 'abuse' : 'technical';
  bool current() =>
      mounted &&
      canOpenPage(context) &&
      ref.read(_playground) == null &&
      ref.read(liveProvider).me?.id == widget.owner &&
      (!queue || ref.read(liveProvider).safety67['admin'] == true);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (current()) unawaited(load());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    text.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    setState(() {
      hidden = state != AppLifecycleState.resumed;
      if (hidden) {
        epoch++;
        busy = false;
        detail = null;
        id = null;
        if (queue) text.clear();
      }
    });
    if (!hidden && current()) unawaited(load());
  }

  Future<Json?> call(String task, FutureOr<Json> fields) async {
    if (!current() || busy || hidden) return null;
    final run = ++epoch;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await ref.read(liveProvider.notifier)._requestJson({
        'op': 'safety67',
        'choice': 'help75',
        'task': task,
        'viewer': widget.owner,
        'queue': queue,
        ...await fields,
      });
      return current() && run == epoch && data['ok'] == true ? data : null;
    } catch (e) {
      if (current() && run == epoch) {
        setState(() => error = _liveError(e is CommunityError ? e.code : null));
      }
      return null;
    } finally {
      if (mounted && run == epoch) setState(() => busy = false);
    }
  }

  Future<void> load({int? target}) async {
    final n = target ?? page;
    final next = await call('list', {
      'page': n,
      if (queue && widget.part != null) 'part': widget.part,
    });
    if (next != null && current()) {
      setState(() {
        page = n;
        listing = next;
        detail = null;
        id = null;
      });
    }
  }

  void reset() {
    detail = null;
    id = null;
    error = null;
    text.clear();
    composing = false;
    suspend = null;
    remove = false;
    draftId = _newId();
  }

  Future<Json> draft(String scope, String note) async => {
    'id': draftId,
    'reason': reason,
    'scope': scope,
    if (!reporting) 'note': note,
    if (reporting) ...{
      'peer': widget.peer,
      'message': widget.message,
      if (widget.room != null) 'room': widget.room,
      if (shared > 0) ...{
        'thread': await widget.handover!.keys(shared),
        'disclose': true,
      },
    },
  };

  Future<void> submit() async {
    final key = id;
    final note = text.text.trim();
    if (!reporting && note.isEmpty) return;
    final scope = reporting
        ? (widget.room == null ? 'direct' : 'group')
        : 'support';
    final next = await call(
      key != null ? 'resolve' : 'create',
      key != null
          ? {
              'id': key,
              'answer': note,
              if (suspend != null) 'suspend': suspend,
              if (remove) 'remove': true,
            }
          : draft(scope, note),
    );
    if (!mounted || next == null || !current()) return;
    if (reporting) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('اتسجّل البلاغ للمراجعة.'))),
      );
      closePage(context, true);
      return;
    }
    setState(reset);
    await load(target: 0);
  }

  Future<void> revoke() async {
    if (await call('revoke', {'id': id}) != null && current()) {
      setState(reset);
      await load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final admin = state.safety67['admin'] == true;
    if (state.me?.id != widget.owner ||
        ref.watch(_playground) != null ||
        !state.extended72 ||
        hidden) {
      return const Scaffold();
    }
    if (queue && !admin) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.tr('المشاركة لم تعد متاحة.'))),
      );
    }
    final c = Theme.of(context).colorScheme;
    final item = detail;
    final selected = reporting
        ? widget.room == null
              ? 'direct'
              : 'group'
        : 'support';
    final rows = _tieItems(listing?['items']);
    final reasons = reporting
        ? ['abuse', 'privacy', 'spam', 'minor']
        : ['technical', 'idea', 'privacy', 'minor'];
    final responding = item != null && queue && item['closed'] != true;
    final enabled = !busy && !state.offline;
    Widget title(String value) => Text(
      value,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    );
    Widget words(String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        value,
        textDirection: contentDirection(value, null),
        style: TextStyle(color: c.onSurface, height: 1.6),
      ),
    );
    return Scaffold(
      key: const ValueKey('help75'),
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            reporting
                ? context.tr('إبلاغ عن الرسالة')
                : switch (widget.part) {
                    'private' => context.tr('بلاغات الرسايل والمجموعات'),
                    'support' => context.tr('طلبات الدعم'),
                    _ => context.tr('الدعم والبلاغات'),
                  },
          ),
        ),
        actions: [
          if (!reporting && item == null && !composing)
            IconButton(
              onPressed: enabled ? () => load() : null,
              icon: const Icon(Icons.refresh),
              tooltip: context.tr('تحديث'),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 670),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(15, 12, 15, 40),
              children: [
                if (busy) const LinearProgressIndicator(),
                if (error != null)
                  Text(error!, style: TextStyle(color: c.error)),
                if (listing?['staffed'] == false)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      context.tr(
                        'لسه مفيش مشرف متاح. هنحفظ طلبك، لكن الرد مش مضمون.',
                      ),
                      style: TextStyle(color: c.error, height: 1.6),
                    ),
                  ),
                if (!reporting && (item != null || composing))
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: busy ? null : () => setState(reset),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: Text(
                        queue
                            ? context.tr('صندوق المراجعة')
                            : context.tr('طلباتي'),
                      ),
                    ),
                  ),
                if (reporting || composing) ...[
                  title(_helpTopic75(context, selected)),
                  Wrap(
                    spacing: 7,
                    children: [
                      for (final code in reasons)
                        ChoiceChip(
                          key: ValueKey('help75-reason-$code'),
                          selected: reason == code,
                          label: Text(_helpReason75(context, code)),
                          onSelected: busy
                              ? null
                              : (_) => setState(() => reason = code),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (reporting) ...[
                  if (widget.handover case final handover?) ...[
                    title(context.tr('تشارك إيه مع الإدارة؟')),
                    const SizedBox(height: 4),
                    Text(
                      context.tr(
                        'رسايلك مقفولة ومحدش من الإدارة يقدر يقراها. الكلام اللي تختاره هنا بس هيتفتح لمراجعة البلاغ، وهيتمسح بعد القرار.',
                      ),
                      style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      children: [
                        for (final count in {
                          if (handover.lines.length > 1)
                            math.min(6, handover.lines.length),
                          // Two nearly equal amounts are no choice.
                          if (handover.lines.length > 8)
                            math.min(
                              _Handover84.most + 1,
                              handover.lines.length,
                            ),
                          1,
                          0,
                        })
                          ChoiceChip(
                            key: ValueKey('help84-share-$count'),
                            showCheckmark: false,
                            selected: shared == count,
                            label: Text(switch (count) {
                              0 => context.tr('من غير الكلام'),
                              1 => context.tr('الرسالة دي بس'),
                              _ => context.tr('الرسالة و{0} قبلها', [
                                MaterialLocalizations.of(
                                  context,
                                ).formatDecimal(count - 1),
                              ]),
                            }),
                            onSelected: busy
                                ? null
                                : (_) => setState(() => shared = count),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (shared == 0)
                      Text(
                        context.tr(
                          'هيوصل السبب بس. من غير الكلام صعب المراجعة توصل لقرار.',
                        ),
                      )
                    else
                      _Transcript84(handover.last(shared), own: true),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    context.tr(
                      'البلاغ هيخفي الرسالة عندك. تقدر تتابعه من الدعم والبلاغات.',
                    ),
                  ),
                ],
                if (item != null)
                  Paper(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        title(_helpTopic75(context, item['scope'])),
                        Text(_helpReason75(context, item['reason'])),
                        if (item['room'] case final String room)
                          Text(
                            context.tr('المجموعة: {0}', [room]),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        if (item['note'] case final String note) words(note),
                        if (item['copy'] case final String copy) ...[
                          Text(
                            context.tr(
                              'نسخة اختار صاحب البلاغ يشاركها. ما نقدرش نتحقق من نصها.',
                            ),
                            style: TextStyle(color: c.error),
                          ),
                          words(copy),
                          if (!queue)
                            TextButton(
                              onPressed: enabled ? revoke : null,
                              child: Text(context.tr('امسح النسخة')),
                            ),
                        ],
                        if (item['thread'] case final List<dynamic> thread) ...[
                          const SizedBox(height: 10),
                          Text(
                            queue
                                ? context.tr(
                                    'الكلام ده مقروء من الرسايل الأصلية نفسها. هيتمسح أول ما تقفل البلاغ.',
                                  )
                                : context.tr(
                                    'ده اللي شاركته مع الإدارة. هيتمسح بعد القرار.',
                                  ),
                            style: TextStyle(
                              color: c.onSurfaceVariant,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _Transcript84(thread.cast<Json>(), own: !queue),
                          if (!queue)
                            TextButton(
                              key: const ValueKey('help84-revoke'),
                              onPressed: enabled ? revoke : null,
                              child: Text(context.tr('امسح النسخة')),
                            ),
                          if (item['whole'] case final Json whole)
                            FilledButton.tonalIcon(
                              key: const ValueKey('help87-whole'),
                              onPressed: () => _openWatch87(
                                context,
                                whole['room'] as String,
                                item['room'] as String,
                                line: whole['line'] as String?,
                              ),
                              icon: const Icon(Icons.forum_outlined),
                              label: Text(context.tr('اقرا كلام المجموعة كله')),
                            ),
                        ] else if (queue &&
                            item['scope'] != 'support' &&
                            item['copy'] == null &&
                            item['closed'] != true)
                          words(
                            context.tr('صاحب البلاغ اختار ما يشاركش الكلام.'),
                          ),
                        if (item['answer'] case final String answer) ...[
                          title(context.tr('ردّ الدعم')),
                          words(answer),
                        ],
                      ],
                    ),
                  ),
                if (composing || responding) ...[
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('help75-text'),
                    controller: text,
                    enabled: !busy,
                    maxLength: 500,
                    minLines: 3,
                    maxLines: 6,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: !responding
                          ? null
                          : item['scope'] == 'support'
                          ? context.tr('ردّك على صاحب الطلب')
                          : context.tr('ردّك على صاحب البلاغ'),
                      alignLabelWithHint: true,
                      hintText: context.tr('من غير أسماء أو أرقام أو كلمات سر'),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
                if (responding &&
                    const {'room', 'meet'}.contains(item['scope']))
                  CheckboxListTile(
                    key: const ValueKey('help87-remove'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: remove,
                    title: Text(
                      item['scope'] == 'meet'
                          ? context.tr('احذف الكلام ده')
                          : item['what'] == 'group'
                          ? context.tr('وقّف المجموعة')
                          : context.tr('احذف الرسالة من المجموعة'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      item['scope'] == 'meet'
                          ? item['what'] == 'why'
                                ? context.tr('هيختفي من عند أي حد يقابله.')
                                : context.tr('هيختفي من عند الطرفين.')
                          : item['what'] == 'group'
                          ? context.tr(
                              'الأعضاء يقدروا يقروا القديم. محدش يدخل أو يكتب لحد ما المالك يرجّعها.',
                            )
                          : context.tr(
                              'لو سبتها، الرسالة هتفضل ومش هتختفي تاني ببلاغات جديدة.',
                            ),
                    ),
                    onChanged: enabled
                        ? (value) => setState(() => remove = value == true)
                        : null,
                  ),
                if (responding && item['scope'] != 'support')
                  _Suspend86(
                    hours: suspend,
                    choose: enabled
                        ? (value) => setState(() => suspend = value)
                        : null,
                  ),
                if (composing || responding || reporting) ...[
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const ValueKey('help75-send'),
                    onPressed:
                        !enabled ||
                            (!reporting && text.text.trim().isEmpty) ||
                            listing == null
                        ? null
                        : submit,
                    child: Text(
                      reporting
                          ? shared > 0
                                ? context.tr('ابعت البلاغ والكلام ده')
                                : context.tr('ابعت البلاغ')
                          : responding
                          ? item['scope'] == 'support'
                                ? context.tr('ردّ واقفل الطلب')
                                : context.tr('ردّ واقفل البلاغ')
                          : context.tr('إرسال'),
                    ),
                  ),
                  if (reporting)
                    TextButton(
                      onPressed: !enabled
                          ? null
                          : () async {
                              await _blockLive(context, ref, widget.peer!);
                              if (mounted &&
                                  current() &&
                                  ref
                                          .read(liveProvider)
                                          .board
                                          ?.members[widget.peer] ==
                                      null) {
                                closePage(this.context, false);
                              }
                            },
                      child: Text(context.tr('حظر الشخصية')),
                    ),
                ],
                if (!reporting && !composing && item == null) ...[
                  if (admin && widget.part == null)
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final value in [false, true])
                          ChoiceChip(
                            key: ValueKey('help75-queue-$value'),
                            selected: queue == value,
                            label: Text(
                              value
                                  ? context.tr('صندوق المراجعة')
                                  : context.tr('طلباتي'),
                            ),
                            onSelected: busy
                                ? null
                                : (_) {
                                    setState(() {
                                      reset();
                                      queue = value;
                                      listing = null;
                                    });
                                    unawaited(load(target: 0));
                                  },
                          ),
                      ],
                    ),
                  if (!queue)
                    FilledButton.tonalIcon(
                      key: const ValueKey('help75-new'),
                      onPressed: !enabled || listing == null
                          ? null
                          : () => setState(() => composing = true),
                      icon: const Icon(Icons.add),
                      label: Text(context.tr('طلب مساعدة')),
                    ),
                  const SizedBox(height: 12),
                  if (rows.isEmpty && !busy && listing != null)
                    Text(context.tr('مفيش طلبات هنا دلوقتي.')),
                  for (final row in rows)
                    ListTile(
                      key: ValueKey("help75-item-${row['id']}"),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${_helpTopic75(context, row['scope'])} · ${_helpReason75(context, row['reason'])}',
                      ),
                      subtitle: Text(
                        '${row['closed'] == true ? context.tr('الطلب اتقفل') : context.tr('قيد المراجعة')} · ${_age(context, DateTime.parse(row['at'] as String))}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: !enabled
                          ? null
                          : () async {
                              final value = await call('read', {
                                'id': row['id'],
                              });
                              if (value != null && current()) {
                                setState(() {
                                  detail = value;
                                  id = row['id'] as String;
                                });
                              }
                            },
                    ),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      if (page > 0)
                        TextButton(
                          onPressed: enabled
                              ? () => load(target: page - 1)
                              : null,
                          child: Text(context.tr('السابق')),
                        ),
                      if (listing?['more'] == true)
                        TextButton(
                          onPressed: enabled
                              ? () => load(target: page + 1)
                              : null,
                          child: Text(context.tr('التالي')),
                        ),
                    ],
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
