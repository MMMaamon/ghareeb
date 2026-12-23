part of 'network.dart';

/// Renewing the feed may replace objects. Keep a draft only while its viewer,
/// the original post and the exact contribution being answered still match.
typedef _VoiceOrigin = ({
  String viewer,
  String topic,
  _ReadTurn root,
  _ReadTurn source,
});

_VoiceOrigin? _voiceOrigin(LiveState state, String id) {
  final board = state.board;
  final viewer = state.me?.id;
  final source = board?.entries[id];
  if (board == null ||
      viewer == null ||
      board.me?.id != viewer ||
      source == null ||
      !_canVoice(board, source)) {
    return null;
  }
  final root = board.entries[source.parent ?? id];
  if (root == null) return null;
  return (
    viewer: viewer,
    topic: source.topic,
    root: _readTurn(root),
    source: _readTurn(source),
  );
}

Future<void> _writeVoice(BuildContext context, Entry source) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  if (!_scopeCommunity72(scope) || state.busy) return;
  final origin = _voiceOrigin(state, source.id);
  if (origin == null ||
      origin.source != _readTurn(source) ||
      origin.topic != source.topic ||
      origin.root.id != (source.parent ?? source.id)) {
    return;
  }
  await showPageDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _VoiceWriter(origin),
  );
}

class _VoiceWriter extends ConsumerStatefulWidget {
  const _VoiceWriter(this.origin);
  final _VoiceOrigin origin;

  @override
  ConsumerState<_VoiceWriter> createState() => _VoiceWriterState();
}

class _VoiceWriterState extends ConsumerState<_VoiceWriter> {
  final _line = TextEditingController();
  final _reason = TextEditingController();
  final _focus = FocusNode(debugLabel: 'Voice writer');
  String? _preview, _error, _attempt, _id;
  bool _sending = false, _revoked = false, _expanded = false;

  @override
  void dispose() {
    _line.dispose();
    _reason.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _active => mounted && !_sending && !_revoked && canOpenPage(context);

  bool _available(LiveState state) {
    if (!_revoked &&
        _voiceOrigin(state, widget.origin.source.id) != widget.origin) {
      _revoked = true;
      _preview = _attempt = null;
    }
    return !_revoked;
  }

  void _edit() {
    if (!_active) return;
    setState(() {
      _error = null;
      _preview = null;
    });
  }

  Future<void> _exit({bool back = false}) async {
    if (!_active) return;
    if (back && _preview != null) {
      _edit();
      return;
    }
    if (_line.text.trim().isNotEmpty || _reason.text.trim().isNotEmpty) {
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
              key: const ValueKey('voice-discard'),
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
      final line = screenDemoText(_line.text);
      final reason = screenDemoText(_reason.text);
      if (line == reason) {
        setState(
          () => _error = context.tr('اكتب الكلام والسبب بطريقتك من غير تكرار.'),
        );
        return;
      }
      // Screen both paragraphs together, including contacts split over fields.
      final body = VoiceLine.validate('$line\n\n$reason');
      if (VoiceLine.copiesSource(body, widget.origin.source.body)) {
        setState(
          () => _error = context.tr(
            'اكتب بطريقتك، من غير ما تنقل الكلام الأصلي.',
          ),
        );
        return;
      }
      setState(() {
        _preview = body;
        _error = null;
        _expanded = false;
      });
    } on CommunityError catch (e) {
      setState(
        () => _error = e.code == 'gh_invalid'
            ? context.tr('اكتب الكلام في ٦ لـ٢٤٠ حرف، والسبب في ٦ لـ٣٠٠ حرف.')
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
    // Reuse the submission ID on retry only for the same reviewed text.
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
        if (origin.root.id != origin.source.id) 'replyTo': origin.source.id,
        'intent': VoiceLine.wire,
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
        key: const ValueKey('voice-revoked'),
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
    final line = context.tr('الكلام اللي هقوله');
    final reason = context.tr('ليه اخترت الكلام ده؟');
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
            key: const ValueKey('voice-writer'),
            constraints: const BoxConstraints(maxWidth: 540),
            insetPadding: EdgeInsets.all(compact ? 8 : 24),
            clipBehavior: Clip.antiAlias,
            backgroundColor: c.surface,
            surfaceTintColor: Colors.transparent,
            child: SingleChildScrollView(
              key: ValueKey(('voice-scroll', preview != null)),
              primary: false,
              padding: EdgeInsets.all(compact ? 16 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _header(preview != null),
                  const SizedBox(height: 8),
                  _source(c),
                  const SizedBox(height: 12),
                  if (preview == null) ...[
                    Text(
                      context.tr(
                        'لو كنت مكان صاحب الكلام، هتقول إيه للشخص التاني؟',
                      ),
                      style: _prose,
                    ),
                    const SizedBox(height: 12),
                    _field(_line, line, c.primary, VoiceLine.maxLine),
                    const SizedBox(height: 10),
                    _field(_reason, reason, c.tertiary, VoiceLine.maxReason),
                  ] else
                    _reviewed(preview, line, reason, c),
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
                        key: const ValueKey('voice-error'),
                        style: TextStyle(color: c.error, height: 1.6),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (preview == null)
                    FilledButton(
                      key: const ValueKey('voice-review'),
                      onPressed: _review,
                      child: Text(context.tr('معاينة')),
                    )
                  else ...[
                    FilledButton(
                      key: const ValueKey('voice-publish'),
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
                      key: const ValueKey('voice-edit'),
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
        const SizedBox(width: 62, height: 44, child: CharacterScene.invite()),
        const SizedBox(width: 8),
      ],
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            reviewing
                ? context.tr('راجع ردّك قبل النشر')
                : context.tr('هتقول إيه؟'),
            style: const TextStyle(
              fontSize: 19,
              height: 1.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      IconButton(
        key: const ValueKey('voice-close'),
        tooltip: context.tr('إغلاق'),
        onPressed: _sending ? null : () => _exit(),
        icon: const Icon(Icons.close_rounded),
      ),
    ],
  );

  Widget _source(ColorScheme c) {
    final body = widget.origin.source.body;
    final direction = contentDirection(body, null);
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: LayoutBuilder(
        builder: (context, box) {
          final layout = TextPainter(
            text: TextSpan(
              text: body,
              style: DefaultTextStyle.of(context).style.merge(_prose),
            ),
            textDirection: direction,
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 3,
          )..layout(maxWidth: box.maxWidth);
          final long = layout.didExceedMaxLines;
          layout.dispose();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.tr('الكلام الأصلي'), style: _accent(c.primary)),
              Text(
                body,
                key: const ValueKey('voice-source'),
                textDirection: direction,
                style: _prose,
                maxLines: long && !_expanded ? 3 : null,
                overflow: long && !_expanded ? TextOverflow.ellipsis : null,
              ),
              if (long)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: const ValueKey('expand-voice-source'),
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
    );
  }

  Widget _reviewed(String body, String line, String reason, ColorScheme c) {
    final parts = body.split('\n\n');
    return Column(
      key: const ValueKey('voice-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(line, style: _accent(c.primary)),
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
        Text(reason, style: _accent(c.tertiary)),
        Text(
          parts.last,
          textDirection: contentDirection(parts.last, null),
          style: _prose,
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    Color color,
    int limit,
  ) {
    final c = Theme.of(context).colorScheme;
    final count = controller.text.trim().runes.length;
    final first = controller == _line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(label, style: _accent(color))),
        const SizedBox(height: 5),
        Semantics(
          label: label,
          child: TextField(
            key: ValueKey(first ? 'voice-line' : 'voice-reason'),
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
