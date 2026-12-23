part of 'network.dart';

/// Keep the source tied to its original thread and addressee. A later
/// suggestion by the same writer does not supersede this particular one.
typedef _PracticeOrigin = ({
  String viewer,
  String sourceId,
  String sourceAuthor,
  String sourceText,
  DateTime sourceTime,
  FirstMove move,
  String rootId,
  String rootAuthor,
  DateTime rootTime,
  String targetId,
  String targetAuthor,
  DateTime targetTime,
  String topic,
});

_PracticeOrigin? _practiceOrigin(LiveState state, String id) {
  final board = state.board;
  final viewer = state.me?.id;
  final source = board?.entries[id];
  if (board == null ||
      viewer == null ||
      source == null ||
      !_canPractice(board, source)) {
    return null;
  }
  final root = board.entries[source.parent];
  final target = board.entries[source.replyTo ?? source.parent];
  if (root == null || target == null || source.move == null) return null;
  return (
    viewer: viewer,
    sourceId: source.id,
    sourceAuthor: source.authorId,
    sourceText: source.body,
    sourceTime: source.created,
    move: source.move!,
    rootId: root.id,
    rootAuthor: root.authorId,
    rootTime: root.created,
    targetId: target.id,
    targetAuthor: target.authorId,
    targetTime: target.created,
    topic: source.topic,
  );
}

Future<void> _writePractice(
  BuildContext context,
  Entry source, {
  required bool hidden,
}) async {
  if (!canOpenPage(context)) return;
  final state = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(liveProvider);
  if (state.busy || !identical(state.board?.entries[source.id], source)) return;
  final origin = _practiceOrigin(state, source.id);
  if (origin == null) return;
  await showPageDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PracticeWriter(origin: origin, hidden: hidden),
  );
}

class _PracticeWriter extends ConsumerStatefulWidget {
  const _PracticeWriter({required this.origin, required this.hidden});
  final _PracticeOrigin origin;
  final bool hidden;

  @override
  ConsumerState<_PracticeWriter> createState() => _PracticeWriterState();
}

typedef _PracticeDraft = ({PracticeKind kind, String action, String result});

class _PracticeWriterState extends ConsumerState<_PracticeWriter> {
  final _action = TextEditingController();
  final _result = TextEditingController();
  final _focus = FocusNode(debugLabel: 'Practice writer');
  PracticeKind? _kind;
  String? _error;
  String? _requestId;
  _PracticeDraft? _preview, _attempt;
  bool _sending = false, _revoked = false, _expanded = false;

  @override
  void dispose() {
    _focus.dispose();
    _action.dispose();
    _result.dispose();
    super.dispose();
  }

  // A blocked or withdrawn suggestion must not reappear behind a preview
  // even if the discussion comes back in a subsequent refresh.
  bool _available(LiveState state) {
    if (!_revoked &&
        _practiceOrigin(state, widget.origin.sourceId) != widget.origin) {
      _revoked = true;
      _preview = null;
      _attempt = null;
    }
    return !_revoked;
  }

  bool get _active => mounted && canOpenPage(context) && !_sending && !_revoked;

  void _edit() {
    if (!_active) return;
    setState(() => _preview = null);
  }

  Future<void> _exit({bool back = false}) async {
    if (!_active) return;
    if (back && _preview != null) {
      _edit();
      return;
    }
    if (_action.text.trim().isNotEmpty || _result.text.trim().isNotEmpty) {
      _focus.requestFocus();
      final leave = await _confirmAction(
        context,
        context.tr('عندك تعديلات مش محفوظة'),
        context.tr('لو تجاهلت التعديلات هتفقد الكلام اللي كتبته.'),
        context.tr('تجاهل التعديلات'),
      );
      if (!leave || !mounted) return;
    }
    closePage<void>(context);
  }

  // Keep the two passages unambiguous in older clients that display the
  // original plain-text post. The server validates this same boundary.
  String _passage(String raw) => screenDemoText(
    raw.replaceAll(RegExp(r'[\r\n\u2028\u2029]+'), ' ').trim(),
  );

  void _review() {
    if (!_active || _preview != null || !_available(ref.read(liveProvider))) {
      return;
    }
    _focus.requestFocus();
    final kind = _kind;
    if (kind == null) {
      setState(() => _error = context.tr('اختار وصف لتجربتك.'));
      return;
    }
    try {
      final action = _passage(_action.text);
      final result = _passage(_result.text);
      for (final text in [action, result]) {
        final length = text.runes.length;
        if (length < 6 || length > 599) {
          throw const CommunityError('gh_invalid');
        }
        if (text == widget.origin.sourceText.trim()) {
          setState(
            () => _error = context.tr(
              'احكي تجربتك بكلامك، من غير ما تنقل النص الأصلي.',
            ),
          );
          return;
        }
      }
      if (action == result) {
        setState(
          () => _error = context.tr('احكي ردّ الفعل أو النتيجة بكلام مختلف.'),
        );
        return;
      }
      screenDemoText('$action\n\n$result');
      setState(() {
        _error = null;
        _preview = (kind: kind, action: action, result: result);
      });
    } on CommunityError catch (e) {
      setState(
        () => _error = e.code == 'gh_invalid'
            ? context.tr('اكتب كل جزء في فقرة من ٦ لـ٥٩٩ حرف.')
            : errorText(e),
      );
    }
  }

  Future<void> _publish(_PracticeDraft draft) async {
    if (!_active || _preview != draft) return;
    final state = ref.read(liveProvider);
    if (!_available(state) || state.busy || state.offline) return;
    setState(() => _sending = true);
    // A lost response must not post the same story twice. Re-previewing
    // unchanged words keeps the request ID. Editing either passage renews it.
    if (_attempt != draft) {
      _attempt = draft;
      _requestId = _newId();
    }
    try {
      final ok = await _act(context, ref, 'publish', {
        'kind': 'story',
        'topic': widget.origin.topic,
        'quoteId': widget.origin.sourceId,
        'intent': draft.kind.name,
        'body': '${draft.action}\n\n${draft.result}',
        'id': _requestId!,
      }, success: context.tr('تم نشر تجربتك.'));
      if (mounted && ok) finishPage<void>(context);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveProvider, (_, next) {
      _available(next);
    });
    final state = ref.watch(liveProvider);
    if (!_available(state)) {
      return AlertDialog(
        key: const ValueKey('live-practice-revoked'),
        scrollable: true,
        content: Text(context.tr('الخطوة مبقتش متاحة.')),
        actions: [
          TextButton(
            onPressed: () => closePage<void>(context),
            child: Text(context.tr('إغلاق')),
          ),
        ],
      );
    }
    final c = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 520;
    final preview = _preview;
    final source = state.board!.entries[widget.origin.sourceId]!;
    final mine = source.authorId == state.me!.id;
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
          focusNode: _focus,
          autofocus: true,
          skipTraversal: true,
          child: Dialog(
            key: const ValueKey('live-practice-editor'),
            constraints: const BoxConstraints(maxWidth: 580),
            clipBehavior: Clip.antiAlias,
            backgroundColor: c.surface,
            surfaceTintColor: Colors.transparent,
            insetPadding: EdgeInsets.all(compact ? 8 : 24),
            child: SingleChildScrollView(
              primary: false,
              key: ValueKey(('live-practice-scroll', preview != null)),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 16 : 24,
                vertical: 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (MediaQuery.textScalerOf(context).scale(16) <= 22) ...[
                        const SizedBox(
                          width: 72,
                          height: 46,
                          child: CharacterScene.repair(),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            preview == null
                                ? context.tr('احكي تجربتك')
                                : context.tr('معاينة'),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('live-practice-close'),
                        onPressed: _sending ? null : () => _exit(),
                        tooltip: context.tr('إغلاق'),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr(
                      'كلامك هيظهر لأعضاء غريب بلقبك المستعار. بلاش أسماء أو بيانات تواصل.',
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: c.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _source(
                    source,
                    mine || widget.hidden
                        ? null
                        : state.board!.members[source.authorId]?.name,
                  ),
                  if (preview == null)
                    ..._editor()
                  else
                    ..._reviewPane(state, preview, mine),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _source(Entry source, String? alias) {
    final c = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _MoveLabel(source.move!),
              if (alias != null)
                Text(
                  alias,
                  style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
                ),
            ],
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final direction = contentDirection(source.body, null);
              const style = TextStyle(fontSize: 16, height: 1.55);
              final measure = TextPainter(
                text: TextSpan(
                  text: source.body,
                  style: DefaultTextStyle.of(context).style.merge(style),
                ),
                textDirection: direction,
                textScaler: MediaQuery.textScalerOf(context),
                maxLines: 3,
              )..layout(maxWidth: constraints.maxWidth);
              final long = measure.didExceedMaxLines;
              measure.dispose();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    source.body,
                    key: const ValueKey('live-practice-origin'),
                    textDirection: direction,
                    maxLines: long && !_expanded ? 3 : null,
                    overflow: long && !_expanded ? TextOverflow.ellipsis : null,
                    style: style,
                  ),
                  if (long)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        key: const ValueKey('live-practice-expand'),
                        onPressed: () => setState(() => _expanded = !_expanded),
                        child: Text(
                          _expanded
                              ? context.tr('اختصار النص')
                              : context.tr('عرض النص كامل'),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _field(String name, String prompt, TextEditingController controller) {
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Text(
            prompt,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              height: 1.6,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Semantics(
          label: prompt,
          child: TextField(
            key: ValueKey('live-practice-$name'),
            controller: controller,
            minLines: 2,
            maxLines: 5,
            maxLength: 599,
            maxLengthEnforcement: MaxLengthEnforcement.none,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            textDirection: controller.text.trim().isEmpty
                ? null
                : contentDirection(controller.text, null),
            inputFormatters: [
              FilteringTextInputFormatter.deny(
                RegExp(r'[\r\n\u2028\u2029]+'),
                replacementString: ' ',
              ),
            ],
            textInputAction: name == 'action'
                ? TextInputAction.next
                : TextInputAction.done,
            onChanged: (_) => setState(() => _error = null),
            onTapOutside: (_) => _focus.requestFocus(),
            style: const TextStyle(fontSize: 16, height: 1.6),
            decoration: InputDecoration(
              filled: true,
              fillColor: c.surfaceContainerLow,
              counterText: controller.text.runes.length >= 500
                  ? '${controller.text.runes.length} / 599'
                  : '',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.outlineVariant),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _editor() {
    final c = Theme.of(context).colorScheme;
    return [
      const SizedBox(height: 12),
      Text(
        context.tr('طبّقت الخطوة إزاي؟'),
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final choice in PracticeKind.values)
            ChoiceChip(
              key: ValueKey('live-practice-choice-${choice.name}'),
              label: Text(choice.label),
              showCheckmark: false,
              selected: _kind == choice,
              onSelected: (_) => setState(() {
                _kind = choice;
                _error = null;
              }),
            ),
        ],
      ),
      if (_kind case final kind?)
        Text(
          kind.hint,
          style: TextStyle(fontSize: 14, color: c.primary, height: 1.55),
        ),
      _field('action', context.tr('عملت إيه فعلًا؟'), _action),
      _field('result', context.tr('إيه اللي حصل بعدها؟'), _result),
      if (_error case final message?) ...[
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            message,
            key: const ValueKey('live-practice-error'),
            style: TextStyle(color: c.error, fontSize: 15, height: 1.6),
          ),
        ),
      ],
      const SizedBox(height: 14),
      FilledButton(
        key: const ValueKey('live-practice-review'),
        onPressed: _review,
        child: Text(context.tr('معاينة')),
      ),
    ];
  }

  List<Widget> _reviewPane(LiveState state, _PracticeDraft draft, bool mine) {
    final c = Theme.of(context).colorScheme;
    return [
      const SizedBox(height: 12),
      _PracticeBody(Practice(draft.kind, draft.action, draft.result)),
      const SizedBox(height: 10),
      Text(
        mine
            ? context.tr(
                'تجربتك هتنزل كمنشور مرتبط بخطوتك. تقدر تفكّ الربط في أي وقت.',
              )
            : context.tr(
                'تجربتك هتنزل كمنشور مرتبط بالخطوة دي. صاحبها هيوصله إشعار ويقدر يفكّ الربط.',
              ),
        key: const ValueKey('live-practice-notice'),
        style: TextStyle(color: c.onSurfaceVariant, fontSize: 14, height: 1.6),
      ),
      if (state.offline)
        Text(
          context.tr('تعذّر الاتصال. راجع اتصالك وحاول من جديد.'),
          style: TextStyle(color: c.error),
        ),
      const SizedBox(height: 14),
      FilledButton(
        key: const ValueKey('live-practice-publish'),
        onPressed: _sending || state.busy || state.offline
            ? null
            : () => _publish(draft),
        child: _sending
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(context.tr('نشر التجربة')),
      ),
      TextButton(
        key: const ValueKey('live-practice-edit'),
        onPressed: _sending ? null : _edit,
        child: Text(context.tr('عدّل تجربتك')),
      ),
    ];
  }
}
