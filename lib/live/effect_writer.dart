part of 'network.dart';

typedef _EffectOrigin = ({
  String viewer,
  String topic,
  _ReadTurn root,
  _ReadTurn target,
});

_EffectOrigin? _effectOrigin(LiveState state, String id) {
  final b = state.board;
  final viewer = state.me?.id;
  final target = b?.entries[id];
  if (b == null ||
      viewer == null ||
      target == null ||
      !_canWriteEffect(b, target)) {
    return null;
  }
  final root = b.entries[target.parent ?? id];
  if (root == null) return null;
  return (
    viewer: viewer,
    topic: target.topic,
    root: _readTurn(root),
    target: _readTurn(target),
  );
}

Future<void> _writeEffect(
  BuildContext context,
  Entry target, {
  required bool hidden,
}) async {
  if (!canOpenPage(context)) return;
  final state = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(liveProvider);
  if (state.busy || !identical(state.board?.entries[target.id], target)) return;
  final origin = _effectOrigin(state, target.id);
  if (origin == null) return;
  await showPageDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _EffectWriter(origin: origin, hidden: hidden),
  );
}

class _EffectWriter extends ConsumerStatefulWidget {
  const _EffectWriter({required this.origin, required this.hidden});
  final _EffectOrigin origin;
  final bool hidden;

  @override
  ConsumerState<_EffectWriter> createState() => _EffectWriterState();
}

typedef _EffectDraft = ({ImpactKind kind, String text});

class _EffectWriterState extends ConsumerState<_EffectWriter> {
  final _text = TextEditingController();
  final _focus = FocusNode(debugLabel: 'Public effect writer');
  // A public reply always starts blank, even after a private reaction.
  ImpactKind? _kind;
  _EffectDraft? _preview, _attempt;
  String? _error, _id;
  bool _sending = false, _revoked = false;
  bool _expanded = false;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _available(LiveState state) {
    if (!_revoked &&
        _effectOrigin(state, widget.origin.target.id) != widget.origin) {
      _revoked = true;
      _preview = null;
      _attempt = null;
    }
    return !_revoked;
  }

  bool get _active => mounted && !_sending && !_revoked && canOpenPage(context);

  void _edit() {
    if (!_active) return;
    setState(() {
      _preview = null;
      _error = null;
    });
  }

  Future<void> _exit({bool back = false}) async {
    if (!_active) return;
    if (back && _preview != null) {
      _edit();
      return;
    }
    if (_text.text.trim().isNotEmpty) {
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

  void _review() {
    if (!_active || _preview != null || !_available(ref.read(liveProvider))) {
      return;
    }
    _focus.requestFocus();
    final kind = _kind;
    if (kind == null) {
      setState(() => _error = context.tr('اختار إيه اللي فرّق معاك.'));
      return;
    }
    try {
      final text = screenDemoText(_text.text.trim());
      final count = text.runes.length;
      if (count < 6 || count > 600) {
        throw const CommunityError('gh_invalid');
      }
      if (text == widget.origin.target.body.trim()) {
        setState(
          () => _error = context.tr(
            'احكي تجربتك بكلامك، من غير ما تنقل النص الأصلي.',
          ),
        );
        return;
      }
      setState(() {
        _error = null;
        _preview = (kind: kind, text: text);
      });
    } on CommunityError catch (e) {
      setState(
        () => _error = e.code == 'gh_invalid'
            ? context.tr('اكتب ردّك في ٦ لـ٦٠٠ حرف.')
            : errorText(e),
      );
    }
  }

  Future<void> _publish(_EffectDraft draft) async {
    if (!_active || _preview != draft) return;
    final state = ref.read(liveProvider);
    if (!_available(state) || state.busy || state.offline) return;
    final origin = widget.origin;
    setState(() {
      _sending = true;
      _error = null;
    });
    // A timeout might have followed an accepted write. Keep the same ID
    // until the reviewed words or the chosen meaning actually change.
    if (_attempt != draft) {
      _attempt = draft;
      _id = _newId();
    }
    try {
      await ref.read(liveProvider.notifier).send('publish', {
        'id': _id!,
        'topic': origin.topic,
        'kind': 'reply',
        'parent': origin.root.id,
        if (origin.target.id != origin.root.id) 'replyTo': origin.target.id,
        'intent': _effectWire(draft.kind),
        'body': draft.text,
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
        // A duplicate might have been published in another session. Keep
        // the draft attached to the exact contribution or close it.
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
    if (!_available(state)) {
      if (_sending) {
        return const PopScope<void>(
          canPop: false,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return AlertDialog(
        key: const ValueKey('live-effect-revoked'),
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
    final alias = widget.hidden
        ? null
        : state.board!.members[origin.target.author]?.name;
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
            key: const ValueKey('live-effect-editor'),
            constraints: const BoxConstraints(maxWidth: 560),
            clipBehavior: Clip.antiAlias,
            backgroundColor: c.surface,
            surfaceTintColor: Colors.transparent,
            insetPadding: EdgeInsets.all(compact ? 8 : 24),
            child: SingleChildScrollView(
              primary: false,
              key: ValueKey(('live-effect-scroll', preview != null)),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 16 : 22,
                vertical: 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (MediaQuery.textScalerOf(context).scale(16) <= 22) ...[
                        if (preview == null)
                          const SizedBox(
                            width: 68,
                            height: 46,
                            child: CharacterScene.listen(),
                          )
                        else
                          _ImpactPose(preview.kind, size: 54, play: true),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            preview != null
                                ? context.tr('راجع ردّك قبل النشر')
                                : context.tr('فرق معايا'),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('live-effect-editor-close'),
                        onPressed: _sending ? null : () => _exit(),
                        tooltip: context.tr('إغلاق'),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: _reference(
                        origin.target,
                        alias ?? context.tr('الكلام الأصلي'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (preview == null)
                    ..._editor()
                  else ...[
                    Text(preview.kind.label, style: _accent),
                    const SizedBox(height: 4),
                    Text(
                      preview.text,
                      key: const ValueKey('live-effect-preview'),
                      style: const TextStyle(fontSize: 17, height: 1.65),
                      textDirection: contentDirection(preview.text, null),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    context.tr(
                      'اختيارك وكلامك هيظهروا لأعضاء غريب بلقبك. تفاعلك الخاص هيفضل زي ما هو.',
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: c.onSurfaceVariant,
                    ),
                  ),
                  if (state.offline || _error != null) ...[
                    const SizedBox(height: 6),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        state.offline
                            ? context.tr(
                                'تعذّر الاتصال. راجع اتصالك وحاول من جديد.',
                              )
                            : _error!,
                        key: const ValueKey('live-effect-error'),
                        style: TextStyle(color: c.error, height: 1.55),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (preview == null)
                    FilledButton(
                      key: const ValueKey('live-effect-review'),
                      onPressed: _review,
                      child: Text(context.tr('معاينة')),
                    )
                  else ...[
                    FilledButton(
                      key: const ValueKey('live-effect-publish'),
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
                      key: const ValueKey('live-effect-edit'),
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

  TextStyle get _accent => TextStyle(
    fontSize: 15,
    height: 1.5,
    fontWeight: FontWeight.w700,
    color: Theme.of(context).colorScheme.primary,
  );

  Widget _reference(_ReadTurn turn, String caption) {
    final direction = contentDirection(turn.body, null);
    const style = TextStyle(fontSize: 16, height: 1.55);
    return LayoutBuilder(
      builder: (context, constraints) {
        final measure = TextPainter(
          text: TextSpan(
            text: turn.body,
            style: DefaultTextStyle.of(context).style.merge(style),
          ),
          textDirection: direction,
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 3,
        )..layout(maxWidth: constraints.maxWidth);
        final long = measure.didExceedMaxLines;
        measure.dispose();
        final collapsed = long && !_expanded;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(caption, style: _accent),
            Text(
              turn.body,
              key: const ValueKey('live-effect-origin'),
              textDirection: direction,
              style: style,
              maxLines: collapsed ? 3 : null,
              overflow: collapsed ? TextOverflow.ellipsis : null,
            ),
            if (long)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  key: const ValueKey('live-effect-expand-origin'),
                  onPressed: () => setState(() => _expanded = !_expanded),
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
    );
  }

  List<Widget> _editor() {
    final c = Theme.of(context).colorScheme;
    final count = _text.text.trim().runes.length;
    final selected = _kind;
    final hint = selected == null
        ? context.tr('إيه اللي اتغيّر عندك بعد ما قريت الكلام ده؟')
        : _effectHint(selected);
    return [
      Text(context.tr('الكلام ده أثّر فيك إزاي؟'), style: _accent),
      const SizedBox(height: 4),
      Wrap(
        spacing: 8,
        runSpacing: 2,
        children: [
          for (final kind in ImpactKind.values)
            ChoiceChip(
              key: ValueKey('live-effect-kind-${kind.name}'),
              selected: selected == kind,
              avatar: _ImpactPose(kind, size: 32, active: _kind == kind),
              showCheckmark: false,
              side: BorderSide(
                width: selected == kind ? 2 : 1,
                color: selected == kind ? c.primary : c.outlineVariant,
              ),
              label: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 28),
                child: Align(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    kind.label,
                    style: TextStyle(
                      fontWeight: selected == kind
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: (_) => setState(() {
                _kind = kind;
                _error = null;
              }),
            ),
        ],
      ),
      const SizedBox(height: 8),
      ExcludeSemantics(
        child: Text(
          hint,
          style: const TextStyle(
            fontSize: 15,
            height: 1.6,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      const SizedBox(height: 6),
      Semantics(
        label: hint,
        child: TextField(
          key: const ValueKey('live-effect-input'),
          controller: _text,
          minLines: 2,
          maxLines: 5,
          maxLength: 600,
          maxLengthEnforcement: MaxLengthEnforcement.none,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          textDirection: count == 0 ? null : contentDirection(_text.text, null),
          onChanged: (_) => setState(() => _error = null),
          onTapOutside: (_) => _focus.requestFocus(),
          textInputAction: TextInputAction.newline,
          style: const TextStyle(fontSize: 16, height: 1.6),
          decoration: InputDecoration(
            hintText: context.tr('بلاش أسماء أو بيانات تواصل.'),
            hintMaxLines: 2,
            filled: true,
            fillColor: c.surfaceContainerLow,
            counterText: count >= 500 ? '$count / 600' : '',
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
    ];
  }
}
