part of 'network.dart';

/// Only the post and the visible excerpt are offered. Once opened the editor
/// belongs to the exact turn that was tapped, even if the feed picks a newer
/// excerpt. No draft is saved to the board or carried to a different viewer.
class _Inline68 extends ConsumerWidget {
  const _Inline68({
    required this.root,
    required this.turn,
    required this.hidden,
    this.partTarget,
    this.follow,
    this.onFinish,
  });
  final Entry? partTarget;
  final _Follow71? follow;
  final ValueChanged<String?>? onFinish;
  final Entry root;
  final Entry? turn;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!_community72(ref) || root.parent != null) {
      return const SizedBox.shrink();
    }
    final state = ref.watch(liveProvider);
    final board = state.board;
    if (board == null ||
        board.me == null ||
        !_circleAnchorMatches(board, root)) {
      return const SizedBox.shrink();
    }
    return _InlineEditor68(
      key: ValueKey((board.me!.id, _readTurn(root), root.intent, root.topic)),
      source: this,
      viewer: board.me!.id,
      state: state,
    );
  }
}

class _InlineEditor68 extends ConsumerStatefulWidget {
  const _InlineEditor68({
    required super.key,
    required this.source,
    required this.viewer,
    required this.state,
  });
  final _Inline68 source;
  final String viewer;
  final LiveState state;

  @override
  ConsumerState<_InlineEditor68> createState() => _InlineEditor68State();
}

class _InlineEditor68State extends ConsumerState<_InlineEditor68>
    with AutomaticKeepAliveClientMixin {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Entry? _target;
  ReplyStyle? _style;
  bool _sending = false, _revoked = false;
  String? _preview, _error, _sent;
  (String, String, ReplyStyle?, int?)? _attempt;
  int? _passage;
  bool _choosing = false;
  bool get _part => widget.source.partTarget != null;
  _Follow71? get _follow => widget.source.follow;
  _Lens71 _lens = _Lens71.reason;

  @override
  void initState() {
    super.initState();
    if (_follow case final follow?) {
      _target = widget.source.turn!;
      if (follow.asking) _style = ReplyStyle.ask;
      _showEditor();
      return;
    }
    final source = widget.source.partTarget;
    if (source == null) return;
    _target = source;
    _choosing = splitPassages(source.body).length > 1;
    if (!_choosing) _passage = 0;
    _showEditor();
  }

  Key _key(String original) => ValueKey(
    _follow != null
        ? 'follow71-${_target!.id}-$original'
        : _part
        ? 'portion70-${_target!.id}-$original'
        : original,
  );

  void _selectLine(Entry target, int? index) {
    if (!_ready(target) || _preview != null) return;
    if (index == null) _focus.unfocus();
    setState(() {
      _choosing = index == null;
      if (index != null) _passage = index;
      _error = null;
    });
    _showEditor();
  }

  String? _id;
  Entry get root => widget.source.root;

  @override
  bool get wantKeepAlive => _target != null;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _allowed(LiveState s, Entry target) {
    final b = s.board;
    return b != null &&
        s.me?.id == widget.viewer &&
        (target.id == root.id || target.parent == root.id) &&
        _circleAnchorMatches(b, root) &&
        b.entries[root.id]?.intent == root.intent &&
        _circleAnchorMatches(b, target) &&
        _canDiscussWith(b, target) &&
        (_follow == null ||
            (_follow!.current(b, target, widget.viewer) &&
                (_follow!.asking || _follow!.answering(widget.viewer)))) &&
        (!_part ||
            (_canPassage(b, target) &&
                b.entries[target.id]?.intent == target.intent &&
                (_choosing || _passage != null)));
  }

  bool _ready(Entry target) {
    if (!mounted ||
        _sending ||
        _revoked ||
        !canOpenPage(context) ||
        !_readCommunity72(ref)) {
      return false;
    }
    final state = ref.read(liveProvider);
    return !state.busy && !state.offline && _allowed(state, target);
  }

  void _showEditor() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _target == null || _revoked) return;
      if (_preview == null && !_choosing) _focus.requestFocus();
      Scrollable.ensureVisible(
        context,
        alignment: .58,
        duration: const Duration(milliseconds: 180),
      );
    });
  }

  void _open(Entry target) {
    if (_target != null || !_ready(target)) return;
    setState(() {
      _target = target;
      _sent = null;
    });
    updateKeepAlive();
    _showEditor();
  }

  void _clear({String? sent}) {
    _focus.unfocus();
    _text.clear();
    if (_part || _follow != null) {
      widget.source.onFinish?.call(sent);
      return;
    }
    setState(() {
      _revoked = false;
      _target = null;
      _style = null;
      _error = _preview = _id = null;
      _attempt = null;
      _sent = sent;
    });
    updateKeepAlive();
  }

  Future<void> _cancel() async {
    if (_sending || !canOpenPage(context)) return;
    if (!_revoked && _text.text.trim().isNotEmpty) {
      final discard = await _confirmAction(
        context,
        context.tr('عندك تعديلات مش محفوظة'),
        context.tr('لو تجاهلت التعديلات هتفقد الكلام اللي كتبته.'),
        context.tr('تجاهل التعديلات'),
      );
      if (!mounted || !discard) return;
    }
    _clear();
  }

  void _review(Entry target) {
    if (_choosing || _preview != null || _target != target || !_ready(target)) {
      return;
    }
    final raw = _text.text.trim();
    try {
      final text = screenDemoText(raw);
      if (RegExp(r'ftp\s*:', caseSensitive: false).hasMatch(text)) {
        throw const CommunityError('gh_contact');
      }
      if ((_part || _follow != null) &&
          (text.runes.length < 6 || text.runes.length > 600)) {
        setState(() => _error = context.tr('اكتب ردّك في ٦ لـ٦٠٠ حرف.'));
        return;
      }
      if (text == target.body.trim() ||
          _follow != null &&
              (text == _follow!.source.body.trim() ||
                  _Lens71.values.any(
                    (item) => item.hint(context, _follow!.asking) == text,
                  )) ||
          (_passage != null && text == splitPassages(target.body)[_passage!])) {
        setState(
          () => _error = context.tr(
            'اكتب بطريقتك، من غير ما تنقل الكلام الأصلي.',
          ),
        );
        return;
      }
      _focus.unfocus();
      setState(() {
        _preview = text;
        _error = null;
      });
      _showEditor();
    } on CommunityError catch (e) {
      setState(
        () => _error = e.code == 'gh_invalid'
            ? raw.runes.length > 1200
                  ? context.tr('اختصر النص لحد ١٢٠٠ حرف.')
                  : context.tr('اكتب ردّك الأول.')
            : errorText(e),
      );
    }
  }

  Future<void> _publish(Entry target, String text) async {
    if (_target != target || _preview != text || !_ready(target)) return;
    if (root.intent == PostIntent.listen &&
        _style != null &&
        _style != ReplyStyle.support) {
      return;
    }
    if (_choosing || (_part && _passage == null)) return;
    final attempt = (target.id, text, _style, _passage);
    if (attempt != _attempt) {
      _id = _newId();
      _attempt = attempt;
    }
    setState(() => _sending = true);
    try {
      final sent = await _act(context, ref, 'publish', {
        'id': _id,
        'topic': root.topic,
        'kind': 'reply',
        'parent': root.id,
        if (target.parent != null) 'replyTo': target.id,
        'body': text,
        if (_passage case final index?) 'passage': index,
        if (_style case final style?) 'intent': style.name,
      }, success: context.tr('تم نشر ردّك.'));
      if (mounted && sent) _clear(sent: _id);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = widget.state;
    final c = Theme.of(context).colorScheme;
    final active = !_sending && !state.offline && !state.busy;
    final target = _target;
    if (target == null) {
      final targets = [
        if (_allowed(state, root)) root,
        if (widget.source.turn case final turn?
            when turn.parent == root.id && _allowed(state, turn))
          turn,
      ];
      final sent = state.board!.entries[_sent];
      if (targets.isEmpty && sent == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sent != null &&
                sent.authorId == widget.viewer &&
                sent.parent == root.id &&
                _circleIndex(state.board!).visible(sent.id))
              TextButton.icon(
                key: ValueKey('inline-sent-${root.id}'),
                onPressed: () {
                  final b = ref.read(liveProvider).board;
                  if (b != null &&
                      b.me?.id == widget.viewer &&
                      _circleAnchorMatches(b, sent)) {
                    _thread(context, sent.id, hidden: widget.source.hidden);
                  }
                },
                icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: Text(context.tr('شوف ردّك في النقاش')),
              ),
            if (targets.isNotEmpty)
              Material(
                color: c.surfaceContainerLow,
                borderRadius: BorderRadius.circular(18),
                child: Row(
                  children: [
                    const SizedBox(width: 10),
                    Icon(Icons.edit_outlined, size: 18, color: c.primary),
                    for (final e in targets) ...[
                      if (e != targets.first)
                        SizedBox(
                          height: 18,
                          child: VerticalDivider(
                            width: 1,
                            color: c.outlineVariant,
                          ),
                        ),
                      Expanded(
                        child: TextButton(
                          key: ValueKey('inline-open-${e.id}'),
                          style: TextButton.styleFrom(
                            foregroundColor: c.onSurfaceVariant,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            minimumSize: const Size(44, 46),
                          ),
                          onPressed: active ? () => _open(e) : null,
                          child: Text(
                            e.parent == null
                                ? context.tr('ردّ على الموقف')
                                : context.tr('ردّ على التعليق'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      );
    }

    if (!_allowed(state, target)) _revoked = true;
    if (_revoked) {
      return Row(
        children: [
          Expanded(child: Text(context.tr('المشاركة دي مبقتش متاحة.'))),
          IconButton(
            onPressed: _cancel,
            tooltip: context.tr('إغلاق'),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      );
    }
    final preview = _preview;
    final warning =
        _error ?? _draftNotice67(context, preview ?? _text.text.trim());
    final listening = root.intent == PostIntent.listen;
    final follow = _follow;
    final hint = follow != null
        ? _lens.hint(context, follow.asking)
        : _style?.prompt ??
              (listening || target.parent == null
                  ? root.intent?.replyHint
                  : null) ??
              (_part
                  ? context.tr('إيه اللي وقّفك عند الجملة دي؟')
                  : context.tr('اكتب ردّك بطريقتك'));
    return Container(
      key: _key('inline-editor-${root.id}'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 5, 12, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Color.alphaBlend(c.primary.withValues(alpha: .055), c.surface),
        border: Border.all(color: c.primary.withValues(alpha: .22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  follow != null
                      ? (follow.asking
                            ? context.tr('اسأله عن موقفه')
                            : context.tr('جاوب على السؤال'))
                      : _part
                      ? context.tr('ردّ على جزء')
                      : target.parent == null
                      ? context.tr('ردّ على الموقف')
                      : context.tr('ردّ على التعليق'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.primary,
                  ),
                ),
              ),
              IconButton(
                key: _key('inline-close'),
                onPressed: _sending ? null : _cancel,
                tooltip: context.tr('إلغاء الردّ'),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          if (follow != null)
            _Context71(
              turn: follow,
              hidden: widget.source.hidden,
              viewer: widget.viewer,
            )
          else if (_part)
            _SourceLines70(
              source: target,
              hidden: widget.source.hidden,
              selected: _passage,
              choosing: _choosing,
              preview: preview != null,
              onChange: active ? (index) => _selectLine(target, index) : null,
            )
          else
            Text(
              target.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: contentDirection(target.body, null),
              style: TextStyle(
                fontSize: 15,
                height: 1.5,
                color: c.onSurfaceVariant,
              ),
            ),
          if (!_choosing) ...[
            if (preview == null) ...[
              if (follow != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Wrap(
                    spacing: 5,
                    children: [
                      for (final lens in _Lens71.values)
                        ChoiceChip(
                          key: _key('inline-lens-${lens.name}'),
                          label: Text(lens.label(context)),
                          selected: _lens == lens,
                          showCheckmark: false,
                          onSelected: active
                              ? (_) {
                                  setState(() => _lens = lens);
                                  _focus.requestFocus();
                                }
                              : null,
                        ),
                    ],
                  ),
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final style
                          in listening
                              ? const [ReplyStyle.support]
                              : ReplyStyle.values)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ChoiceChip(
                            key: _key('inline-style-${style.name}'),
                            avatar: ExpressionFace(
                              _styleExpression79(style),
                              size: 28,
                              active: _style == style,
                            ),
                            showCheckmark: false,
                            selected: _style == style,
                            label: Text(style.label),
                            onSelected: active
                                ? (on) {
                                    setState(() => _style = on ? style : null);
                                    _focus.requestFocus();
                                  }
                                : null,
                          ),
                        ),
                    ],
                  ),
                ),
              TextField(
                key: _key('inline-words'),
                controller: _text,
                focusNode: _focus,
                readOnly: _sending,
                minLines: 2,
                maxLines: 5,
                onChanged: (_) => setState(() => _error = null),
                style: const TextStyle(fontSize: 16, height: 1.6),
                decoration: InputDecoration(
                  hintText: hint,
                  hintMaxLines: 3,
                  filled: true,
                  fillColor: c.surface,
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
            ] else ...[
              const SizedBox(height: 12),
              Text(
                follow != null
                    ? (follow.asking
                          ? context.tr('سؤالك')
                          : context.tr('إجابتك'))
                    : _style?.label ?? context.tr('ردّك'),
                style: TextStyle(fontWeight: FontWeight.w700, color: c.primary),
              ),
              const SizedBox(height: 4),
              Text(
                preview,
                key: _key('inline-preview'),
                textDirection: contentDirection(preview, null),
                style: const TextStyle(fontSize: 17, height: 1.65),
              ),
            ],
            if (warning != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  warning,
                  key: _key('inline-warning'),
                  style: TextStyle(color: c.error, height: 1.55),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              follow != null
                  ? context.tr('السؤال والإجابة علنيين، وكل واحد بيظهر بلقبه.')
                  : _part
                  ? context.tr(
                      'الردّ علني بلقبك وهيظهر مع الجملة اللي اخترتها.',
                    )
                  : context.tr('ردّك هيظهر في النقاش بلقبك.'),
              style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              children: [
                if (preview != null)
                  TextButton(
                    key: _key('inline-edit'),
                    onPressed: _sending
                        ? null
                        : () {
                            setState(() => _preview = null);
                            _showEditor();
                          },
                    child: Text(context.tr('تعديل')),
                  ),
                FilledButton(
                  key: _key(
                    preview == null ? 'inline-check' : 'inline-publish',
                  ),
                  onPressed: !active
                      ? null
                      : preview == null
                      ? () => _review(target)
                      : () => _publish(target, preview),
                  child: Text(
                    preview == null
                        ? context.tr('معاينة')
                        : follow?.asking == true
                        ? context.tr('انشر السؤال')
                        : context.tr('نشر الرد'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
