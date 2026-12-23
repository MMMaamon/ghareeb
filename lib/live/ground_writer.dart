part of 'network.dart';

/// Keep the exact words the writer saw. A new snapshot with the same IDs
/// but a different parent, split, author or text invalidates the draft.
typedef _GroundOrigin = ({
  String viewer,
  String topic,
  _ReadTurn root,
  _ReadTurn source,
  _ReadTurn target,
});

_GroundOrigin? _groundOrigin(LiveState state, String id, Ground mode) {
  final board = state.board;
  final viewer = state.me?.id;
  final target = board?.entries[id];
  if (board == null ||
      viewer == null ||
      target == null ||
      !_canGround(board, target, mode)) {
    return null;
  }
  final root = board.entries[target.parent ?? id];
  final source = mode == Ground.split
      ? target
      : _groundIndex(board).bySplit[id]?.source;
  if (source == null || root == null) return null;
  return (
    viewer: viewer,
    topic: target.topic,
    root: _readTurn(root),
    source: _readTurn(source),
    target: _readTurn(target),
  );
}

Future<void> _writeGround(
  BuildContext context,
  Entry target,
  Ground mode,
) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  if (!_scopeCommunity72(scope)) return;
  final state = scope.read(liveProvider);
  if (state.busy || !identical(state.board?.entries[target.id], target)) {
    return;
  }
  final origin = _groundOrigin(state, target.id, mode);
  if (origin == null) return;
  await showPageDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _GroundWriter(origin, mode),
  );
}

class _GroundWriter extends ConsumerStatefulWidget {
  const _GroundWriter(this.origin, this.mode);
  final _GroundOrigin origin;
  final Ground mode;

  @override
  ConsumerState<_GroundWriter> createState() => _GroundWriterState();
}

class _GroundWriterState extends ConsumerState<_GroundWriter> {
  final _agree = TextEditingController();
  final _action = TextEditingController();
  bool get _split => widget.mode == Ground.split;
  final _focus = FocusNode(debugLabel: 'Ground writer');
  String? _preview, _error, _attempt, _id;
  bool _busy = false, _revoked = false;
  final _expanded = <String>{};

  @override
  void dispose() {
    _agree.dispose();
    _action.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _available(LiveState state) {
    if (!_revoked &&
        _groundOrigin(state, widget.origin.target.id, widget.mode) !=
            widget.origin) {
      _revoked = true;
    }
    return !_revoked;
  }

  bool get _active => mounted && !_busy && !_revoked && canOpenPage(context);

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
    if (_agree.text.trim().isNotEmpty || _action.text.trim().isNotEmpty) {
      _focus.requestFocus();
      final discard = await _confirmAction(
        context,
        context.tr('عندك تعديلات مش محفوظة'),
        context.tr('لو تجاهلت التعديلات هتفقد الكلام اللي كتبته.'),
        context.tr('تجاهل التعديلات'),
      );
      if (!mounted || !discard) return;
    }
    closePage<void>(context);
  }

  String _passage(String raw) {
    final text = screenDemoText(raw.trim());
    final n = text.runes.length;
    if (n < 6 ||
        n > (_split ? 299 : 600) ||
        (_split && RegExp(r'[\r\n\u2028\u2029]').hasMatch(text)) ||
        text.runes.any(
          (c) =>
              (c < 32 && c != 9 && c != 10 && c != 13) ||
              c == 127 ||
              (c >= 0xd800 && c <= 0xdfff),
        )) {
      throw const CommunityError('gh_invalid');
    }
    if (RegExp(r'ftp\s*:', caseSensitive: false).hasMatch(text)) {
      throw const CommunityError('gh_contact');
    }
    return text;
  }

  void _review() {
    if (!_active || _preview != null || !_available(ref.read(liveProvider))) {
      return;
    }
    _focus.requestFocus();
    try {
      final parts = [if (_split) _passage(_agree.text), _passage(_action.text)];
      if (_split && parts.first == parts.last) {
        setState(
          () => _error = context.tr('اكتب الفكرة والتصرّف بكلام مختلف.'),
        );
        return;
      }
      // Check the joined paragraphs too, e.g. a phone number split across
      // fields. Only the two authored passages are sent, without captions.
      final body = screenDemoText(parts.join('\n\n'));
      final original = widget.origin.source.body.trim();
      final previous = widget.origin.target.body.trim();
      final quoted = {
        original,
        if (!_split) ...[previous, ...previous.split('\n\n')],
      };
      if (quoted.contains(body) || parts.any(quoted.contains)) {
        setState(
          () => _error = context.tr(
            'اكتب بطريقتك، من غير ما تنقل الكلام الأصلي.',
          ),
        );
        return;
      }
      setState(() {
        _error = null;
        _preview = body;
      });
    } on CommunityError catch (e) {
      setState(
        () => _error = e.code != 'gh_invalid'
            ? errorText(e)
            : _split
            ? context.tr('اكتب كل جزء في ٦ لـ٢٩٩ حرف، في فقرة واحدة.')
            : context.tr('اكتب ردّك في ٦ لـ٦٠٠ حرف.'),
      );
    }
  }

  Future<void> _publish(String text) async {
    if (!_active || _preview != text || !_readCommunity72(ref)) return;
    final state = ref.read(liveProvider);
    if (state.busy || state.offline || !_available(state)) return;
    final origin = widget.origin;
    setState(() {
      _busy = true;
      _error = null;
    });
    // A retry of the same reviewed words belongs to the same submission.
    if (_attempt != text) {
      _attempt = text;
      _id = _newId();
    }
    try {
      await ref.read(liveProvider.notifier).send('publish', {
        'id': _id!,
        'topic': origin.topic,
        'kind': 'reply',
        'parent': origin.root.id,
        if (origin.root.id != origin.target.id) 'replyTo': origin.target.id,
        'intent': widget.mode.wire,
        'body': text,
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
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveProvider, (_, next) {
      _available(next);
    });
    final state = ref.watch(liveProvider);
    if (!_community72(ref) || !_available(state)) {
      if (_busy) {
        return const PopScope<void>(
          canPop: false,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return AlertDialog(
        key: const ValueKey('ground-revoked'),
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
    final origin = widget.origin;
    final error = state.offline
        ? context.tr('تعذّر الاتصال. راجع اتصالك وحاول من جديد.')
        : _error;
    final accent = TextStyle(
      color: c.primary,
      fontWeight: FontWeight.w700,
      fontSize: 15,
      height: 1.55,
    );
    const prose = TextStyle(fontSize: 16, height: 1.6);
    final agree = context.tr('متفق معاك في');
    final action = context.tr('هتصرّف بشكل مختلف');
    final follow = context.tr('إيه اللي اتغيّر أو لسه مقتنع بيه؟');
    final otherAccent = accent.copyWith(color: c.tertiary);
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
            key: const ValueKey('ground-editor'),
            constraints: const BoxConstraints(maxWidth: 540),
            insetPadding: EdgeInsets.all(compact ? 8 : 24),
            clipBehavior: Clip.antiAlias,
            backgroundColor: c.surface,
            surfaceTintColor: Colors.transparent,
            child: SingleChildScrollView(
              key: ValueKey(('ground-scroll', preview != null)),
              primary: false,
              padding: EdgeInsets.all(compact ? 16 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      if (MediaQuery.textScalerOf(context).scale(16) <= 21) ...[
                        const SizedBox(
                          width: 56,
                          height: 42,
                          child: CharacterScene.invite(),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            preview == null
                                ? widget.mode.label
                                : context.tr('راجع ردّك قبل النشر'),
                            style: const TextStyle(
                              fontSize: 19,
                              height: 1.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('ground-close'),
                        tooltip: context.tr('إغلاق'),
                        onPressed: _busy ? null : () => _exit(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: c.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(context.tr('الكلام الأصلي'), style: accent),
                        _quote('ground-source', origin.source.body, prose),
                        if (!_split) ...[
                          const Divider(height: 20),
                          KeyedSubtree(
                            key: const ValueKey('ground-split'),
                            child: _GroundText(
                              state.board!.entries[origin.target.id]!,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (preview == null) ...[
                    if (_split) ...[
                      _input(
                        'ground-agree',
                        _agree,
                        agree,
                        accent,
                        hint: context.tr('إيه اللي شايفه صح في كلامه؟'),
                        next: true,
                      ),
                      const SizedBox(height: 10),
                    ],
                    _input(
                      _split ? 'ground-action' : 'ground-body',
                      _action,
                      _split ? action : follow,
                      _split ? otherAccent : accent,
                      hint: _split ? context.tr('إيه اللي هتعمله وليه؟') : null,
                    ),
                  ] else
                    Column(
                      key: const ValueKey('ground-reviewed'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_split) ...[
                          Text(agree, style: accent),
                          _reviewedText(preview.split('\n\n').first, prose),
                          const SizedBox(height: 10),
                        ],
                        Text(
                          _split ? action : widget.mode.label,
                          style: _split ? otherAccent : accent,
                        ),
                        _reviewedText(
                          _split ? preview.split('\n\n').last : preview,
                          prose,
                        ),
                      ],
                    ),
                  const SizedBox(height: 10),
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
                        key: const ValueKey('ground-error'),
                        style: TextStyle(color: c.error, height: 1.6),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (preview == null)
                    FilledButton(
                      key: const ValueKey('ground-preview'),
                      onPressed: _review,
                      child: Text(context.tr('معاينة')),
                    )
                  else ...[
                    FilledButton(
                      key: const ValueKey('ground-publish'),
                      onPressed: _busy || state.busy || state.offline
                          ? null
                          : () => _publish(preview),
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(context.tr('نشر في النقاش')),
                    ),
                    TextButton(
                      key: const ValueKey('ground-edit'),
                      onPressed: _busy ? null : _edit,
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

  Widget _quote(String id, String body, TextStyle style) {
    final direction = contentDirection(body, null);
    return LayoutBuilder(
      builder: (context, box) {
        final layout = TextPainter(
          text: TextSpan(
            text: body,
            style: DefaultTextStyle.of(context).style.merge(style),
          ),
          textDirection: direction,
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 4,
        )..layout(maxWidth: box.maxWidth);
        final long = layout.didExceedMaxLines;
        layout.dispose();
        final fold = long && !_expanded.contains(id);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              body,
              key: ValueKey(id),
              textDirection: direction,
              style: style,
              maxLines: fold ? 4 : null,
              overflow: fold ? TextOverflow.ellipsis : null,
            ),
            if (long)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  key: ValueKey('expand-$id'),
                  onPressed: () => setState(() {
                    if (fold) {
                      _expanded.add(id);
                    } else {
                      _expanded.remove(id);
                    }
                  }),
                  child: Text(
                    fold
                        ? context.tr('عرض النص كامل')
                        : context.tr('اختصار النص'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _reviewedText(String body, TextStyle style) =>
      Text(body, textDirection: contentDirection(body, null), style: style);

  Widget _input(
    String id,
    TextEditingController controller,
    String label,
    TextStyle style, {
    String? hint,
    bool next = false,
  }) {
    final c = Theme.of(context).colorScheme;
    final count = controller.text.trim().runes.length;
    final limit = _split ? 299 : 600;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(label, style: style)),
        const SizedBox(height: 5),
        Semantics(
          label: label,
          child: TextField(
            key: ValueKey(id),
            controller: controller,
            keyboardType: TextInputType.multiline,
            textInputAction: next
                ? TextInputAction.next
                : _split
                ? TextInputAction.done
                : TextInputAction.newline,
            minLines: 2,
            maxLines: 5,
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
            style: const TextStyle(fontSize: 16, height: 1.6),
            decoration: InputDecoration(
              hintText: hint,
              hintMaxLines: 3,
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
