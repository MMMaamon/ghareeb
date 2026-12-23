part of 'network.dart';

/// Capture each participant's actual words. Refreshing the board may replace
/// its objects, but a draft must never move to different words or speakers.
typedef _HeardOrigin = ({
  String viewer,
  String topic,
  Heard mode,
  _ReadTurn root,
  _ReadTurn prompt,
  _ReadTurn firstReply,
  _ReadTurn target,
});

_HeardOrigin? _heardOrigin(LiveState state, String id, Heard mode) {
  final board = state.board;
  final viewer = state.me?.id;
  final target = board?.entries[id];
  if (board == null ||
      viewer == null ||
      board.me?.id != viewer ||
      target == null ||
      target.parent == null ||
      !_canHear(board, target, mode)) {
    return null;
  }
  final root = board.entries[target.parent];
  final reply = mode == Heard.note ? target : board.entries[target.replyTo];
  if (root == null || reply == null || reply.parent != root.id) return null;
  final prompt = board.entries[reply.replyTo ?? root.id];
  if (prompt == null ||
      prompt.authorId == reply.authorId ||
      (mode == Heard.note
          ? prompt.authorId != viewer
          : reply.authorId != viewer || target.authorId != prompt.authorId)) {
    return null;
  }
  return (
    viewer: viewer,
    topic: target.topic,
    mode: mode,
    root: _readTurn(root),
    prompt: _readTurn(prompt),
    firstReply: _readTurn(reply),
    target: _readTurn(target),
  );
}

Future<void> _writeHeard(BuildContext context, Entry target, Heard mode) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  if (!_scopeCommunity72(scope) || state.busy) return;
  final origin = _heardOrigin(state, target.id, mode);
  if (origin == null ||
      origin.target != _readTurn(target) ||
      origin.topic != target.topic ||
      origin.root.id != target.parent ||
      target.heard != state.board?.entries[target.id]?.heard) {
    return;
  }
  await showPageDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _HeardWriter(origin),
  );
}

class _HeardWriter extends ConsumerStatefulWidget {
  const _HeardWriter(this.origin);
  final _HeardOrigin origin;

  @override
  ConsumerState<_HeardWriter> createState() => _HeardWriterState();
}

class _HeardWriterState extends ConsumerState<_HeardWriter> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  final _focus = FocusNode(debugLabel: 'Heard writer');
  final _expanded = <String>{};
  String? _preview, _error, _attempt, _id;
  bool _sending = false, _revoked = false;
  bool get _again => widget.origin.mode == Heard.again;
  bool get _active => mounted && !_sending && !_revoked && canOpenPage(context);

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _available(LiveState state) {
    final origin = widget.origin;
    if (!_revoked &&
        _heardOrigin(state, origin.target.id, origin.mode) != origin) {
      _revoked = true;
      _preview = _attempt = _id = null;
    }
    return !_revoked;
  }

  void _edit() {
    if (!_active) return;
    setState(() {
      _error = _preview = null;
    });
  }

  Future<void> _exit({bool back = false}) async {
    if (!_active) return;
    if (back && _preview != null) {
      _edit();
      return;
    }
    if (_first.text.trim().isNotEmpty || _second.text.trim().isNotEmpty) {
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
              key: const ValueKey('heard-discard'),
              onPressed: () => closePage(dialog, true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(dialog).colorScheme.error,
              ),
              child: Text(dialog.tr('تجاهل التعديلات')),
            ),
          ],
        ),
      );
      if (!mounted || discard != true) return;
    }
    closePage<void>(context);
  }

  void _review() {
    if (!_active || _preview != null || !_available(ref.read(liveProvider))) {
      return;
    }
    _focus.requestFocus();
    try {
      final a = screenDemoText(_first.text);
      final b = screenDemoText(_second.text);
      final origin = widget.origin;
      final repeated = context.tr('اكتب بطريقتك من غير تكرار أو نقل.');
      final spaces = RegExp(r'\s+');
      if (a.replaceAll(spaces, ' ') == b.replaceAll(spaces, ' ')) {
        setState(() => _error = repeated);
        return;
      }
      // A contact detail split across the fields is screened as a whole too.
      final body = Heard.validate('$a\n\n$b');
      if (Heard.copiesSource(body, origin.target.body) ||
          (_again && Heard.copiesSource(body, origin.firstReply.body))) {
        setState(() => _error = repeated);
        return;
      }
      setState(() {
        _preview = body;
        _error = null;
        _expanded.clear();
      });
    } on CommunityError catch (e) {
      setState(
        () => _error = e.code == 'gh_invalid'
            ? context.tr('اكتب كل جزء في ٦ لـ٣٠٠ حرف.')
            : errorText(e),
      );
    }
  }

  Future<void> _publish(String reviewed) async {
    if (!_active || _preview != reviewed || !_readCommunity72(ref)) {
      return;
    }
    final state = ref.read(liveProvider);
    if (state.busy || state.offline || !_available(state)) return;
    final origin = widget.origin;
    setState(() {
      _sending = true;
      _error = null;
    });
    if (_attempt != reviewed) {
      _attempt = reviewed;
      _id = _newId();
    }
    try {
      await ref.read(liveProvider.notifier).send('publish', {
        'id': _id!,
        'topic': origin.topic,
        'kind': 'reply',
        'parent': origin.root.id,
        'replyTo': origin.target.id,
        'intent': origin.mode.wire,
        'body': reviewed,
      });
      if (!mounted || ref.read(liveProvider).me?.id != origin.viewer) return;
      notice(context, context.tr('تم نشر ردّك.'));
      finishPage<void>(context);
    } catch (e) {
      if (!mounted) return;
      final code = e is CommunityError ? e.code : null;
      if (code == 'gh_duplicate' ||
          code == 'gh_missing' ||
          code == 'gh_forbidden') {
        setState(() => _revoked = true);
        if (code == 'gh_duplicate') {
          await ref.read(liveProvider.notifier).refresh();
        }
      } else {
        setState(() => _error = _liveError(code));
      }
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
    if (!_community72(ref) || !_available(state)) {
      if (_sending) {
        return const PopScope<void>(
          canPop: false,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return AlertDialog(
        key: const ValueKey('heard-revoked'),
        scrollable: true,
        content: Text(
          context.tr('مبقاش ممكن تبعت الردّ ده. ارجع للنقاش وشوف آخر كلام.'),
        ),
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
    final first = _again
        ? context.tr('هقولها دلوقتي')
        : context.tr('كلامك وصلني إزاي');
    final second = _again
        ? context.tr('إيه اللي خلّاني أغيّر كلامي')
        : context.tr('إيه اللي كان يفرق معايا');
    final error = state.offline
        ? context.tr('تعذّر الاتصال. راجع اتصالك وحاول من جديد.')
        : _error;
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
            key: const ValueKey('heard-writer'),
            constraints: const BoxConstraints(maxWidth: 560),
            insetPadding: EdgeInsets.all(compact ? 8 : 24),
            clipBehavior: Clip.antiAlias,
            backgroundColor: c.surface,
            surfaceTintColor: Colors.transparent,
            child: SingleChildScrollView(
              key: ValueKey(('heard-scroll', preview != null)),
              primary: false,
              padding: EdgeInsets.all(compact ? 16 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _header(preview != null),
                  const SizedBox(height: 8),
                  if (_again) ...[
                    _excerpt(
                      'heard-original',
                      context.tr('كلامي الأول'),
                      widget.origin.firstReply.body,
                      c.primary,
                    ),
                    const SizedBox(height: 6),
                  ],
                  _excerpt(
                    'heard-source',
                    _again ? Heard.note.label : context.tr('الكلام الأصلي'),
                    widget.origin.target.body,
                    _again ? c.tertiary : c.primary,
                  ),
                  const SizedBox(height: 12),
                  if (preview == null) ...[
                    Text(
                      _again
                          ? context.tr(
                              'جرّب تقولها من جديد. ردّك الأول هيفضل في النقاش.',
                            )
                          : context.tr(
                              'احكي عن إحساسك من غير ما تفترض نية صاحب الردّ.',
                            ),
                      style: _prose,
                    ),
                    const SizedBox(height: 12),
                    _field(_first, first, c.primary),
                    const SizedBox(height: 10),
                    _field(_second, second, c.tertiary),
                  ] else
                    _reviewed(preview, first, second, c),
                  const SizedBox(height: 12),
                  Text(
                    context.tr(
                      'كل الشخصيات هنا تقدر تقرأ ردّك. بلاش أسماء أو بيانات تواصل.',
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: c.onSurfaceVariant,
                    ),
                  ),
                  if (error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        key: const ValueKey('heard-error'),
                        style: TextStyle(color: c.error, height: 1.6),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (preview == null)
                    FilledButton(
                      key: const ValueKey('heard-review'),
                      onPressed: _review,
                      child: Text(context.tr('معاينة')),
                    )
                  else ...[
                    FilledButton(
                      key: const ValueKey('heard-publish'),
                      onPressed: _sending || state.busy || state.offline
                          ? null
                          : () => _publish(preview),
                      child: _sending
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(context.tr('نشر في النقاش')),
                    ),
                    TextButton(
                      key: const ValueKey('heard-edit'),
                      onPressed: _sending ? null : _edit,
                      child: Text(context.tr('عدّل كلامك')),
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

  static const _prose = TextStyle(fontSize: 16, height: 1.6);
  TextStyle _accent(Color color) => TextStyle(
    fontSize: 15,
    height: 1.55,
    fontWeight: FontWeight.w700,
    color: color,
  );

  Widget _header(bool reviewing) => Row(
    children: [
      if (MediaQuery.textScalerOf(context).scale(16) <= 21) ...[
        SizedBox(
          width: 60,
          height: 42,
          child: _again
              ? const CharacterScene.repair()
              : const CharacterScene.listen(),
        ),
        const SizedBox(width: 8),
      ],
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            reviewing
                ? context.tr('راجع ردّك قبل النشر')
                : widget.origin.mode.label,
            style: const TextStyle(
              fontSize: 19,
              height: 1.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      IconButton(
        key: const ValueKey('heard-close'),
        tooltip: context.tr('إغلاق'),
        onPressed: _sending ? null : () => _exit(),
        icon: const Icon(Icons.close_rounded),
      ),
    ],
  );

  Widget _excerpt(String id, String label, String body, Color color) {
    final direction = contentDirection(body, null);
    final limit = _again ? 2 : 3;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: LayoutBuilder(
        builder: (context, box) {
          final text = TextPainter(
            text: TextSpan(
              text: body,
              style: DefaultTextStyle.of(context).style.merge(_prose),
            ),
            textDirection: direction,
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: limit,
          )..layout(maxWidth: box.maxWidth);
          final long = text.didExceedMaxLines;
          text.dispose();
          final expanded = _expanded.contains(id);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: _accent(color)),
              Text(
                body,
                key: ValueKey(id),
                textDirection: direction,
                style: _prose,
                maxLines: long && !expanded ? limit : null,
                overflow: long && !expanded ? TextOverflow.ellipsis : null,
              ),
              if (long)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: ValueKey('expand-$id'),
                    onPressed: () => setState(() {
                      if (expanded) {
                        _expanded.remove(id);
                      } else {
                        _expanded.add(id);
                      }
                    }),
                    child: Text(
                      expanded
                          ? context.tr('اختصار النص')
                          : context.tr('عرض النص كامل'),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _reviewed(String body, String first, String second, ColorScheme c) {
    final parts = body.split('\n\n');
    return Column(
      key: const ValueKey('heard-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(first, style: _accent(c.primary)),
        const SizedBox(height: 5),
        Container(
          decoration: BoxDecoration(
            color: c.primary.withValues(alpha: .065),
            borderRadius: BorderRadius.circular(12),
            border: BorderDirectional(
              start: BorderSide(width: 3, color: c.primary),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(
            parts.first,
            textDirection: contentDirection(parts.first, null),
            style: _prose.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 10),
        Text(second, style: _accent(c.tertiary)),
        Text(
          parts.last,
          textDirection: contentDirection(parts.last, null),
          style: _prose,
        ),
      ],
    );
  }

  Widget _field(TextEditingController controller, String label, Color color) {
    final c = Theme.of(context).colorScheme;
    final count = controller.text.trim().runes.length;
    const limit = Heard.maxLength;
    final first = controller == _first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(label, style: _accent(color))),
        const SizedBox(height: 5),
        Semantics(
          label: label,
          child: TextField(
            key: ValueKey(first ? 'heard-first' : 'heard-second'),
            controller: controller,
            minLines: 2,
            maxLines: 5,
            keyboardType: TextInputType.multiline,
            textInputAction: first
                ? TextInputAction.next
                : TextInputAction.done,
            maxLength: limit,
            maxLengthEnforcement: MaxLengthEnforcement.none,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            onTapOutside: (_) => _focus.requestFocus(),
            onChanged: (_) => setState(() => _error = null),
            textDirection: count == 0
                ? null
                : contentDirection(controller.text, null),
            style: _prose,
            decoration: InputDecoration(
              filled: true,
              fillColor: c.surfaceContainerLow,
              counterText: count >= limit - 40 ? '$count / $limit' : '',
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
}
