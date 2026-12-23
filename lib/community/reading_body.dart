import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../l10n/language.dart';
import '../translation/engine.dart';
import '../translation/online.dart';
import '../translation/online_consent.dart';
import '../translation/online_hint.dart';
import '../translation/online_offer.dart';
import '../translation/platform.dart';
import '../translation/reading_language.dart';
import '../translation/text_panel.dart';
import '../translation/translate_button.dart';
import 'inline_translation.dart';
import 'reading_state.dart';
import 'state.dart';

/// Compact references follow the feed language. Full posts and replies also
/// have a local translation, independent of neighbouring cards and settings.
class ReadingBody extends ConsumerWidget {
  const ReadingBody({
    super.key,
    required this.entry,
    required this.builder,
    this.compact = false,
    this.onDark = false,
  });

  final Entry entry;
  final Widget Function(String value, bool expanded) builder;
  final bool compact, onDark;

  String get original => entry.translationSource ?? entry.body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preference = ref.watch(readingLanguageProvider);
    final locale = Localizations.localeOf(context).languageCode;
    final localized = entry.translationSource != null && entry.body != original;
    final target = preference ?? (localized ? AppLanguage.parse(locale) : null);
    Translation? automatic;
    if (target != null) {
      if (entry.translationSource == null) {
        automatic = ref
            .watch(readingEntryProvider((id: entry.id, target: target)))
            .asData
            ?.value;
      } else {
        final text = preference == null
            ? entry.body
            : ref
                  .watch(readingCatalogProvider(target))
                  .asData
                  ?.value
                  .format(original);
        if (text != null) {
          automatic = Translation(
            TranslationStatus.ready,
            source: AppLanguage.arabic,
            text: text,
          );
        }
      }
    }
    if (compact) {
      final text = automatic?.text ?? entry.body;
      return Directionality(
        textDirection: contentDirection(
          text,
          automatic?.text != null ? target : null,
        ),
        child: builder(text, false),
      );
    }
    final reader = ref.watch(
      communityProvider.select((s) => s.asData?.value.me?.id),
    );
    if (reader == null || original.trim().isEmpty) {
      return builder(entry.body, false);
    }
    return InlineReader(
      key: ValueKey((
        ref.watch(repositoryProvider),
        reader,
        entry.id,
        entry.authorId,
        preference,
        locale,
      )),
      discussion: entry,
      id: entry.id,
      original: original,
      builder: builder,
      onDark: onDark,
      allowOnline: true,
      target: target,
      automatic: automatic,
    );
  }
}

/// Only an explicit tap may request an on-device pack. Neither manual text
/// nor a selected language is kept in the board or the user's preferences.
class InlineReader extends ConsumerStatefulWidget {
  const InlineReader({
    required super.key,
    required this.id,
    required this.original,
    required this.builder,
    this.allowOnline = false,
    this.englishExample,
    this.onDark = false,
    this.discussion,
    this.target,
    this.automatic,
  });

  final String id, original;
  final String? englishExample;
  final Widget Function(String value, bool expanded) builder;
  final bool allowOnline, onDark;

  /// Only the classic community has saved reading preferences and a
  /// discussion navigator. Live posts ask for consent on each online request.
  final Entry? discussion;
  final AppLanguage? target;
  final Translation? automatic;

  @override
  ConsumerState<InlineReader> createState() => _InlineReaderState();
}

class _InlineReaderState extends ConsumerState<InlineReader> {
  TranslationEngine? _request;
  OnlineRequest? _online;
  OnlineResult? _error;
  AppLanguage? _selected;
  Translation? _result;
  bool _original = false;
  bool _options = false;
  bool _expanded = false;

  @override
  void didUpdateWidget(InlineReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.original != widget.original ||
        oldWidget.id != widget.id ||
        oldWidget.allowOnline != widget.allowOnline) {
      _reset();
    }
  }

  void _reset() {
    _request?.close();
    _request = null;
    _online?.close();
    _online = null;
    _error = null;
    _selected = null;
    _result = null;
    _original = false;
    _options = false;
    _expanded = false;
  }

  @override
  void dispose() {
    _reset();
    super.dispose();
  }

  Future<void> _translate(
    AppLanguage target, {
    bool automaticTarget = false,
    AppLanguage? from,
  }) async {
    final example = widget.englishExample;
    if (example != null &&
        target == AppLanguage.english &&
        (from == null || from == AppLanguage.arabic)) {
      setState(() {
        _reset();
        _selected = target;
        _expanded = true;
        _result = Translation(
          TranslationStatus.ready,
          source: AppLanguage.arabic,
          text: example,
        );
      });
      return;
    }
    final engine = TranslationEngine(ref.read(translatorFactoryProvider)());
    setState(() {
      _reset();
      _selected = target;
      _request = engine;
    });
    Translation result;
    try {
      result = await engine.run(
        text: widget.original,
        target: target,
        source: from,
        example: widget.discussion?.translationSource != null,
      );
      // A short Latin phrase may have no script hint. If detection later
      // identifies the default as the source, translate on the same tap.
      if (automaticTarget &&
          result.status == TranslationStatus.same &&
          mounted &&
          identical(_request, engine)) {
        target = defaultTarget(context, source: result.source);
        result = await engine.run(
          text: widget.original,
          source: result.source,
          target: target,
        );
      }
    } on DeviceTranslationIssue {
      result = const Translation(TranslationStatus.failed);
    } finally {
      engine.close();
    }
    if (!mounted || !identical(_request, engine)) return;
    if (_needsOnline(result) && ref.read(onlineFactoryProvider) != null) {
      final source = result.source ?? onlineHint(widget.original);
      if (automaticTarget && target == source) {
        target = defaultTarget(context, source: source);
      }
      result = Translation(
        source == target ? TranslationStatus.same : result.status,
        source: source,
      );
      if (source != null &&
          source != target &&
          widget.discussion != null &&
          ref.read(onlineConsentProvider).manual) {
        await _send(source, target, false);
        return;
      }
    }
    setState(() {
      _request = null;
      _selected = target;
      _result = result;
      _expanded = result.text != null;
    });
  }

  bool _needsOnline(Translation? result) =>
      widget.allowOnline &&
      result != null &&
      result.text == null &&
      result.status != TranslationStatus.same &&
      widget.discussion?.translationSource == null;

  // On a small screen the consent button can sit several lines below the
  // post. Keep that post in the viewport when the permission panel closes.
  void _confirm(AppLanguage source, AppLanguage target, bool remember) {
    final scroll = Scrollable.maybeOf(context, axis: Axis.vertical);
    final body = context.findRenderObject();
    if (scroll != null && body != null) {
      unawaited(
        scroll.position.ensureVisible(
          body,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ),
      );
    }
    unawaited(_send(source, target, remember));
  }

  Future<void> _send(
    AppLanguage source,
    AppLanguage target,
    bool remember,
  ) async {
    if (!widget.allowOnline) return;
    final factory = ref.read(onlineFactoryProvider);
    if (factory == null || source == target) return;
    if (remember && widget.discussion != null) {
      ref.read(onlineConsentProvider.notifier).allowManual();
    }
    final request = factory();
    setState(() {
      _reset();
      _selected = target;
      _online = request;
    });
    final result = await request.run(
      text: widget.original,
      source: source,
      target: target,
    );
    if (!mounted || !identical(_online, request)) return;
    setState(() {
      _online = null;
      _expanded = result.text != null;
      _error = _expanded ? null : result;
      _result = Translation(
        _expanded ? TranslationStatus.machine : TranslationStatus.failed,
        source: source,
        text: result.text,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final body = widget;
    final manual = _selected != null;
    final result = manual ? _result : widget.automatic;
    final target = _selected ?? widget.target;
    final translated = result?.text;
    final ready = translated != null && translated != body.original;
    final showTranslation = ready && !_original;
    final fallback = _original || manual
        ? body.original
        : widget.automatic?.text ?? body.discussion?.body ?? body.original;
    final text = showTranslation ? translated : fallback;
    final waiting = _request != null || _online != null;
    final offer =
        manual &&
        _needsOnline(result) &&
        !waiting &&
        ref.watch(onlineFactoryProvider) != null;
    final mode = switch (result?.status) {
      _ when waiting => InlineMode.waiting,
      _ when offer => InlineMode.offer,
      TranslationStatus.machine when showTranslation => InlineMode.machine,
      _ when showTranslation => InlineMode.translated,
      _ when ready || !manual => InlineMode.original,
      TranslationStatus.same => InlineMode.same,
      _ => InlineMode.unavailable,
    };

    void toggle() {
      if (waiting) {
        setState(_reset);
      } else if (ready) {
        setState(() {
          _options = false;
          _original = !_original;
          _expanded = true;
        });
      } else {
        final source = result?.source ?? scriptHint(body.original);
        final preferred = target != null && target != source
            ? target
            : defaultTarget(context, source: source);
        _translate(
          preferred,
          automaticTarget: !manual,
          from: manual && widget.discussion == null ? result?.source : null,
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Directionality(
          textDirection: contentDirection(
            text,
            showTranslation ? target : null,
          ),
          child: body.builder(text, _expanded),
        ),
        InlineTranslation(
          id: body.id,
          entry: body.discussion,
          chooseSource: body.discussion == null && target != null && !offer
              ? (source) {
                  if (!mounted) return;
                  final into = source == target
                      ? defaultTarget(context, source: source)
                      : target;
                  _translate(
                    into,
                    from: source,
                    automaticTarget: source == null,
                  );
                }
              : null,
          onDark: body.onDark,
          mode: mode,
          source: result?.source,
          target: ready || manual ? target : null,
          options: _options,
          toggle: toggle,
          toggleOptions: () => setState(() => _options = !_options),
          select: (next) => _translate(
            next,
            from: body.discussion == null ? result?.source : null,
          ),
          dismiss: () => setState(_reset),
        ),
        if (offer && target != null && !_options)
          OnlineOffer(
            source: result?.source,
            target: target,
            error: _error,
            allowSession:
                widget.discussion != null &&
                !ref.watch(
                  onlineConsentProvider.select((state) => state.manual),
                ),
            submit: (source, session) => _confirm(source, target, session),
            dismiss: () => setState(_reset),
          ),
      ],
    );
  }
}
