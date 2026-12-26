part of 'network.dart';

List<Json> _round69(LiveState state, String key) {
  final list = (state.place69['rounds'] as Json?)?[key];
  if (list is! List ||
      (!list.whereType<Json>().any((r) => r['member'] == state.me?.id) &&
          _choice81(state, key) == null &&
          !_prompts70(
            state,
          ).any((q) => q['id'] == key && q['member'] == state.me?.id))) {
    return const [];
  }
  return list.whereType<Json>().toList();
}

/// Choices without words arrive as totals. Only the reader's own is marked.
Json? _ballots81(LiveState state, String key) =>
    (state.place69['ballots81'] as Json?)?[key] as Json?;

int? _choice81(LiveState state, String key) =>
    _ballots81(state, key)?['mine'] as int?;

/// The reader has answered this prompt, with or without reasons.
bool _answered81(LiveState state, String key) =>
    _choice81(state, key) != null ||
    _round69(state, key).any((r) => r['member'] == state.me?.id);

/// The profile shortcut never hints at someone else's participation until
/// the reader has independently answered that exact prompt.
class _PlaceProfile69 extends ConsumerWidget {
  const _PlaceProfile69({required this.person});
  final String person;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(liveProvider);
    if (!_community72(ref) ||
        !placeRounds69.keys.any(
          (id) => _round69(state, id).any((r) => r['member'] == person),
        )) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      key: const ValueKey('place-profile69'),
      icon: const SizedBox(
        width: 35,
        height: 28,
        child: CharacterScene.invite(),
      ),
      onPressed: () => _openPlace69(context, person: person),
      label: Text(context.tr('لو كنت مكاني')),
    );
  }
}

Future<void> _openPlace69(
  BuildContext context, {
  String? scenario,
  String? person,
  int? choice,
}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  final viewer = state.me?.id;
  if (viewer == null || !_scopeCommunity72(scope)) return;
  final start =
      scenario ??
      placeRounds69.keys.firstWhere((key) {
        if (person == null &&
            Localizations.localeOf(context).languageCode != 'ar' &&
            officialRounds75.containsKey(key)) {
          return false;
        }
        final rows = _round69(state, key);
        return person == null
            ? !_answered81(state, key)
            : rows.any((r) => r['member'] == person);
      }, orElse: () => placeRounds69.keys.first);
  if (!placeRounds69.containsKey(start) &&
      !_prompts70(state).any((q) => q['id'] == start)) {
    return;
  }
  await _detail94(
    context,
    (_) => _Place69(
      viewer: viewer,
      start: start,
      person: person,
      choice: scenario == null ? null : choice,
    ),
  );
  scope.read(liveProvider.notifier).endAnswers();
}

class _Place69 extends ConsumerStatefulWidget {
  const _Place69({
    required this.viewer,
    required this.start,
    this.person,
    this.choice,
  });
  final String viewer, start;
  final String? person;

  /// Marked on the way here. It still waits for the member's confirmation.
  final int? choice;
  @override
  ConsumerState<_Place69> createState() => _PlaceState69();
}

class _PlaceState69 extends ConsumerState<_Place69> {
  final _action = TextEditingController();
  final _why = TextEditingController();
  final _comparison71 = GlobalKey();
  final _scroll = ScrollController();
  late String current = widget.start;
  late int? choice = widget.choice;
  int _sort93 = 0;
  bool reveal = false, sending = false, writing = false;
  (String, String)? preview;
  String? error;
  bool get dirty =>
      _action.text.trim().isNotEmpty || _why.text.trim().isNotEmpty;
  bool get available =>
      mounted &&
      !sending &&
      canOpenPage(context) &&
      _readCommunity72(ref) &&
      ref.read(liveProvider).me?.id == widget.viewer;

  @override
  void dispose() {
    _action.dispose();
    _why.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<bool> _leave() async {
    if (!available) return false;
    if (!dirty) return true;
    return _confirmAction(
      context,
      context.tr('عندك تعديلات مش محفوظة'),
      context.tr('لو تجاهلت التعديلات هتفقد الكلام اللي كتبته.'),
      context.tr('تجاهل التعديلات'),
    );
  }

  void _reset(String key) {
    FocusScope.of(context).unfocus();
    _action.clear();
    _why.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      current = key;
      _sort93 = 0;
      choice = null;
      writing = false;
      preview = null;
      error = null;
    });
  }

  Future<void> _select(String key) async {
    if (await _leave() && available) _reset(key);
  }

  void _review() {
    if (!available) return;
    try {
      final words = placeWords69(_action.text, _why.text);
      FocusScope.of(context).unfocus();
      setState(() {
        preview = words;
        error = null;
      });
    } on CommunityError catch (e) {
      setState(
        () => error = e.code == 'gh_invalid'
            ? context.tr(
                'اكتب تصرّفك وسببه في جملتين مختلفتين، كل جملة من ٦ لـ٢٤٠ حرف.',
              )
            : errorText(e),
      );
    }
  }

  Future<void> _send(Json data, {bool reset = false}) async {
    if (!available) return;
    setState(() => sending = true);
    try {
      final ok = await _act(context, ref, 'place69', {
        'scenario': current,
        ...data,
      });
      if (ok && mounted && reset) _reset(current);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _takeBack81() async {
    if (!available) return;
    final accepted = await _confirmAction(
      context,
      context.tr('سحب الاختيار'),
      context.tr(
        'اختيارك هيتشال من العدد، ومش هتشوف النتيجة غير لما تختار تاني.',
      ),
      context.tr('سحب'),
    );
    if (accepted && available) await _send({'task': 'unvote'}, reset: true);
  }

  Future<void> _decide71(Json first) async {
    if (!available || first['member'] != widget.viewer) return;
    final id = current;
    final ok = await pushPage<bool>(
      context,
      (_) => _Decision71(
        viewer: widget.viewer,
        scenario: id,
        answer: first['id'] as String,
      ),
      private: true,
    );
    if (ok != true || !available || id != current) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _comparison71.currentContext;
      if (available && current == id && target != null) {
        Scrollable.ensureVisible(target, alignment: .2);
      }
    });
  }

  Future<void> _undo71(Json row) async {
    if (!available || row['member'] != widget.viewer) return;
    final date = (row['second71'] as Json)['created_at'];
    final confirmed = await _confirmAction(
      context,
      context.tr('سحب القرار التاني'),
      context.tr(
        'إجابتك الأولى هتفضل موجودة. هتحتاج تجاوب تاني عشان تشوف المقارنة.',
      ),
      context.tr('سحب'),
    );
    if (confirmed && available) {
      await _send({
        'task': 'withdrawSecond',
        'answer': row['id'],
        'created_at': date,
      });
    }
  }

  Future<void> _withdraw(Json row, {bool answer = false}) async {
    if (!available || row['member'] != widget.viewer) return;
    final accepted = await _confirmAction(
      context,
      context.tr('سحب المشاركة'),
      answer
          ? context.tr(
              'هتتمسح إجابتك والردود عليها وتعليقاتك هنا. هتحتاج تجاوب تاني عشان تشوف باقي الآراء.',
            )
          : context.tr('هتتمسح مشاركتك والردود عليها.'),
      context.tr('سحب'),
    );
    if (accepted && available) {
      await _send({'task': 'withdraw', 'id': row['id']}, reset: answer);
    }
  }

  Future<void> _comment(Json answer, [Json? to]) async {
    if (!available) return;
    final text = await showPageDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CommentPlace69(
        scenario: current,
        answer: answer['id'] as String,
        target: to?['id'] as String?,
      ),
    );
    if (text == null || !available) return;
    await _send({
      'task': 'comment',
      'answer': answer['id'],
      if (to != null) 'target': to['id'],
      'body': text,
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    if (!_community72(ref) || state.me?.id != widget.viewer) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final prompts = _prompts70(state);
    final custom = prompts.where((q) => q['id'] == current).firstOrNull;
    final seeded = placeRounds69[current];
    if (seeded == null && custom == null) {
      return Scaffold(
        appBar: AppBar(
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(context.tr('لو كنت مكاني')),
          ),
        ),
        body: Center(child: Text(context.tr('المشاركة دي مبقتش متاحة.'))),
      );
    }
    final host = custom?['member'] as String?;
    final author = host == widget.viewer;
    // User-written text remains literal, regardless of the UI language.
    final options = _options71(context, current, custom);
    final detail = _detailText71(context, state, current);
    final promptText = seeded != null
        ? context.tr(seeded.prompt)
        : custom!['prompt'] as String;
    final rows = _round69(state, current);
    // The connected feed sends a short page of a busy question's answers.
    final totals = (state.place69['totals'] as Json?)?[current] as Json?;
    final answers = totals?['answers'] as int? ?? rows.length;
    final ballots = _ballots81(state, current);
    final quiet = ballots?['mine'] as int?;
    final focus = widget.person;
    if (focus != null) {
      final index = rows.indexWhere((r) => r['member'] == focus);
      if (index > 0) rows.insert(0, rows.removeAt(index));
    }
    final c = Theme.of(context).colorScheme;
    final read = author || rows.isNotEmpty || quiet != null;
    final own = rows.where((r) => r['member'] == widget.viewer).firstOrNull;
    // Two open answers can have different actions behind the same last option.
    final vote = own?['vote'] ?? quiet;
    final mine = vote == options.length - 1 ? null : vote;
    // Filter only the answers on screen. The poll and its totals are unchanged.
    final order = <int, String>{
      0: context.tr('الكل'),
      if (mine != null &&
          rows.any((r) => r['vote'] == mine && r['member'] != widget.viewer))
        1: context.tr('نفس اختياري'),
      if (mine != null && rows.any((r) => r['vote'] != mine))
        2: context.tr('اختيار مختلف'),
      if (rows.any(
        (r) =>
            r['second71'] != null &&
            (r['second71'] as Json)['vote'] != r['vote'],
      ))
        3: context.tr('غيّروا اختيارهم'),
    };
    final sort = order.containsKey(_sort93) ? _sort93 : 0;
    final visible = rows.where(
      (r) => switch (sort) {
        1 => r['vote'] == mine,
        2 => r['vote'] != mine,
        3 =>
          r['second71'] != null && (r['second71'] as Json)['vote'] != r['vote'],
        _ => true,
      },
    );
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final now = dailyRound75(DateTime.now());
    final featured = officialRounds75.containsKey(current);
    final ids = [...starterRounds69.keys, if (featured) current];
    final picked = ids.where((id) => _answered81(state, id)).toSet();
    final answered = (state.place69['answered'] as List? ?? const []).toSet();
    final followUps = [
      if (!featured) ...starterRounds69.keys,
      if (arabic || featured) ...editorialOrder75(featured ? current : now),
      if (featured) ...starterRounds69.keys,
    ];
    final next = followUps
        .where(
          (id) =>
              id != current && !answered.contains(id) && !picked.contains(id),
        )
        .firstOrNull;
    final prompt = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _prompt(read, promptText, host: host, author: author),
        if (read) ...[
          const SizedBox(height: 12),
          _poll(rows, c, options, totals?['counts'] as List?, answers, ballots),
          if (quiet != null) ...[
            const SizedBox(height: 12),
            if (writing)
              _writer(c, options, custom != null, fixed: quiet)
            else
              _sayWhy81(c),
            if (!writing && next != null) ...[
              const SizedBox(height: 12),
              _another81(next),
            ],
          ],
          if (detail != null) ...[
            const SizedBox(height: 12),
            if (own != null && own['sample'] != true) _Decision93(own, options),
            _Detail71(
              detail,
              decide:
                  own != null &&
                      own['sample'] != true &&
                      own['second71'] == null
                  ? () => _decide71(own)
                  : null,
            ),
          ],
          if (custom != null) ...[
            const SizedBox(height: 12),
            if (own != null &&
                own['sample'] != true &&
                _conclusion70(state, current) == null)
              SwitchListTile.adaptive(
                key: const ValueKey('place-result93'),
                contentPadding: EdgeInsets.zero,
                value: own['quietResult93'] != true,
                title: Text(context.tr('بلّغني لما صاحب الموقف يحكي اللي حصل')),
                subtitle: state.safety67['quietWatch'] == true
                    ? Text(context.tr('تحديثات النقاشات مكتومة في الإعدادات'))
                    : null,
                onChanged: sending || state.offline || state.busy
                    ? null
                    : (enabled) => _send({
                        'task': 'result93',
                        'id': own['id'],
                        'enabled': enabled,
                      }),
              ),
            _PlaceReturn70(scenario: current),
          ],
        ],
      ],
    );
    final panel = read
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (author && rows.isEmpty && ballots == null) ...[
                Paper(
                  key: const ValueKey('place-waiting70'),
                  child: Column(
                    children: [
                      const SizedBox(
                        width: 84,
                        height: 56,
                        child: CharacterScene.listen(),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        context.tr(
                          'الموقف اتنشر. أول ما حد يجاوب، هتقدر تسأله عن اختياره هنا.',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (order.length > 1 && rows.length > 1) ...[
                Wrap(
                  spacing: 6,
                  children: [
                    for (final item in order.entries)
                      ChoiceChip(
                        key: ValueKey('place-filter93-${item.key}'),
                        label: Text(item.value),
                        showCheckmark: false,
                        selected: sort == item.key,
                        onSelected: (_) => setState(() => _sort93 = item.key),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              for (final row in visible) ...[
                _answer(state, row, rows, c, options, host),
                const SizedBox(height: 12),
              ],
              if (answers > rows.length &&
                  ref.read(liveProvider.notifier).canShowAnswers(current)) ...[
                OutlinedButton(
                  key: const ValueKey('place-more-answers'),
                  onPressed: sending || state.busy
                      ? null
                      : () => ref
                            .read(liveProvider.notifier)
                            .showAnswers(current),
                  child: Text(context.tr('اعرض إجابات أكتر')),
                ),
                const SizedBox(height: 12),
              ],
              if (next != null && (quiet == null || writing)) _another81(next),
            ],
          )
        : _ask81(c, options);
    return PopScope(
      canPop: !sending && !dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !await _leave() || !context.mounted || !available) return;
        closePage(context);
      },
      child: Scaffold(
        key: const ValueKey('place69'),
        appBar: AppBar(
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(context.tr('لو كنت مكاني')),
          ),
          actions: [
            if (state.safety67['shelf94'] == true)
              _MarkPlace94(current, disabled: sending),
            if (seeded != null)
              IconButton(
                key: const ValueKey('place-share75'),
                onPressed: sending
                    ? null
                    : () => _shareScenario75(context, current),
                tooltip: context.tr('شارك الموقف'),
                icon: const Icon(Icons.ios_share_rounded),
              ),
            IconButton(
              key: const ValueKey('place-create70'),
              tooltip: context.tr('اسأل عن موقفك'),
              onPressed: sending ? null : _newQuestion,
              icon: const Icon(Icons.add_circle_outline_rounded),
            ),
            if (read)
              IconButton(
                key: const ValueKey('place-mask69'),
                onPressed: () => setState(() => reveal = !reveal),
                tooltip: reveal
                    ? context.tr('إخفاء الألقاب')
                    : context.tr('إظهار الألقاب'),
                icon: Icon(
                  reveal
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, size) {
              final wide =
                  size.maxWidth >= 880 &&
                  MediaQuery.textScalerOf(context).scale(16) < 22;
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 1040 : 640),
                  child: SingleChildScrollView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final id in ids)
                              ChoiceChip(
                                key: ValueKey('place-scenario69-$id'),
                                showCheckmark: false,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 7,
                                ),
                                labelPadding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                selected: id == current,
                                selectedColor: c.primary,
                                labelStyle: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: id == current
                                      ? c.onPrimary
                                      : c.onSurface,
                                ),
                                avatar: picked.contains(id)
                                    ? Icon(
                                        Icons.done_rounded,
                                        size: 17,
                                        color: id == current
                                            ? c.onPrimary
                                            : c.primary,
                                      )
                                    : null,
                                label: Text(
                                  officialRounds75[id]?.title ??
                                      context.tr(placeRounds69[id]!.title),
                                ),
                                onSelected: sending
                                    ? null
                                    : (selected) {
                                        if (selected) _select(id);
                                      },
                              ),
                          ],
                        ),
                        Align(
                          alignment: Alignment.center,
                          child: TextButton.icon(
                            key: const ValueKey('place-library75'),
                            icon: const Icon(
                              Icons.collections_bookmark_outlined,
                              size: 18,
                            ),
                            label: Text(
                              arabic
                                  ? context.tr('مواقف من غريب')
                                  : context.tr('مواقف غريب بالعربي'),
                            ),
                            onPressed: sending ? null : _showLibrary75,
                          ),
                        ),
                        if (prompts.isNotEmpty)
                          Align(
                            alignment: Alignment.center,
                            child: TextButton.icon(
                              key: const ValueKey('place-list70'),
                              icon: const Icon(Icons.forum_outlined, size: 18),
                              label: Text(context.tr('مواقف من الناس')),
                              onPressed: sending ? null : _showQuestions,
                            ),
                          ),
                        const SizedBox(height: 10),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 5, child: prompt),
                              const SizedBox(width: 18),
                              Expanded(flex: 6, child: panel),
                            ],
                          )
                        else ...[
                          prompt,
                          const SizedBox(height: 12),
                          panel,
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _newQuestion() async {
    if (!await _leave() || !mounted || !available) return;
    if (dirty) _reset(current);
    final id = await _writePlace70(context);
    if (id != null && available) _reset(id);
  }

  Future<void> _showLibrary75() async {
    if (!available) return;
    final today = dailyRound75(DateTime.now());
    final ids = editorialOrder75(today);
    final picked = await showPageSheet<String>(
      context: context,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final state = ref.watch(liveProvider);
          if (state.me?.id != widget.viewer || !_community72(ref)) {
            return const SizedBox.shrink();
          }
          final done = (state.place69['answered'] as List? ?? const []).toSet();
          return SizedBox(
            height: MediaQuery.sizeOf(ctx).height * .70,
            child: ListView.builder(
              key: const ValueKey('place-library-list75'),
              padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 28),
              itemCount: ids.length,
              itemBuilder: (context, index) {
                final id = ids[index];
                final row = officialRounds75[id]!;
                return ListTile(
                  key: ValueKey('place-library-open75-$id'),
                  selected: current == id,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  title: Text(
                    id == today ? ctx.tr('موقف النهارده') : row.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    row.prompt,
                    textDirection: TextDirection.rtl,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(height: 1.55),
                  ),
                  trailing: Icon(
                    done.contains(id)
                        ? Icons.done_rounded
                        : Icons.chevron_right_rounded,
                  ),
                  onTap: () => closePage<String>(ctx, id),
                );
              },
            ),
          );
        },
      ),
    );
    if (picked != null &&
        available &&
        picked != current &&
        officialRounds75.containsKey(picked)) {
      await _select(picked);
    }
  }

  Future<void> _showQuestions() async {
    if (!available) return;
    final id = await showPageSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final state = ref.watch(liveProvider);
          final prompts = _prompts70(state);
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * .72,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
              children: [
                Text(
                  ctx.tr('مواقف من الناس'),
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (final prompt in prompts) ...[
                  ListTile(
                    key: ValueKey("place-open70-${prompt['id']}"),
                    contentPadding: EdgeInsets.zero,
                    selected: prompt['id'] == current,
                    leading: Icon(
                      prompt['member'] == widget.viewer
                          ? Icons.edit_note_rounded
                          : _answered81(state, prompt['id'] as String)
                          ? Icons.done_rounded
                          : Icons.question_answer_outlined,
                    ),
                    title: Text(
                      prompt['prompt'] as String,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => closePage(ctx, prompt['id'] as String),
                  ),
                  const Divider(),
                ],
                if (prompts.isEmpty) Text(ctx.tr('المشاركة دي مبقتش متاحة.')),
              ],
            ),
          );
        },
      ),
    );
    if (id != null && id != current && available) await _select(id);
  }

  Future<void> _deleteQuestion() async {
    if (!available) return;
    final accepted = await _confirmAction(
      context,
      context.tr('حذف الموقف'),
      ref.read(_playground) == null
          ? context.tr('هيتمسح الموقف وكل الاختيارات والردود عليه.')
          : context.tr('هيتمسح الموقف وكل الاختيارات والردود عليه من التجربة.'),
      context.tr('حذف'),
    );
    if (!accepted || !available) return;
    final id = current;
    await _send({'task': 'delete'});
    if (mounted &&
        available &&
        !_prompts70(ref.read(liveProvider)).any((q) => q['id'] == id)) {
      closePage(context);
    }
  }

  Future<void> _manage(String id, String author, String action) async {
    if (!available) return;
    final isPrompt = id == current;
    if (isPrompt && !await _leave()) return;
    if (!mounted || !available) return;
    if (action == 'block') {
      await _blockLive(context, ref, author);
      return;
    }
    String? reason;
    if (action == 'report') {
      reason = await showPageDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(ctx.tr('ما سبب البلاغ؟')),
          children: [
            for (final opt in [
              ('abuse', ctx.tr('إساءة أو تنمّر')),
              ('privacy', ctx.tr('كشف بيانات شخصية')),
              ('spam', ctx.tr('إزعاج أو محتوى متكرر')),
            ])
              SimpleDialogOption(
                padding: const EdgeInsets.all(16),
                onPressed: () => closePage(ctx, opt.$1),
                child: Text(opt.$2),
              ),
            if (ref.read(_playground) != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  ctx.tr('البلاغ هنا تجريبي وبيخفي المشاركة عندك بس.'),
                ),
              ),
            TextButton(
              onPressed: () => closePage<String>(ctx),
              child: Text(ctx.tr('إلغاء')),
            ),
          ],
        ),
      );
      if (reason == null) return;
    } else if (!await _confirmAction(
      context,
      context.tr('إخفاء'),
      context.tr('المشاركة وردودها هتختفي عندك بس.'),
      context.tr('إخفاء'),
    )) {
      return;
    }
    if (!mounted || !available) return;
    await _send({
      'task': action,
      'id': id,
      if (reason != null) 'reason': reason,
    });
    if (isPrompt &&
        mounted &&
        available &&
        !_prompts70(ref.read(liveProvider)).any((q) => q['id'] == id)) {
      closePage(context);
    }
  }

  Widget _actions70(String id, String member, {Color? color}) =>
      PopupMenuButton<String>(
        key: ValueKey('place-more70-$id'),
        icon: Icon(Icons.more_horiz_rounded, color: color),
        enabled: !sending,
        onSelected: (action) => _manage(id, member, action),
        itemBuilder: (ctx) => [
          PopupMenuItem(value: 'hide', child: Text(ctx.tr('إخفاء'))),
          PopupMenuItem(value: 'report', child: Text(ctx.tr('إبلاغ'))),
          PopupMenuItem(value: 'block', child: Text(ctx.tr('حظر الشخصية'))),
        ],
      );

  Widget _prompt(
    bool read,
    String promptText, {
    required String? host,
    required bool author,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Color(0xff42348a), Color(0xff30275c)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  author
                      ? context.tr('موقفك')
                      : read
                      ? context.tr('نفس الموقف، أكتر من تصرّف')
                      : context.tr('إجابتك الأول'),
                  style: const TextStyle(
                    color: Color(0xffffd79c),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(
                width: 72,
                height: 44,
                child: CharacterScene.invite(),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            promptText,
            textDirection: contentDirection(promptText, null),
            style: const TextStyle(
              fontSize: 18,
              height: 1.6,
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (host != null)
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (author)
                  TextButton.icon(
                    key: const ValueKey('place-delete70'),
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: sending ? null : _deleteQuestion,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: Text(context.tr('حذف الموقف')),
                  )
                else ...[
                  TextButton(
                    key: const ValueKey('place-host70'),
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: () => _profile(context, host, revealed: reveal),
                    child: Text(context.tr('صاحب الموقف')),
                  ),
                  _actions70(current, host, color: Colors.white),
                ],
              ],
            ),
          if (!read) ...[
            const SizedBox(height: 10),
            Text(
              context.tr('اختار الأول، وبعدها هتشوف الناس اختارت إيه وليه.'),
              style: const TextStyle(
                color: Color(0xffe2dffc),
                height: 1.55,
                fontSize: 14,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// One tap picks, one button shows what everyone chose. Nothing to write.
  Widget _ask81(ColorScheme c, List<String> options) => Paper(
    key: ValueKey('place-writer69-$current'),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('أقرب اختيار ليك؟'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        for (final (i, text) in options.indexed) ...[
          _Option82(
            key: ValueKey('place-choice69-$i'),
            label: text,
            selected: choice == i,
            onTap: sending ? null : () => setState(() => choice = i),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 6),
        FilledButton(
          key: const ValueKey('place-vote81'),
          onPressed: choice == null || sending
              ? null
              : () => _send({'task': 'vote', 'vote': choice}, reset: true),
          child: Text(context.tr('شوف الناس اختارت إيه')),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr('اختيارك بيتحسب في العدد بس، من غير لقبك.'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
        ),
      ],
    ),
  );

  Widget _another81(String next) => FilledButton(
    key: const ValueKey('place-next69'),
    onPressed: sending ? null : () => _select(next),
    child: Text(context.tr('موقف تاني')),
  );

  Widget _sayWhy81(ColorScheme c) => Paper(
    key: const ValueKey('place-why81'),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('تحب تقول اخترت كده ليه؟'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          context.tr('اختياري. رأيك هيظهر بلقبك، وهتقدر تردّ على باقي الآراء.'),
          style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
        ),
        const SizedBox(height: 10),
        FilledButton.tonal(
          key: const ValueKey('place-write81'),
          onPressed: sending ? null : () => setState(() => writing = true),
          child: Text(context.tr('اكتب رأيك')),
        ),
        TextButton(
          key: const ValueKey('place-unvote81'),
          onPressed: sending ? null : _takeBack81,
          child: Text(context.tr('سحب الاختيار')),
        ),
      ],
    ),
  );

  Widget _writer(
    ColorScheme c,
    List<String> options,
    bool custom, {
    required int fixed,
  }) {
    final draft = preview;
    return Paper(
      key: ValueKey('place-words81-$current'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(options[fixed], style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          if (draft == null) ...[
            for (final (key, controller, label) in [
              ('action', _action, context.tr('هتعمل إيه؟')),
              ('why', _why, context.tr('ليه اخترت كده؟')),
            ]) ...[
              TextField(
                controller: controller,
                key: ValueKey('place-${key}69'),
                maxLength: 240,
                minLines: 2,
                maxLines: 4,
                textInputAction: key == 'action'
                    ? TextInputAction.next
                    : TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.singleLineFormatter,
                ],
                onChanged: (_) => setState(() => error = null),
                decoration: InputDecoration(
                  labelText: label,
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 6),
            ],
            if (error != null) Text(error!, style: TextStyle(color: c.error)),
          ] else ...[
            _words(draft.$1, draft.$2, c),
            const SizedBox(height: 12),
          ],
          Text(
            custom
                ? ref.watch(_playground) == null
                      ? context.tr(
                          'صاحب الموقف واللي جاوبوا عليه هيقدروا يشوفوا إجابتك ولقبك.',
                        )
                      : context.tr(
                          'صاحب الموقف واللي جاوبوا عليه هيقدروا يشوفوا إجابتك ولقبك في التجربة.',
                        )
                : ref.watch(_playground) == null
                ? context.tr('إجابتك هتظهر بلقبك للي جاوبوا على نفس الموقف.')
                : context.tr(
                    'إجابتك هتظهر بلقبك في التجربة للي جاوبوا على نفس الموقف.',
                  ),
            style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          if (draft == null)
            FilledButton(
              key: const ValueKey('place-preview69'),
              onPressed: sending ? null : _review,
              child: Text(context.tr('معاينة')),
            )
          else ...[
            FilledButton(
              key: const ValueKey('place-send69'),
              onPressed: sending
                  ? null
                  : () => _send({
                      'task': 'answer',
                      'vote': fixed,
                      'action': draft.$1,
                      'why': draft.$2,
                    }, reset: true),
              child: Text(context.tr('شارك رأيك')),
            ),
            TextButton(
              key: const ValueKey('place-edit69'),
              onPressed: sending ? null : () => setState(() => preview = null),
              child: Text(context.tr('تعديل')),
            ),
          ],
        ],
      ),
    );
  }

  Widget _poll(
    List<Json> rows,
    ColorScheme c,
    List<String> options,
    List<dynamic>? counts,
    int written,
    Json? ballots,
  ) {
    final own = rows.where((r) => r['member'] == widget.viewer).firstOrNull;
    final vote = own?['vote'] as int? ?? ballots?['mine'] as int?;
    final mine = vote == options.length - 1 ? null : vote;
    final reasons = <String>{};
    final speakers = <Object?>{};
    if (mine != null) {
      for (final row in rows) {
        if (row['vote'] != mine || row['second71'] != null) continue;
        final why = (row['why'] as String?)?.trim() ?? '';
        if (why.isEmpty ||
            reasons.contains(why) ||
            !speakers.add(row['member'])) {
          continue;
        }
        reasons.add(why);
        if (reasons.length == 2) break;
      }
    }
    final quiet = (ballots?['counts'] as List? ?? const []).cast<int>();
    final total = quiet.fold(written, (sum, n) => sum + n);
    final tally = pollTally(
      [
        for (final index in options.indexed.map((e) => e.$1))
          (counts?[index] as int? ??
                  rows.where((r) => r['vote'] == index).length) +
              (quiet.elementAtOrNull(index) ?? 0),
      ],
      total: total,
      mine: mine,
    );
    final number = MaterialLocalizations.of(context).formatDecimal;
    final theme = Theme.of(context).textTheme;
    final headline = switch (tally.standing) {
      PollStanding.none => null,
      PollStanding.first => context.tr('إنت أول واحد يختار كده'),
      PollStanding.few => context.tr('معاك في نفس الاختيار: {0}', [
        number(tally.others),
      ]),
      PollStanding.share => context.tr('{0}% اختاروا زيك', [
        number(tally.share),
      ]),
    };
    return Paper(
      key: const ValueKey('place-poll69'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (headline != null) ...[
            Text(
              headline,
              key: const ValueKey('place-share80'),
              style: theme.headlineSmall?.copyWith(
                color: c.primary,
                fontWeight: FontWeight.w800,
                height: 1.4,
              ),
            ),
            if (tally.minority)
              Text(
                context.tr('رأيك مختلف عن أغلب الناس، وده بيوضّح ناحية تانية.'),
                style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
              ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('اختيارات المشاركين'),
                  style: theme.titleMedium,
                ),
              ),
              if (total > 0)
                Text(
                  context.tr('عدد المشاركين: {0}', [number(total)]),
                  style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
                ),
            ],
          ),
          for (final (index, option) in options.indexed)
            _pollRow(
              option,
              tally.percent
                  ? context.tr('{0}%', [number(tally.shares[index])])
                  : number(tally.counts[index]),
              total == 0 ? 0 : tally.counts[index] / total,
              index == vote,
              c,
            ),
          if (reasons.length == 2)
            ExpansionTile(
              key: const ValueKey('two-reasons92'),
              tilePadding: EdgeInsets.zero,
              title: Text(context.tr('نفس الاختيار، سببين مختلفين')),
              children: [
                for (final reason in reasons)
                  ListTile(
                    leading: const Icon(Icons.format_quote_rounded),
                    title: Text(reason),
                  ),
              ],
            ),
          // A small count says little. One more person says something real.
          if (mine != null &&
              total < 10 &&
              placeRounds69.containsKey(current)) ...[
            const SizedBox(height: 16),
            Text(
              context.tr('لسه عدد اللي جاوبوا قليل. شوف صاحبك هيختار إيه.'),
              style: TextStyle(color: c.onSurfaceVariant, height: 1.55),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              key: const ValueKey('place-invite82'),
              onPressed: sending ? null : () => _send82(context, current),
              icon: const Icon(Icons.send_rounded, size: 19),
              label: Text(context.tr('ابعت الموقف لصاحبك')),
            ),
          ],
          if (rows.any((r) => r['sample'] == true)) ...[
            const SizedBox(height: 12),
            Text(
              context.tr('التصويت محلي، وبيشمل اختيارات الشخصيات التجريبية.'),
              style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pollRow(
    String option,
    String value,
    double fraction,
    bool selected,
    ColorScheme c,
  ) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selected) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 17,
                    color: c.primary,
                    semanticLabel: context.tr('اختيارك'),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  option,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    color: selected ? c.primary : c.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected ? c.primary : c.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 10,
              borderRadius: BorderRadius.circular(12),
              color: selected ? c.primary : c.outline.withValues(alpha: .55),
              backgroundColor: c.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _words(String action, String reason, ColorScheme c) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        action,
        textDirection: contentDirection(action, null),
        style: const TextStyle(
          height: 1.65,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: c.primary, width: 3),
          ),
        ),
        padding: const EdgeInsetsDirectional.only(start: 10),
        child: Text(
          reason,
          textDirection: contentDirection(reason, null),
          style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
        ),
      ),
    ],
  );

  Widget _answer(
    LiveState state,
    Json row,
    List<Json> rows,
    ColorScheme c,
    List<String> options,
    String? host,
  ) {
    final owner = row['member'] as String;
    final mine = owner == widget.viewer;
    // A reply stands beside the speaker's own reasons, or the host's question.
    final joined =
        host == widget.viewer || rows.any((r) => r['member'] == widget.viewer);
    final notes = (row['comments'] as List).whereType<Json>();
    String who(Json item) {
      final member = item['member'];
      if (member == widget.viewer) return context.tr('أنا');
      if (member == host && !reveal) return context.tr('صاحب الموقف');
      final index = rows.indexWhere((r) => r['member'] == member) + 1;
      return reveal
          ? state.board!.members[member]?.name ?? ''
          : context.tr('مشارك {0}', [item['seat'] ?? index]);
    }

    Widget respond([Json? to]) => TextButton(
      key: ValueKey("place-reply69-${(to ?? row)['id']}"),
      onPressed: sending ? null : () => _comment(row, to),
      child: Text(
        to == null && host == widget.viewer
            ? context.tr('اسأله عن اختياره')
            : context.tr('ردّ'),
      ),
    );
    Widget withdraw(Json target, {bool answer = false}) => IconButton(
      key: ValueKey("place-withdraw69-${target['id']}"),
      tooltip: context.tr('سحب المشاركة'),
      icon: const Icon(Icons.delete_outline, size: 19),
      onPressed: sending ? null : () => _withdraw(target, answer: answer),
    );
    Widget note(Json item) => Container(
      margin: EdgeInsetsDirectional.only(
        start: item['target'] == null ? 0 : 20,
        top: 8,
      ),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  who(item),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: c.primary,
                  ),
                ),
              ),
              if (item['member'] != widget.viewer)
                _actions70(item['id'] as String, item['member'] as String),
            ],
          ),
          Text(
            item['body'] as String,
            textDirection: contentDirection(item['body'] as String, null),
          ),
          if (item['member'] == widget.viewer)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: withdraw(item),
            )
          else if (joined &&
              item['target'] == null &&
              !notes.any(
                (n) =>
                    n['member'] == widget.viewer && n['target'] == item['id'],
              ))
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: respond(item),
            ),
        ],
      ),
    );
    return Paper(
      key: ValueKey("place-answer69-${row['id']}"),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  [
                    who(row),
                    if (row['second71'] == null) options[row['vote'] as int],
                    if (row['sample'] == true) context.tr('مثال'),
                  ].join(' · '),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: c.primary,
                  ),
                ),
              ),
              if (mine)
                withdraw(row, answer: true)
              else
                _actions70(row['id'] as String, owner),
            ],
          ),
          const SizedBox(height: 10),
          _words(row['action'] as String, row['why'] as String, c),
          if (row['second71'] is Json)
            KeyedSubtree(
              key: mine ? _comparison71 : null,
              child: _Change71(
                first: row,
                options: options,
                withdraw: mine && row['sample'] != true
                    ? () => _undo71(row)
                    : null,
              ),
            ),
          if (!mine)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                if (joined &&
                    !notes.any(
                      (n) =>
                          n['member'] == widget.viewer && n['target'] == null,
                    ))
                  respond(),
                _PairLink71(scenario: current, person: owner),
                if (owner != widget.person)
                  TextButton(
                    key: ValueKey('place-person69-$owner'),
                    onPressed: () => _profile(context, owner, revealed: reveal),
                    child: Text(context.tr('من مواقفه')),
                  ),
              ],
            ),
          for (final first in notes.where((n) => n['target'] == null)) ...[
            note(first),
            for (final sub in notes.where((n) => n['target'] == first['id']))
              note(sub),
          ],
        ],
      ),
    );
  }
}

class _CommentPlace69 extends ConsumerStatefulWidget {
  const _CommentPlace69({
    required this.scenario,
    required this.answer,
    required this.target,
  });
  final String scenario, answer;
  final String? target;
  @override
  ConsumerState<_CommentPlace69> createState() => _CommentPlaceState69();
}

class _CommentPlaceState69 extends ConsumerState<_CommentPlace69> {
  String raw = '';
  String? error;
  @override
  Widget build(BuildContext context) {
    final answer = _round69(
      ref.watch(liveProvider),
      widget.scenario,
    ).where((r) => r['id'] == widget.answer).firstOrNull;
    final source = widget.target == null
        ? (answer?['action'])
        : (answer?['comments'] as List?)
              ?.whereType<Json>()
              .where((c) => c['id'] == widget.target)
              .firstOrNull?['body'];
    if (source is! String) {
      return AlertDialog(
        content: Text(context.tr('المشاركة دي مبقتش متاحة.')),
        actions: [
          TextButton(
            onPressed: () => closePage(context),
            child: Text(context.tr('إغلاق')),
          ),
        ],
      );
    }
    return AlertDialog(
      scrollable: true,
      title: Text(context.tr('ردّ على الكلام ده')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            source,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            textDirection: contentDirection(source, null),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('place-comment69'),
            maxLength: 240,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              hintText: context.tr('اكتب ردّك بطريقتك'),
              errorText: error,
              errorMaxLines: 4,
            ),
            onChanged: (v) => setState(() {
              raw = v;
              error = null;
            }),
          ),
          Text(context.tr('ردّك هيظهر في النقاش بلقبك.')),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => closePage(context),
          child: Text(context.tr('إلغاء')),
        ),
        FilledButton(
          key: const ValueKey('place-post69'),
          onPressed: raw.trim().runes.length < 6
              ? null
              : () {
                  try {
                    closePage(context, placeComment69(raw));
                  } on CommunityError catch (e) {
                    setState(() => error = errorText(e));
                  }
                },
          child: Text(context.tr('نشر الرد')),
        ),
      ],
    );
  }
}

List<Json> _prompts70(LiveState state) =>
    (state.place69['prompts'] as List? ?? const []).whereType<Json>().toList();

Future<String?> _writePlace70(BuildContext context) async {
  if (!canOpenPage(context)) return null;
  final scope = ProviderScope.containerOf(context, listen: false);
  final viewer = scope.read(liveProvider).me?.id;
  if (!_scopeCommunity72(scope) || viewer == null) return null;
  return pushPage<String>(
    context,
    (_) => _Ask70(viewer: viewer),
    private: true,
  );
}

class _Ask70 extends ConsumerStatefulWidget {
  const _Ask70({required this.viewer});
  final String viewer;
  @override
  ConsumerState<_Ask70> createState() => _AskState70();
}

class _AskState70 extends ConsumerState<_Ask70> {
  final _prompt = TextEditingController();
  final _extra71 = TextEditingController();
  String? _detailDraft71;
  final _options = [TextEditingController(), TextEditingController()];
  final _scroll = ScrollController();
  bool _sending = false;
  ({String prompt, List<String> choices})? preview;
  String? error, _id;
  bool get dirty =>
      [_prompt, _extra71, ..._options].any((t) => t.text.trim().isNotEmpty);

  @override
  void dispose() {
    _prompt.dispose();
    _extra71.dispose();
    for (final field in _options) {
      field.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _back() async {
    if (_sending || !canOpenPage(context)) return;
    if (preview != null) {
      setState(() => preview = null);
      return;
    }
    if (!dirty ||
        await _confirmAction(
          context,
          context.tr('عندك تعديلات مش محفوظة'),
          context.tr('لو تجاهلت التعديلات هتفقد الكلام اللي كتبته.'),
          context.tr('تجاهل التعديلات'),
        )) {
      if (mounted) closePage(context);
    }
  }

  void _review() {
    try {
      final draft = placeQuestion70(_prompt.text, [
        for (final field in _options) field.text,
      ]);
      try {
        _detailDraft71 = placeDetail71(
          _extra71.text,
          draft.prompt,
          draft.choices,
        );
      } on CommunityError catch (e) {
        setState(
          () => error = e.code == 'gh_invalid'
              ? context.tr('اكتب تفصيلة جديدة من ١٢ لـ٢٤٠ حرف أو سيبها فاضية.')
              : errorText(e),
        );
        return;
      }
      final builtin = context.tr('تصرف تاني').toLowerCase();
      if (draft.choices.any((label) => label.toLowerCase() == builtin)) {
        throw const CommunityError('gh_invalid');
      }
      FocusScope.of(context).unfocus();
      if (_scroll.hasClients) _scroll.jumpTo(0);
      setState(() {
        preview = draft;
        error = null;
      });
    } on CommunityError catch (e) {
      setState(
        () => error = e.code == 'gh_invalid'
            ? context.tr(
                'اكتب موقف من ١٢ لـ٣٦٠ حرف، واختيارين مختلفين من حرفين لـ٥٢ حرف لكل واحد.',
              )
            : errorText(e),
      );
    }
  }

  Future<void> _publish() async {
    final draft = preview;
    if (_sending ||
        draft == null ||
        !canOpenPage(context) ||
        !_readCommunity72(ref) ||
        ref.read(liveProvider).me?.id != widget.viewer) {
      return;
    }
    setState(() => _sending = true);
    final id = _id ??= _newId();
    final ok = await _act(context, ref, 'place69', {
      'task': 'create',
      'id': id,
      'prompt': draft.prompt,
      'choices': draft.choices,
      if (_detailDraft71 != null) 'detail': _detailDraft71,
    });
    if (!mounted) return;
    if (ok) {
      finishPage(context, id);
    } else {
      setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    if (state.me?.id != widget.viewer || !_community72(ref)) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final palette = Theme.of(context).colorScheme;
    final draft = preview;
    void changed(String value) => setState(() {
      error = null;
      _id = null;
    });
    return PopScope<String>(
      canPop: !dirty && !_sending,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        key: const ValueKey('place-ask70'),
        appBar: AppBar(
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(context.tr('اسأل عن موقفك')),
          ),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: const LinearGradient(
                          begin: AlignmentDirectional.topStart,
                          end: AlignmentDirectional.bottomEnd,
                          colors: [Color(0xff4b3895), Color(0xff30275c)],
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 19),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.tr('لو كنت مكاني'),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    color: Color(0xffffd79c),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(
                                width: 78,
                                height: 50,
                                child: CharacterScene.repair(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            draft?.prompt ??
                                context.tr(
                                  'احكي لحظة احتِرت فيها. إيه الاختيارين اللي كانوا قدّامك؟',
                                ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              height: 1.65,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Paper(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (draft == null) ...[
                            TextField(
                              key: const ValueKey('place-question70'),
                              controller: _prompt,
                              minLines: 3,
                              maxLines: 7,
                              maxLength: 360,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText: context.tr('موقفك'),
                                alignLabelWithHint: true,
                              ),
                              onChanged: changed,
                            ),
                            const SizedBox(height: 10),
                            for (final (index, field) in _options.indexed) ...[
                              TextField(
                                key: ValueKey('place-option70-$index'),
                                controller: field,
                                maxLength: 52,
                                textInputAction: index == 0
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                                decoration: InputDecoration(
                                  labelText: index == 0
                                      ? context.tr('الاختيار الأول')
                                      : context.tr('الاختيار التاني'),
                                ),
                                onChanged: changed,
                              ),
                              const SizedBox(height: 6),
                            ],
                            Text(
                              context.tr(
                                'هنضيف «تصرف تاني» عشان كل واحد يقدر يجاوب بطريقته.',
                              ),
                              style: TextStyle(
                                color: palette.onSurfaceVariant,
                                fontSize: 14,
                              ),
                            ),
                          ] else ...[
                            Text(
                              context.tr('أقرب اختيار ليك؟'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            for (final label in [
                              ...draft.choices,
                              context.tr('تصرف تاني'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.radio_button_unchecked_rounded,
                                      color: palette.primary,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        label,
                                        textDirection: contentDirection(
                                          label,
                                          null,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          if (draft == null) ...[
                            const SizedBox(height: 14),
                            TextField(
                              key: const ValueKey('place-extra71'),
                              controller: _extra71,
                              minLines: 2,
                              maxLines: 5,
                              maxLength: 240,
                              onChanged: changed,
                              decoration: InputDecoration(
                                labelText: context.tr(
                                  'تفصيلة إضافية (اختياري)',
                                ),
                                alignLabelWithHint: true,
                                hintText: context.tr('طب لو عرفت إن…'),
                              ),
                            ),
                            Text(
                              context.tr(
                                'التفصيلة دي هتظهر بعد الإجابة الأولى عشان كل واحد يفكّر تاني في اختياره.',
                              ),
                              style: TextStyle(
                                color: palette.onSurfaceVariant,
                                fontSize: 14,
                              ),
                            ),
                          ] else if (_detailDraft71 != null) ...[
                            const SizedBox(height: 12),
                            _Detail71(_detailDraft71!),
                          ],
                          const SizedBox(height: 12),
                          const Divider(),
                          const SizedBox(height: 12),
                          Text(
                            ref.watch(_playground) == null
                                ? context.tr(
                                    'الموقف هيظهر للكل. إنت هتشوف الردود فورًا، والباقي بعد ما يجاوبوا.',
                                  )
                                : context.tr(
                                    'الموقف هيظهر للكل في التجربة. إنت هتشوف الردود فورًا، والباقي بعد ما يجاوبوا.',
                                  ),
                            style: TextStyle(
                              color: palette.onSurfaceVariant,
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                          if (error != null) ...[
                            const SizedBox(height: 8),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                error!,
                                style: TextStyle(color: palette.error),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          if (draft == null)
                            FilledButton(
                              key: const ValueKey('place-check70'),
                              onPressed: _review,
                              child: Text(context.tr('معاينة')),
                            ),
                          if (draft != null) ...[
                            FilledButton(
                              key: const ValueKey('place-publish70'),
                              onPressed: _sending || state.busy
                                  ? null
                                  : _publish,
                              child: Text(context.tr('انشر الموقف')),
                            ),
                            TextButton(
                              key: const ValueKey('place-edit70'),
                              onPressed: _sending
                                  ? null
                                  : () {
                                      if (_scroll.hasClients) _scroll.jumpTo(0);
                                      setState(() => preview = null);
                                    },
                              child: Text(context.tr('تعديل')),
                            ),
                          ],
                        ],
                      ),
                    ),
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
