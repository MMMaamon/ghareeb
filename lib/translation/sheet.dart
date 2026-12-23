import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/language.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../privacy/session_mode.dart';
import 'draft_action.dart';
import 'engine.dart';
import 'feedback.dart';
import 'online.dart';
import 'online_hint.dart';
import 'online_offer.dart';
import 'pair_selector.dart';
import 'phrase_picker.dart';
import 'platform.dart';
import 'text_panel.dart';
import 'translation_input.dart';

/// Ephemeral per-route state. The app-wide language preference is read only.
/// Nothing typed, selected or translated is put into the member or draft store.
class TranslationSheet extends ConsumerStatefulWidget {
  const TranslationSheet({
    super.key,
    required this.content,
    required this.example,
    required this.initialTarget,
    required this.localOnly,
    this.draft = false,
    this.conversation = false,
    this.initialSource,
    this.maxLength = 1200,
    this.navigation,
    this.onTargetChanged,
    this.targetAction,
  }) : assert(!draft || localOnly && content != null);
  final String? content;
  final bool example, localOnly, draft, conversation;
  final AppLanguage? initialSource;
  final int maxLength;
  final Widget? navigation;
  final ValueChanged<AppLanguage>? onTargetChanged;
  final Widget Function(AppLanguage)? targetAction;
  final AppLanguage initialTarget;

  @override
  ConsumerState<TranslationSheet> createState() => _TranslationSheetState();
}

class _TranslationSheetState extends ConsumerState<TranslationSheet> {
  final _draft = TextEditingController();
  late AppLanguage _target = widget.initialTarget;
  late AppLanguage? _source = widget.example
      ? AppLanguage.arabic
      : widget.initialSource;
  TranslationEngine? _request;
  OnlineRequest? _online;
  OnlineResult? _remoteResult;
  Translation? _result;
  bool _showOriginal = false;
  String get _text => widget.content ?? _draft.text;
  bool get _editor => widget.content == null;
  bool get _waiting => _request != null || _online != null;
  bool get _private => widget.localOnly || widget.draft || widget.conversation;
  AppLanguage? get _identified => _source ?? _result?.source;

  @override
  void initState() {
    super.initState();
    if (!_editor) unawaited(_translate());
  }

  @override
  void dispose() {
    _request?.close();
    _online?.close();
    _draft.dispose();
    super.dispose();
  }

  void _reset() {
    _request?.close();
    _request = null;
    _online?.close();
    _online = null;
    _remoteResult = null;
    _result = null;
    _showOriginal = false;
  }

  // This is reached only through the one-time consent button. Changing the
  // language, navigating to a reply or editing the text always starts locally.
  Future<void> _translateOnline(AppLanguage source) async {
    if (_private ||
        ref.read(temporarySessionProvider) ||
        _waiting ||
        _result == null ||
        _result!.text != null ||
        source == _target) {
      return;
    }
    final request = ref.read(onlineFactoryProvider)?.call();
    if (request == null) return;
    setState(() {
      _online = request;
      _remoteResult = null;
    });
    try {
      final answer = await request.run(
        text: _text,
        source: source,
        target: _target,
      );
      if (!mounted || !identical(request, _online)) return;
      setState(() {
        _online = null;
        _remoteResult = answer;
        if (_source != null) _source = source;
        _showOriginal = answer.text == null;
        _result = Translation(
          answer.text == null
              ? TranslationStatus.failed
              : TranslationStatus.machine,
          source: source,
          text: answer.text,
        );
      });
    } finally {
      request.close();
    }
  }

  Future<void> _translate() async {
    if (_text.trim().isEmpty) return;
    final engine = TranslationEngine(ref.read(translatorFactoryProvider)());
    setState(() {
      _reset();
      _request = engine;
    });
    try {
      final next = await engine.run(
        text: _text,
        source: _source,
        target: _target,
        example: widget.example,
      );
      if (!mounted || !identical(engine, _request)) return;
      setState(() {
        _result = next;
        _request = null;
        _showOriginal = next.text == null;
      });
    } on DeviceTranslationIssue {
      if (mounted && identical(engine, _request)) setState(_reset);
    } finally {
      engine.close();
    }
  }

  void _change({AppLanguage? source, AppLanguage? target}) {
    final rerun = !_editor || _result != null || _waiting;
    setState(() {
      _reset();
      if (target == null) {
        _source = source;
      } else {
        _target = target;
      }
    });
    if (target != null) widget.onTargetChanged?.call(target);
    if (rerun) unawaited(_translate());
  }

  Future<void> _pick() async {
    final selected = await pickPhrase(
      context,
      source:
          _source ??
          AppLanguage.parse(Localizations.localeOf(context).languageCode) ??
          AppLanguage.arabic,
      target: _target,
    );
    if (!mounted ||
        selected == null ||
        _text.isNotEmpty ||
        !canOpenPage(context)) {
      return;
    }
    setState(() {
      _reset();
      _draft.value = TextEditingValue(
        text: selected.text,
        selection: TextSelection.collapsed(offset: selected.text.length),
      );
      _source = selected.source;
      _target = selected.target;
    });
    await _translate();
  }

  void _swap() {
    final output = _result?.text;
    final original = _identified;
    if (!_editor ||
        output == null ||
        original == null ||
        output.characters.length > 1200) {
      return;
    }
    setState(() {
      _reset();
      _draft.value = TextEditingValue(
        text: output,
        selection: TextSelection.collapsed(offset: output.length),
      );
      _source = _target;
      _target = original;
    });
    unawaited(_translate());
  }

  String _title(BuildContext context) {
    if (_editor) return context.tr('ترجمة نص');
    if (widget.draft) return context.tr('ترجمة المسودة');
    if (widget.conversation) return context.tr('ترجمة المحادثة');
    if (widget.navigation != null) return context.tr('ترجمة النقاش');
    return context.tr('ترجمة المحتوى');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final result = _result;
    final output = result?.text;
    final waiting = _waiting;
    final localOnly = _private || ref.watch(temporarySessionProvider);
    final offerOnline =
        !localOnly &&
        !waiting &&
        result != null &&
        output == null &&
        result.status != TranslationStatus.same &&
        ref.watch(onlineFactoryProvider) != null;
    final detail = theme.textTheme.bodySmall?.copyWith(
      color: c.onSurfaceVariant,
      height: 1.55,
      fontSize: 13,
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .92,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 10, 8),
                child: Row(
                  children: [
                    Icon(Icons.translate_rounded, color: c.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _title(context),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('translation-close'),
                      tooltip: context.tr('إغلاق الترجمة'),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => closePage(context),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    18,
                    4,
                    18,
                    widget.navigation == null ? 22 : 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TranslationPairSelector(
                        source: _identified,
                        target: _target,
                        fixed: widget.example,
                        onSource: (value) => _change(source: value),
                        onTarget: (value) => _change(target: value),
                        onSwap:
                            _editor &&
                                output != null &&
                                _identified != null &&
                                output.characters.length <= 1200
                            ? _swap
                            : null,
                      ),
                      const SizedBox(height: 16),
                      if (_editor) ...[
                        TranslationInput(
                          controller: _draft,
                          source: _source,
                          target: _target,
                          showSubmit: !waiting && result == null,
                          onEdit: () => setState(() {
                            _reset();
                            if (_text.isEmpty) _source = null;
                          }),
                          onSubmit: _translate,
                        ),
                        if (_text.isEmpty)
                          TextButton.icon(
                            key: const ValueKey('phrases-open'),
                            onPressed: _pick,
                            icon: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 20,
                            ),
                            label: Text(context.tr('عبارات جاهزة')),
                          ),
                        const SizedBox(height: 10),
                      ],
                      if (waiting) ...[
                        LinearProgressIndicator(
                          semanticsLabel: context.tr('جارٍ الترجمة…'),
                        ),
                        const SizedBox(height: 12),
                        if (_request != null)
                          Text(
                            context.tr(
                              'قد يحتاج المتصفح إلى تنزيل حزمة اللغة أول مرة.',
                            ),
                            style: detail,
                          ),
                        TextButton(
                          onPressed: () => setState(_reset),
                          child: Text(context.tr('إيقاف الترجمة')),
                        ),
                      ],
                      if (output != null) ...[
                        Semantics(
                          liveRegion: true,
                          child: TextPanel(
                            text: output,
                            language: _target,
                            output: true,
                            title: _remoteResult != null
                                ? context.tr('ترجمة عبر MyMemory')
                                : result!.status == TranslationStatus.machine
                                ? context.tr('ترجمة على الجهاز')
                                : widget.example
                                ? context.tr('ترجمة جاهزة')
                                : context.tr('ترجمة محلية'),
                          ),
                        ),
                        if (widget.draft)
                          ApplyTranslation(
                            value: output,
                            maxLength: widget.maxLength,
                            message: widget.conversation,
                          ),
                        if (!_editor)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              key: const ValueKey('translation-toggle'),
                              icon: Icon(
                                _showOriginal
                                    ? Icons.expand_less_rounded
                                    : Icons.expand_more_rounded,
                              ),
                              onPressed: () => setState(
                                () => _showOriginal = !_showOriginal,
                              ),
                              label: Text(
                                _showOriginal
                                    ? context.tr('إخفاء الأصل')
                                    : context.tr('عرض الأصل'),
                              ),
                            ),
                          ),
                      ],
                      if (widget.targetAction case final action?
                          when output != null ||
                              result?.status == TranslationStatus.same)
                        action(_target),
                      if (!_editor && (_showOriginal || output == null)) ...[
                        TextPanel(
                          text: _text,
                          language: _identified,
                          title: context.tr('النص الأصلي'),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (offerOnline)
                        OnlineOffer(
                          source: _identified ?? onlineHint(_text),
                          target: _target,
                          submit: (source, _) => _translateOnline(source),
                          dismiss: () => setState(_reset),
                          error: _remoteResult,
                          allowSession: false,
                        )
                      else if (!waiting && result != null && output == null)
                        TranslationFeedback(
                          result: result,
                          text: _text,
                          target: _target,
                          localOnly: localOnly,
                          retry: _translate,
                        ),
                      if (!waiting && !_editor && result == null)
                        FilledButton(
                          onPressed: _translate,
                          child: Text(context.tr('إعادة المحاولة')),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        result?.status == TranslationStatus.machine
                            ? context.tr(
                                'الترجمة الآلية ممكن تخطئ. راجع الأصل لو المعنى مش واضح.',
                              )
                            : widget.draft
                            ? context.tr('ترجمة المسودات على الجهاز فقط.')
                            : context.tr(
                                'الترجمة بتظهر لك وحدك ومش بتغيّر النص الأصلي.',
                              ),
                        style: detail,
                      ),
                    ],
                  ),
                ),
              ),
              // Anchor the controls to the sheet edge. Neither long messages
              // nor showing the original should move the next tap target.
              if (widget.navigation case final navigation?) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  child: navigation,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
