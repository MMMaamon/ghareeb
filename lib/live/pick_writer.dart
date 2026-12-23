part of 'network.dart';

/// Keep only the visible source and current selection, never a second post.
/// An edit cannot change owners or overwrite a newer selection after refresh.
typedef _PickDraft = ({
  _ReadTurn source,
  String? parent,
  String? quote,
  HighlightLens? lens,
  String note,
});

_PickDraft? _pickDraft(LiveState state, String id) {
  final entry = state.board?.entries[id];
  if (entry == null ||
      entry.authorId != state.me?.id ||
      !state.pickSources.contains(id)) {
    return null;
  }
  final mine = _picksFor(state, entry.authorId);
  final old = mine.where((p) => p.post == id).firstOrNull;
  if (old == null && mine.length >= 3) return null;
  return (
    source: _readTurn(entry),
    parent: entry.parent,
    quote: entry.quoteId,
    lens: old?.lens,
    note: old?.note ?? '',
  );
}

Future<void> _editPick(BuildContext context, Entry entry) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  if (!_scopeCommunity72(scope)) return;
  final state = scope.read(liveProvider);
  final draft = _pickDraft(state, entry.id);
  if (state.busy ||
      draft == null ||
      draft.source != _readTurn(entry) ||
      draft.parent != entry.parent ||
      draft.quote != entry.quoteId) {
    return;
  }
  await showPageDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PickWriter(draft),
  );
}

class _PickWriter extends ConsumerStatefulWidget {
  const _PickWriter(this.draft);
  final _PickDraft draft;

  @override
  ConsumerState<_PickWriter> createState() => _PickWriterState();
}

class _PickWriterState extends ConsumerState<_PickWriter> {
  late final _PickDraft _draft = widget.draft;
  late final _note = TextEditingController(text: _draft.note);
  late final _initial = _draft.lens ?? HighlightLens.everyday;
  late HighlightLens _lens = _initial;
  final _focus = FocusNode(debugLabel: 'Story selection');
  bool _busy = false, _revoked = false;
  String? _reviewedNote, _error;

  @override
  void dispose() {
    _focus.dispose();
    _note.dispose();
    super.dispose();
  }

  bool _available(LiveState s) {
    if (_pickDraft(s, _draft.source.id) != _draft) _revoked = true;
    return !_revoked;
  }

  bool get _active => mounted && !_busy && !_revoked && canOpenPage(context);

  void _revise() {
    if (!_active) return;
    setState(() {
      _reviewedNote = null;
      _error = null;
    });
  }

  Future<void> _exit({bool back = false}) async {
    if (!_active) return;
    if (back && _reviewedNote != null) {
      _revise();
      return;
    }
    if (_note.text.trim() != _draft.note || _lens != _initial) {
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

  void _preview() {
    if (!_active ||
        _reviewedNote != null ||
        !_available(ref.read(liveProvider))) {
      return;
    }
    _focus.requestFocus();
    final raw = _note.text.trim();
    try {
      final note = raw.isEmpty ? '' : screenDemoText(raw);
      if (note.isNotEmpty) {
        if (RegExp(r'ftp\s*:', caseSensitive: false).hasMatch(note)) {
          throw const CommunityError('gh_contact');
        }
        if (note.runes.length < 6 ||
            note.runes.length > 180 ||
            note.runes.any(
              (c) =>
                  (c < 32 && c != 9 && c != 10 && c != 13) ||
                  c == 127 ||
                  (c >= 0xd800 && c <= 0xdfff),
            )) {
          throw const CommunityError('gh_invalid');
        }
        if (note == _draft.source.body.trim()) {
          setState(
            () => _error = context.tr(
              'اكتب بطريقتك، من غير ما تنقل الكلام الأصلي.',
            ),
          );
          return;
        }
      }
      setState(() {
        _error = null;
        _reviewedNote = note;
      });
    } on CommunityError catch (e) {
      setState(
        () => _error = e.code == 'gh_invalid'
            ? context.tr('اختياري، من ٦ لـ١٨٠ حرف')
            : errorText(e),
      );
    }
  }

  Future<void> _save(String note) async {
    if (!_active || note != _reviewedNote || !_readCommunity72(ref)) {
      return;
    }
    final s = ref.read(liveProvider);
    if (s.busy || s.offline || !_available(s)) return;
    setState(() => _busy = true);
    final ok = await _act(context, ref, 'pick', {
      'post': _draft.source.id,
      'lens': _lens.name,
      'note': note,
    });
    if (!mounted) return;
    if (ok) {
      finishPage<void>(context);
    } else {
      setState(() {
        _busy = false;
        _error = context.tr('تعذّر الاتصال. راجع اتصالك وحاول من جديد.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    if (!_community72(ref) || !_available(s)) {
      if (_busy) {
        return const PopScope<void>(
          canPop: false,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return AlertDialog(
        key: const ValueKey('story-revoked'),
        scrollable: true,
        content: Text(context.tr('المشاركة مبقتش متاحة.')),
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
    final review = _reviewedNote;
    final count = _note.text.trim().runes.length;
    final error = s.offline
        ? context.tr('تعذّر الاتصال. راجع اتصالك وحاول من جديد.')
        : _error;
    const prose = TextStyle(fontSize: 16, height: 1.65);
    final accent = prose.copyWith(
      fontWeight: FontWeight.w700,
      color: c.primary,
    );
    final why = context.tr('ليه اخترت الموقف ده؟');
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
            key: const ValueKey('story-writer'),
            constraints: const BoxConstraints(maxWidth: 530),
            insetPadding: EdgeInsets.all(compact ? 8 : 24),
            clipBehavior: Clip.antiAlias,
            surfaceTintColor: Colors.transparent,
            backgroundColor: c.surface,
            child: SingleChildScrollView(
              key: ValueKey(('story-scroll', review != null)),
              primary: false,
              padding: EdgeInsets.all(compact ? 16 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          review == null
                              ? context.tr('حكايتي')
                              : context.tr('راجع حكايتك'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('story-close'),
                        onPressed: _busy ? null : () => _exit(),
                        tooltip: context.tr('إغلاق'),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: c.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              width: 65,
                              height: 52,
                              child: _lensScene(_lens),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(_lens.label, style: accent)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _draft.source.body,
                          textDirection: contentDirection(
                            _draft.source.body,
                            null,
                          ),
                          style: prose,
                          maxLines: review == null ? 4 : null,
                          overflow: review == null
                              ? TextOverflow.ellipsis
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (review == null) ...[
                    Text(context.tr('اختار وصف لمشاركتك'), style: accent),
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        for (final lens in HighlightLens.values)
                          ChoiceChip(
                            key: ValueKey('story-lens-${lens.name}'),
                            selected: lens == _lens,
                            label: Text(lens.label),
                            onSelected: (_) => setState(() => _lens = lens),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ExcludeSemantics(
                      child: Text(
                        why,
                        style: accent.copyWith(color: c.tertiary),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      label: why,
                      child: TextField(
                        key: const ValueKey('story-note'),
                        controller: _note,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        minLines: 2,
                        maxLines: 5,
                        maxLength: 180,
                        maxLengthEnforcement: MaxLengthEnforcement.none,
                        autocorrect: false,
                        enableSuggestions: false,
                        enableIMEPersonalizedLearning: false,
                        onTapOutside: (_) => _focus.requestFocus(),
                        onChanged: (_) => setState(() => _error = null),
                        textDirection: count == 0
                            ? null
                            : contentDirection(_note.text, null),
                        style: prose,
                        decoration: InputDecoration(
                          hintText: context.tr('اختياري، من ٦ لـ١٨٠ حرف'),
                          hintMaxLines: 3,
                          counterText: count >= 130 ? '$count / 180' : '',
                          filled: true,
                          fillColor: c.surfaceContainerLow,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ] else if (review.isNotEmpty) ...[
                    Text(why, style: accent.copyWith(color: c.tertiary)),
                    Text(
                      review,
                      style: prose,
                      textDirection: contentDirection(review, null),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    context.tr(
                      'اللي يقدر يشوف الكلام الأصلي هيشوفه في حكايتك مع السبب اللي كتبته.',
                    ),
                    style: TextStyle(
                      color: c.onSurfaceVariant,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                  if (error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        key: const ValueKey('story-error'),
                        style: prose.copyWith(color: c.error),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (review == null)
                    FilledButton(
                      key: const ValueKey('story-preview'),
                      onPressed: _preview,
                      child: Text(context.tr('معاينة')),
                    )
                  else ...[
                    FilledButton(
                      key: const ValueKey('story-submit'),
                      onPressed: _busy || s.busy || s.offline
                          ? null
                          : () => _save(review),
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _draft.lens == null
                                  ? context.tr('ضيف لحكايتي')
                                  : context.tr('حفظ التعديل'),
                            ),
                    ),
                    TextButton(
                      key: const ValueKey('story-revise'),
                      onPressed: _busy ? null : _revise,
                      child: Text(context.tr('تعديل')),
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
