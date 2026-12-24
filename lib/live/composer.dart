part of 'network.dart';

/// Questions and disagreements target the visible writer, including on
/// updates and linked posts. Never infer the addressee of a missing reply.
bool _canDiscussWith(Community board, Entry source) {
  if (board.me == null ||
      source.authorId == board.me!.id ||
      source.replyTargetUnavailable) {
    return false;
  }
  if (source.parent == null) {
    return source.kind == 'story' || source.kind == 'ask';
  }
  final root = board.entries[source.parent];
  return source.kind == 'reply' &&
      root != null &&
      root.parent == null &&
      root.topic == source.topic;
}

/// A reply on a linked post can stand alone, but quoted posts cannot
/// themselves become the source of a chain of new posts.
bool _canWriteFrom(Community board, Entry source) =>
    source.quoteId == null &&
    !source.quoteUnavailable &&
    _canDiscussWith(board, source);

/// Quoted words come from the current viewer's board. A passage adds only
/// its index to a reply, never a second copy of the other person's words.
Future<void> _composeLive(
  BuildContext context, {
  String? parent,
  String? replyTo,
  String? quoteId,
  String? topic,
  String? prompt,
  bool outcome = false,
  bool move = false,
  bool invite = false,
  bool choosePassage = false,
  ReplyStyle? initialStyle,
  _StoryStart? storyStart,
  _ReplyCue? replyCue,
}) async {
  if (initialStyle != null && (parent == null || outcome || move)) return;
  if (move && (parent == null || outcome || prompt != null)) return;
  if (invite &&
      (parent != null || quoteId != null || prompt != null || outcome)) {
    return;
  }
  if (!canOpenPage(context) || (parent == null && replyTo != null)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  final viewer = state.me?.id;
  final board = state.board;
  if (viewer == null || board == null) return;
  if (quoteId != null &&
      (parent != null || replyTo != null || outcome || prompt != null)) {
    return;
  }
  final enhanced = _scopeCommunity72(scope);
  if (storyStart != null &&
      (!enhanced ||
          parent != null ||
          quoteId != null ||
          prompt != null ||
          storyStart == _StoryStart.later)) {
    return;
  }
  final source = board.entries[quoteId ?? replyTo ?? parent];
  final root =
      board.entries[quoteId == null ? parent : source?.parent ?? quoteId];
  if (parent != null &&
      (root == null ||
          root.parent != null ||
          source == null ||
          source.topic != root.topic ||
          source.parent != (replyTo == null ? null : parent))) {
    return;
  }
  if (replyCue != null &&
      (!enhanced ||
          source == null ||
          parent == null ||
          move ||
          outcome ||
          !replyCue.allows(board, source))) {
    return;
  }
  final lineOrigin =
      parent != null && !outcome && !move && _scopeCommunity72(scope)
      ? _composerLineOrigin(board, replyTo ?? parent)
      : null;
  if (choosePassage && lineOrigin == null) return;
  final editor = _LiveComposer(
    viewer: viewer,
    outcome: outcome,
    move: move,
    invite: invite,
    lineOrigin: lineOrigin,
    choosePassage: choosePassage,
    initialStyle: initialStyle,
    enhanced: enhanced,
    listenOnly: enhanced && root?.intent == PostIntent.listen,
    replyCue: replyCue,
    cueSource: replyCue == null ? null : source,
    storyStart: storyStart,
    parent: parent,
    replyTo: replyTo,
    quoteId: quoteId,
    quoteParent: quoteId == null ? null : source?.parent,
    rootAuthor: root?.authorId,
    sourceAuthor: source?.authorId,
    topic: root?.topic ?? (topics.containsKey(topic) ? topic! : 'life'),
    prompt: parent == null ? prompt?.trim() ?? '' : '',
  );
  if (!editor.available(state)) return;
  await showPageDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => editor,
  );
}

class _LiveComposer extends ConsumerStatefulWidget {
  const _LiveComposer({
    required this.viewer,
    required this.parent,
    required this.replyTo,
    required this.quoteId,
    required this.quoteParent,
    required this.rootAuthor,
    required this.sourceAuthor,
    required this.topic,
    required this.prompt,
    required this.outcome,
    required this.move,
    required this.invite,
    required this.lineOrigin,
    required this.choosePassage,
    required this.initialStyle,
    required this.enhanced,
    required this.listenOnly,
    required this.replyCue,
    required this.cueSource,
    required this.storyStart,
  });

  final String viewer, topic, prompt;
  final bool outcome, move, invite, choosePassage;
  final _ComposerLineOrigin? lineOrigin;
  final ReplyStyle? initialStyle;
  final bool enhanced, listenOnly;
  final _StoryStart? storyStart;
  final _ReplyCue? replyCue;
  final Entry? cueSource;
  final String? parent, replyTo, rootAuthor, sourceAuthor;
  final String? quoteId, quoteParent;

  bool available(LiveState state) {
    final board = state.board;
    if (board == null || state.me?.id != viewer) return false;
    if (quoteId != null) {
      final source = board.entries[quoteId];
      final root = board.entries[quoteParent ?? quoteId];
      return source != null &&
          source.authorId == sourceAuthor &&
          source.parent == quoteParent &&
          source.topic == topic &&
          root?.authorId == rootAuthor &&
          _canWriteFrom(board, source);
    }
    if (parent == null) return !outcome;
    if (replyCue != null &&
        (cueSource == null ||
            !_circleAnchorMatches(board, cueSource!) ||
            !replyCue!.allows(board, cueSource!))) {
      return false;
    }
    final root = board.entries[parent];
    final source = board.entries[replyTo ?? parent];
    // Never fall back to a generic update if the writer no longer has
    // access to the reply they explicitly linked.
    if (outcome &&
        (root?.authorId != viewer ||
            (replyTo != null &&
                (source == null ||
                    source.kind != 'reply' ||
                    source.authorId == viewer ||
                    source.replyTargetUnavailable)))) {
      return false;
    }
    return root != null &&
        root.authorId == rootAuthor &&
        root.parent == null &&
        root.topic == topic &&
        source != null &&
        source.authorId == sourceAuthor &&
        (initialStyle == null || _canDiscussWith(board, source)) &&
        (!move || _canMove(board, source)) &&
        source.topic == topic &&
        source.parent == (replyTo == null ? null : parent);
  }

  @override
  ConsumerState<_LiveComposer> createState() => _LiveComposerState();
}

typedef _Submission = ({
  String topic,
  String kind,
  String text,
  PostIntent? intent,
  ReplyStyle? replyStyle,
  Outcome? outcome,
  bool invite,
  FirstMove? move,
  String? previousId,
  int? passage,
});

class _LiveComposerState extends ConsumerState<_LiveComposer> {
  final _body = TextEditingController();
  final _action = TextEditingController();
  final _feedback = TextEditingController();
  final _next = TextEditingController();
  final _focus = FocusNode(debugLabel: 'Community composer');
  late String _topic = widget.topic;
  bool _guided = false, _sending = false, _revoked = false;
  String? _error, _failure;
  late _StoryStart? _storyStart = widget.storyStart;
  late PostIntent? _intent = widget.storyStart?.intent;
  late bool _invite = widget.invite || widget.storyStart == _StoryStart.place;
  Future<void> _pickStart() async {
    if (!_active ||
        _preview != null ||
        _linked ||
        _daily ||
        _reply ||
        !widget.enhanced) {
      return;
    }
    _focus.requestFocus();
    final choice = await _chooseStart67(
      context,
      allowUpdate: false,
      current: _storyStart,
    );
    if (choice == null ||
        !_active ||
        _preview != null ||
        !_available(ref.read(liveProvider))) {
      return;
    }
    setState(() {
      _storyStart = choice;
      _intent = choice.intent;
      _invite = choice == _StoryStart.place;
      _error = null;
    });
  }

  FirstMove? _move;
  late bool _choosing = widget.choosePassage;
  int? _passage;
  bool get _listening =>
      widget.listenOnly ||
      ((_choosing || _passage != null) &&
          widget.lineOrigin?.intent == PostIntent.listen);
  late ReplyStyle? _replyStyle =
      _listening && widget.initialStyle != ReplyStyle.support
      ? null
      : widget.initialStyle;
  bool _expanded = false, _expandedPrevious = false;
  Outcome? _outcome;
  _Submission? _preview, _attempt;
  String? _requestId;

  bool get _linked => widget.quoteId != null;
  bool get _reply => widget.parent != null;
  bool get _daily => widget.prompt.isNotEmpty;
  bool get _active => mounted && canOpenPage(context) && !_sending && !_revoked;
  List<TextEditingController> get _fields => [
    _body,
    if (_guided) ...[_action, _feedback, _next],
  ];

  @override
  void dispose() {
    _focus.dispose();
    _body.dispose();
    _action.dispose();
    _feedback.dispose();
    _next.dispose();
    super.dispose();
  }

  String get _text => [
    if (_daily) widget.prompt,
    ..._fields.map((field) => field.text.trim()).where((s) => s.isNotEmpty),
  ].join('\n\n');

  void _switchMode(bool guided) {
    if (!_active || _preview != null || guided == _guided || _reply || _daily) {
      return;
    }
    _focus.requestFocus();
    setState(() {
      if (!guided) {
        // Keep every paragraph when switching back to the plain editor.
        final full = _text;
        _body.value = TextEditingValue(
          text: full,
          selection: TextSelection.collapsed(offset: full.length),
        );
        _action.clear();
        _feedback.clear();
        _next.clear();
      }
      _guided = guided;
      _error = null;
    });
  }

  void _edit() {
    if (!_active) return;
    setState(() => _preview = null);
  }

  bool _canChooseLine(LiveState state) {
    final origin = widget.lineOrigin;
    final board = state.board;
    return origin != null &&
        board != null &&
        _readCommunity72(ref) &&
        _composerLineOrigin(board, origin.source.id) == origin;
  }

  bool _available(LiveState state) =>
      widget.available(state) &&
      ((!_choosing && _passage == null) || _canChooseLine(state));

  void _setLine(int? index, {bool choosing = false}) {
    if (!_active || _preview != null) return;
    final state = ref.read(liveProvider);
    if (!widget.available(state) || !_canChooseLine(state)) return;
    _focus.requestFocus();
    setState(() {
      _choosing = choosing;
      _passage = index;
      if (_listening && _replyStyle != ReplyStyle.support) _replyStyle = null;
      _error = null;
    });
  }

  Future<void> _exit({bool back = false}) async {
    if (!mounted || !canOpenPage(context) || _sending) return;
    if (!_revoked) {
      if (back && _preview != null) {
        _edit();
        return;
      }
      if (_fields.any((field) => field.text.trim().isNotEmpty)) {
        _focus.requestFocus();
        final discard = await showPageDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            scrollable: true,
            title: Text(dialog.tr('عندك تعديلات مش محفوظة')),
            content: Text(
              dialog.tr('لو تجاهلت التعديلات هتفقد الكلام اللي كتبته.'),
            ),
            actions: [
              TextButton(
                onPressed: () => closePage(dialog, false),
                child: Text(dialog.tr('كمّل الكتابة')),
              ),
              TextButton(
                key: const ValueKey('live-discard'),
                onPressed: () => closePage(dialog, true),
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(dialog).colorScheme.error,
                ),
                child: Text(dialog.tr('تجاهل التعديلات')),
              ),
            ],
          ),
        );
        if (discard != true || !mounted) return;
      }
    }
    closePage<void>(context);
  }

  Entry? _previousMove(LiveState state) {
    final board = state.board;
    if (!widget.move || board == null || state.me?.id != widget.viewer) {
      return null;
    }
    final source = board.entries[widget.replyTo ?? widget.parent];
    return source == null ? null : _myMove(board, source);
  }

  String? _validationError(Entry? previous) {
    if (_choosing) return context.tr('اختار الجملة اللي بتردّ عليها');
    if (_passage != null &&
        (_text.runes.length < 6 || _text.runes.length > 600)) {
      return context.tr('اكتب ردّك في ٦ لـ٦٠٠ حرف.');
    }
    if (widget.move) {
      if (_move == null) return context.tr('اختار أول خطوة.');
      if (previous?.move == _move) {
        return context.tr('اختار خطوة مختلفة. ردّك القديم هيفضل في النقاش.');
      }
      if (_text.runes.length < 6) {
        return context.tr('اكتب السبب في ٦ حروف على الأقل.');
      }
    }
    if (widget.outcome && _outcome == null) {
      return context.tr('اختار وصف يظهر مع التحديث.');
    }
    if (_text.runes.length > 1200) {
      return context.tr('اختصر النص لحد ١٢٠٠ حرف.');
    }
    try {
      for (final field in _fields) {
        final raw = field.text.trim();
        if (raw.isEmpty && (field == _feedback || field == _next)) continue;
        screenDemoText(raw);
      }
      final text = screenDemoText(_text);
      if (_passage case final index?) {
        final original = widget.lineOrigin!.source.body;
        if (text.runes.length < 6 || text.runes.length > 600) {
          return context.tr('اكتب ردّك في ٦ لـ٦٠٠ حرف.');
        }
        if (text == original.trim() || text == splitPassages(original)[index]) {
          return context.tr('اكتب بطريقتك، من غير ما تنقل الكلام الأصلي.');
        }
      }
      if (widget.move) {
        if (text.runes.length < 6) {
          return context.tr('اكتب السبب في ٦ حروف على الأقل.');
        }
        final target = ref
            .read(liveProvider)
            .board
            ?.entries[widget.replyTo ?? widget.parent];
        if (text == target?.body.trim()) {
          return context.tr(
            'اكتب سبب اختيارك بكلامك، من غير ما تنقل النص الأصلي.',
          );
        }
      }
      if (_linked &&
          text ==
              ref
                  .read(liveProvider)
                  .board
                  ?.entries[widget.quoteId]
                  ?.body
                  .trim()) {
        return context.tr('احكي تجربتك بكلامك، من غير ما تنقل النص الأصلي.');
      }
      return null;
    } on CommunityError catch (e) {
      if (e.code != 'gh_invalid') return errorText(e);
      if (widget.outcome) return context.tr('احكي اللي حصل بكلامك.');
      if (_guided) return context.tr('اكتب الموقف وتصرّفك فيه الأول.');
      return _reply
          ? context.tr('اكتب ردّك الأول.')
          : context.tr('اكتب مشاركتك الأول.');
    }
  }

  void _review() {
    if (!_active || _preview != null || !_available(ref.read(liveProvider))) {
      return;
    }
    _focus.requestFocus();
    final previous = _previousMove(ref.read(liveProvider));
    final error = _validationError(previous);
    setState(() {
      _error = error;
      if (error == null) {
        _preview = (
          topic: _topic,
          kind: _reply
              ? 'reply'
              : (_linked || _guided || _daily ? 'story' : 'ask'),
          // Match the stored text, including the removal of bidi controls.
          text: screenDemoText(_text),
          intent: _reply ? null : _intent,
          replyStyle: _reply && !widget.outcome && !widget.move
              ? _replyStyle
              : null,
          invite: _invite,
          move: _move,
          previousId: previous?.id,
          passage: _passage,
          outcome: widget.outcome ? _outcome : null,
        );
      }
    });
  }

  Future<void> _send(_Submission draft) async {
    if (!_active || _preview != draft) return;
    final state = ref.read(liveProvider);
    if (!_available(state) ||
        state.busy ||
        state.offline ||
        draft.passage != _passage) {
      return;
    }
    // A fresh answer from another tab requires another preview. Do not
    // silently turn a new contribution into a revision (or vice versa).
    if (widget.move && _previousMove(state)?.id != draft.previousId) return;
    setState(() {
      _sending = true;
      _failure = null;
    });
    // A timeout may follow a successful write. Retrying the same preview
    // uses the same request ID, even if the writer first reviewed it again.
    if (_attempt != draft) {
      _requestId = _newId();
      _attempt = draft;
    }
    try {
      final sent = await _act(
        context,
        ref,
        'publish',
        {
          'id': _requestId!,
          'topic': draft.topic,
          'kind': draft.kind,
          'body': draft.text,
          if (widget.quoteId != null) 'quoteId': widget.quoteId,
          if (widget.parent != null) 'parent': widget.parent,
          if (widget.replyTo != null) 'replyTo': widget.replyTo,
          if (draft.passage != null) 'passage': draft.passage,
          if (draft.invite)
            'intent': 'invite'
          else if ((draft.move?.name ??
                  draft.outcome?.name ??
                  draft.replyStyle?.name ??
                  draft.intent?.name)
              case final intent?)
            'intent': intent,
        },
        success: _linked
            ? context.tr('تم نشر موقفك.')
            : widget.outcome
            ? context.tr('تم نشر التحديث.')
            : _reply
            ? context.tr('تم نشر ردّك.')
            : context.tr('تم نشر مشاركتك.'),
        failed: (reason) => setState(() => _failure = reason),
      );
      if (mounted && sent) finishPage<void>(context);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveProvider, (_, state) {
      if (!_available(state)) _revoked = true;
    });
    final state = ref.watch(liveProvider);
    if (!_available(state)) _revoked = true;
    if (_revoked) {
      return AlertDialog(
        scrollable: true,
        content: Text(context.tr('المشاركة دي مبقتش متاحة.')),
        actions: [
          TextButton(
            onPressed: () => closePage<void>(context),
            child: Text(context.tr('إغلاق')),
          ),
        ],
      );
    }
    final colors = Theme.of(context).colorScheme;
    final preview = _preview;
    final warning = widget.enhanced ? _draftNotice67(context, _text) : null;
    final previous = _previousMove(state);
    final source =
        state.board!.entries[widget.quoteId ?? widget.replyTo ?? widget.parent];
    final compact = MediaQuery.sizeOf(context).width < 520;
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    final question =
        _reply &&
        !widget.outcome &&
        !widget.move &&
        source?.replyStyle == ReplyStyle.ask;
    final heading = preview != null
        ? context.tr('معاينة')
        : _linked
        ? context.tr('احكي موقف شبهه')
        : widget.outcome
        ? context.tr('إيه اللي حصل بعد كده؟')
        : widget.move
        ? context.tr('لو إنت مكانه؟')
        : _invite
        ? context.tr('لو مكاني؟')
        : _reply
        ? switch (_replyStyle) {
            ReplyStyle.ask => context.tr('اسأل عن تفصيلة'),
            ReplyStyle.disagree => context.tr('اختلف باحترام'),
            _ => context.tr('اكتب ردّك'),
          }
        : _daily
        ? context.tr('جاوب على موقف النهارده')
        : context.tr('مشاركة جديدة');
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit(back: true);
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(
            LogicalKeyboardKey.escape,
            includeRepeats: false,
          ): () =>
              _exit(back: true),
        },
        child: Focus(
          autofocus: true,
          skipTraversal: true,
          focusNode: _focus,
          child: Dialog(
            key: const ValueKey('live-composer'),
            constraints: const BoxConstraints(maxWidth: 590),
            clipBehavior: Clip.antiAlias,
            backgroundColor: colors.surface,
            surfaceTintColor: Colors.transparent,
            insetPadding: EdgeInsets.all(compact ? 8 : 24),
            child: SingleChildScrollView(
              key: ValueKey(('live-compose', preview != null)),
              primary: false,
              padding: EdgeInsets.fromLTRB(
                compact ? 16 : 24,
                12,
                compact ? 16 : 24,
                18,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      if (!large) ...[
                        SizedBox(
                          width: 81,
                          height: 52,
                          child: widget.outcome
                              ? const CharacterScene.repair()
                              : _reply
                              ? const CharacterScene.listen()
                              : const CharacterScene.invite(),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            heading,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('live-compose-close'),
                        tooltip: context.tr('إغلاق'),
                        onPressed: _sending ? null : () => _exit(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    ref.watch(_playground) != null
                        ? context.tr(
                            'النشر لكل الشخصيات في التجربة. بلاش أسماء أو بيانات تواصل.',
                          )
                        : context.tr(
                            'كلامك هيظهر لأعضاء غريب بلقبك المستعار. بلاش أسماء أو بيانات تواصل.',
                          ),
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                  if (source != null) ...[
                    const SizedBox(height: 12),
                    if (question ||
                        _linked ||
                        (widget.outcome && widget.replyTo != null))
                      Text(
                        question
                            ? context.tr('السؤال اللي بتردّ عليه')
                            : _linked
                            ? context.tr('كلام فكّرك بموقف')
                            : context.tr('ردّ بتعلّق عليه'),
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 14,
                          height: 1.6,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    if (_choosing || _passage != null)
                      _PassagePicker(
                        text: source.body,
                        index: _passage,
                        choosing: _choosing,
                        reviewing: preview != null,
                        onSelect: (value) => _setLine(value),
                        onChange: () => _setLine(_passage, choosing: true),
                      )
                    else ...[
                      _quote(source.body),
                      if (preview == null && _canChooseLine(state))
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            key: const ValueKey('passage-toggle'),
                            onPressed: () => _setLine(null, choosing: true),
                            icon: const Icon(
                              Icons.format_quote_rounded,
                              size: 19,
                            ),
                            label: Text(context.tr('ردّ على جملة')),
                          ),
                        ),
                    ],
                    if (_linked)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          context.tr(
                            'موقفك هينزل كمنشور جديد مرتبط بالكلام ده، وصاحبه هيوصله إشعار.',
                          ),
                          key: const ValueKey('live-quote-notice'),
                          style: TextStyle(
                            color: colors.primary,
                            fontSize: 14,
                            height: 1.6,
                          ),
                        ),
                      )
                    else if (!widget.outcome &&
                        !widget.move &&
                        _replyStyle == null &&
                        widget.replyTo == null &&
                        source.intent != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          source.intent!.replyHint,
                          style: TextStyle(
                            color: colors.primary,
                            fontSize: 15,
                            height: 1.55,
                          ),
                        ),
                      ),
                  ],
                  if (previous != null) _previousPanel(previous, colors),
                  if (warning != null && warning != _error)
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: const ValueKey('draft-warning'),
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          warning,
                          style: TextStyle(
                            color: colors.onErrorContainer,
                            fontSize: 14,
                            height: 1.55,
                          ),
                        ),
                      ),
                    ),
                  if (preview == null)
                    ..._editor(previous)
                  else
                    ..._reviewPane(preview, state, previous),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _editor(Entry? previous) {
    final c = Theme.of(context).colorScheme;
    final length = _text.runes.length;
    final limit = _passage != null || _choosing ? 600 : 1200;
    return [
      if (_daily) ...[const SizedBox(height: 12), _quote(widget.prompt)],
      if (widget.outcome)
        ..._outcomePicker(c)
      else if (widget.move)
        ..._movePicker(c, previous)
      else if (_reply)
        ..._replyStyles(c),
      if (!_reply && !_daily && !_linked) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (widget.enhanced)
              ActionChip(
                key: const ValueKey('post-ideas'),
                onPressed: _pickStart,
                avatar: const Icon(Icons.lightbulb_outline_rounded, size: 18),
                label: Text(
                  _storyStart == null || _storyStart == _StoryStart.free
                      ? context.tr('أفكار للكتابة')
                      : _storyStart!.label(context),
                ),
              ),
            ChoiceChip(
              key: const ValueKey('live-plain'),
              label: Text(context.tr('نص')),
              selected: !_guided,
              onSelected: (_) => _switchMode(false),
            ),
            ChoiceChip(
              key: const ValueKey('live-story'),
              label: Text(context.tr('احكي موقف عشته')),
              selected: _guided,
              onSelected: (_) => _switchMode(true),
            ),
          ],
        ),
      ],
      if (_storyStart != null && _storyStart != _StoryStart.free)
        _draftCue(
          CharacterPose(
            index: _storyStart!.pose,
            size: 34,
            fallback: _storyStart!.question(context),
          ),
          _storyStart!.question(context),
        ),
      if (widget.replyCue case final cue? when _replyStyle == cue.style)
        _draftCue(
          ExpressionFace(cue.gesture, size: 50, playOnOpen: true),
          cue.question(context),
        ),
      if (_guided) ...[
        _field('live-situation', context.tr('إيه اللي حصل؟'), _body),
        _field('live-action', context.tr('وقتها، قلت أو عملت إيه؟'), _action),
        _field(
          'live-feedback',
          context.tr('الطرف التاني ردّ إزاي؟ (اختياري)'),
          _feedback,
        ),
        _field(
          'live-next',
          context.tr('وإنت عملت إيه بعدها؟ (اختياري)'),
          _next,
        ),
      ] else
        _field(
          'live-body',
          _linked
              ? context.tr('إنت اتصرّفت إزاي؟ وإيه اللي حصل بعدها؟')
              : widget.outcome
              ? context.tr('تحديثك')
              : widget.move
              ? context.tr('ليه هتبدأ بكده؟')
              : _reply
              ? _replyStyle == ReplyStyle.ask
                    ? context.tr('سؤالك')
                    : context.tr('ردّك')
              : _daily
              ? context.tr('اكتب ردّك بطريقتك')
              : context.tr('إيه اللي شاغلك؟'),
          _body,
        ),
      const SizedBox(height: 4),
      Text(
        '$length / $limit',
        textDirection: TextDirection.ltr,
        style: TextStyle(
          color: length > limit ? c.error : c.onSurfaceVariant,
          fontSize: 14,
        ),
      ),
      if (!_reply) ...[
        const SizedBox(height: 4),
        _picker(
          id: 'topic',
          title: context.tr('اختار المجتمع'),
          labels: {for (final e in topics.entries) e.key: e.value.label},
          selected: _topic,
          change: (value) => setState(() => _topic = value),
        ),
        _picker(
          id: 'intent',
          title: context.tr('تحب الناس تردّ إزاي؟ (اختياري)'),
          labels: {
            '': context.tr('إلغاء'),
            if (!_daily && !_linked) 'invite': context.tr('لو مكاني؟'),
            for (final intent in PostIntent.values) intent.name: intent.label,
          },
          selected: _invite ? 'invite' : _intent?.name,
          change: (value) => setState(() {
            _invite = value == 'invite';
            _intent = PostIntent.parse(value);
            if (_storyStart != null &&
                (_storyStart!.intent != _intent ||
                    (_storyStart == _StoryStart.place) != _invite)) {
              _storyStart = null;
            }
          }),
        ),
        if (_invite)
          Text(
            context.tr('كل واحد يقدر يختار أول خطوة ويشرح السبب.'),
            style: TextStyle(color: c.primary, fontSize: 14, height: 1.6),
          ),
      ],
      if (_error case final message?)
        Semantics(
          liveRegion: true,
          child: Text(
            message,
            style: TextStyle(color: c.error, fontSize: 15, height: 1.6),
          ),
        ),
      const SizedBox(height: 12),
      FilledButton(
        key: const ValueKey('live-review'),
        onPressed: _review,
        style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
        child: Text(context.tr('معاينة')),
      ),
    ];
  }

  Widget _draftCue(Widget visual, String text) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('writing-cue'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.primaryContainer.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          visual,
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: c.onSurface, fontSize: 15, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _previousPanel(Entry previous, ColorScheme c) {
    return Padding(
      key: const ValueKey('live-move-previous'),
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "${context.tr('اختيارك السابق')} · ${previous.move!.label}",
            style: TextStyle(
              color: c.primary,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              height: 1.6,
            ),
          ),
          _quote(previous.body, previous: true),
          Text(
            context.tr('اختار خطوة مختلفة. ردّك القديم هيفضل في النقاش.'),
            style: TextStyle(
              color: c.onSurfaceVariant,
              fontSize: 14,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _movePicker(ColorScheme c, Entry? previous) {
    final current = _move == previous?.move ? null : _move;
    return [
      const SizedBox(height: 12),
      Text(
        context.tr('إيه أول خطوة هتعملها؟'),
        style: TextStyle(
          color: c.onSurface,
          fontSize: 16,
          fontWeight: FontWeight.bold,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        runSpacing: 2,
        children: [
          for (final option in FirstMove.values)
            if (option != previous?.move)
              ChoiceChip(
                key: ValueKey('live-move-choice-${option.name}'),
                label: Text(option.label),
                selected: current == option,
                selectedColor: c.primary,
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: current == option ? c.onPrimary : c.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (selected) {
                  if (!_active || _preview != null || !selected) return;
                  setState(() {
                    _move = option;
                    _error = null;
                  });
                },
              ),
        ],
      ),
      if (current != null)
        Semantics(
          liveRegion: true,
          child: Text(
            current.hint,
            style: TextStyle(color: c.primary, fontSize: 15, height: 1.6),
          ),
        ),
    ];
  }

  List<Widget> _outcomePicker(ColorScheme c) {
    return [
      const SizedBox(height: 10),
      Text(
        context.tr('اختار وصف يظهر مع التحديث.'),
        style: TextStyle(color: c.onSurfaceVariant, fontSize: 14, height: 1.5),
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        children: [
          for (final option in Outcome.values)
            ChoiceChip(
              key: ValueKey('live-outcome-${option.name}'),
              label: Text(option.label),
              selected: _outcome == option,
              selectedColor: c.primary,
              showCheckmark: false,
              labelStyle: TextStyle(
                color: _outcome == option ? c.onPrimary : c.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (selected) {
                if (!_active || _preview != null || !selected) return;
                setState(() {
                  _outcome = option;
                  _error = null;
                });
              },
            ),
        ],
      ),
      if (_outcome case final selected?)
        Semantics(
          liveRegion: true,
          child: Text(
            selected.prompt,
            style: TextStyle(color: c.primary, fontSize: 15, height: 1.6),
          ),
        ),
    ];
  }

  List<Widget> _replyStyles(ColorScheme c) {
    return [
      const SizedBox(height: 12),
      Text(
        context.tr('وصف يظهر مع ردّك (اختياري)'),
        style: TextStyle(color: c.onSurfaceVariant, fontSize: 14),
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        children: [
          for (final style
              in _listening ? const [ReplyStyle.support] : ReplyStyle.values)
            ChoiceChip(
              key: ValueKey('live-reply-style-${style.name}'),
              avatar: ExpressionFace(
                _styleExpression79(style),
                size: 28,
                active: _replyStyle == style,
              ),
              label: Text(style.label),
              labelStyle: TextStyle(
                color: _replyStyle == style ? c.onPrimary : c.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              selected: _replyStyle == style,
              selectedColor: c.primary,
              showCheckmark: false,
              onSelected: (selected) {
                if (!_active || _preview != null) return;
                setState(() => _replyStyle = selected ? style : null);
              },
            ),
        ],
      ),
      if (_replyStyle case final style? when widget.replyCue?.style != style)
        Semantics(
          liveRegion: true,
          child: Text(
            widget.initialStyle != style
                ? style.prompt
                : switch (style) {
                    ReplyStyle.ask => context.tr(
                      'إيه اللي حابب تفهمه عن التصرّف ده أو ردّ فعل الطرف التاني؟',
                    ),
                    ReplyStyle.disagree => context.tr(
                      'حدّد التصرّف اللي اختلفت معاه. كنت هتعمل إيه مكانه وليه؟',
                    ),
                    _ => style.prompt,
                  },
            style: TextStyle(color: c.primary, fontSize: 15, height: 1.6),
          ),
        ),
    ];
  }

  Widget _picker({
    required String id,
    required String title,
    required Map<String, String> labels,
    required String? selected,
    required ValueChanged<String> change,
  }) {
    final c = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      key: ValueKey('live-$id'),
      tooltip: title,
      initialValue: selected,
      onSelected: (value) {
        if (_active && _preview == null) change(value);
      },
      itemBuilder: (_) => [
        for (final item in labels.entries)
          PopupMenuItem<String>(
            key: ValueKey('live-$id-${item.key}'),
            value: item.key,
            child: Text(item.value),
          ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
                  ),
                  if (selected != null)
                    Text(
                      labels[selected]!,
                      style: TextStyle(
                        color: c.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),
            Icon(Icons.expand_more_rounded, color: c.primary),
          ],
        ),
      ),
    );
  }

  Widget _field(String key, String title, TextEditingController controller) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                height: 1.55,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Semantics(
            label: title,
            child: TextField(
              key: ValueKey(key),
              controller: controller,
              textDirection: controller.text.trim().isEmpty
                  ? null
                  : contentDirection(controller.text, null),
              minLines: _guided
                  ? 2
                  : widget.outcome || widget.move
                  ? 3
                  : 4,
              maxLines: _guided ? 5 : 10,
              maxLength: 1200,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              onChanged: (_) => setState(() => _error = null),
              onTapOutside: (_) => _focus.requestFocus(),
              style: const TextStyle(fontSize: 16, height: 1.6),
              decoration: InputDecoration(
                filled: true,
                fillColor: c.surfaceContainerLow,
                counterText: '',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: c.outlineVariant),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: c.primary, width: 2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quote(String text, {bool previous = false}) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final direction = contentDirection(text, null);
          const style = TextStyle(fontSize: 16, height: 1.65);
          // Let the writer read the exact wording in a long question,
          // including in review, without sending it as part of the reply.
          final measure = TextPainter(
            text: TextSpan(
              text: text,
              style: DefaultTextStyle.of(context).style.merge(style),
            ),
            textDirection: direction,
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 4,
          )..layout(maxWidth: box.maxWidth);
          final long = (_reply || _linked) && measure.didExceedMaxLines;
          measure.dispose();
          final collapsed = long && !(previous ? _expandedPrevious : _expanded);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                text,
                textDirection: direction,
                maxLines: collapsed ? 4 : null,
                overflow: collapsed ? TextOverflow.ellipsis : null,
                style: style,
              ),
              if (long)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: previous
                        ? const ValueKey('live-move-previous-expand')
                        : const ValueKey('live-source-expand'),
                    onPressed: () => setState(() {
                      if (previous) {
                        _expandedPrevious = !_expandedPrevious;
                      } else {
                        _expanded = !_expanded;
                      }
                    }),
                    child: Text(
                      collapsed
                          ? context.tr('عرض النص كامل')
                          : context.tr('اختصار النص'),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _reviewPane(
    _Submission draft,
    LiveState state,
    Entry? previous,
  ) {
    final stale = widget.move && !_sending && draft.previousId != previous?.id;
    final c = Theme.of(context).colorScheme;
    return [
      const SizedBox(height: 14),
      Wrap(
        spacing: 14,
        runSpacing: 4,
        children: [
          Text(
            topics[draft.topic]!.label,
            style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
          ),
          if (draft.intent != null) Text(draft.intent!.label),
          if (draft.invite)
            Text(
              context.tr('لو مكاني؟'),
              key: const ValueKey('live-preview-invite'),
              style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
            ),
          if (draft.move case final move?)
            Text(
              move.label,
              key: const ValueKey('live-preview-move'),
              style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
            ),
          if (draft.outcome case final outcome?)
            Text(
              outcome.label,
              key: const ValueKey('live-preview-outcome'),
              style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
            ),
          if (draft.replyStyle case final style?)
            Text(
              style.label,
              key: const ValueKey('live-preview-style'),
              style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.primaryContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          draft.text,
          key: const ValueKey('live-preview-text'),
          textDirection: contentDirection(draft.text, null),
          style: TextStyle(
            fontSize: 17,
            height: 1.7,
            color: c.onPrimaryContainer,
          ),
        ),
      ),
      if (stale) ...[
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: Text(
            context.tr('اختيارك اتغيّر. ارجع للكتابة وراجع ردّك قبل النشر.'),
            key: const ValueKey('live-move-stale'),
            style: TextStyle(color: c.error, fontSize: 15, height: 1.6),
          ),
        ),
      ],
      if (_failure ??
              (state.offline
                  ? context.tr('تعذّر الاتصال. راجع اتصالك وحاول من جديد.')
                  : null)
          case final reason?) ...[
        const SizedBox(height: 12),
        Semantics(
          key: const ValueKey('live-publish-failed'),
          liveRegion: true,
          child: Text(reason, style: TextStyle(color: c.error, height: 1.6)),
        ),
      ],
      const SizedBox(height: 16),
      FilledButton(
        key: const ValueKey('live-publish'),
        style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
        onPressed: _sending || state.busy || state.offline || stale
            ? null
            : () => _send(draft),
        child: _sending
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                widget.outcome
                    ? context.tr('نشر التحديث')
                    : _reply
                    ? context.tr('نشر الرد')
                    : _guided || _linked
                    ? context.tr('نشر الحكاية')
                    : context.tr('نشر المشاركة'),
              ),
      ),
      TextButton(
        key: const ValueKey('live-edit'),
        onPressed: _sending ? null : _edit,
        child: Text(context.tr('عدّل كلامك')),
      ),
    ];
  }
}
