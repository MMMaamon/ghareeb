import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/post_intent.dart';
import '../data/repository.dart';
import '../data/text_policy.dart';
import '../identity/avatar.dart';
import '../identity/character_scene.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../privacy/session_mode.dart';
import '../styles/brand.dart';
import '../topics/topics.dart';
import '../translation/text_panel.dart';
import '../translation/translate_button.dart';
import '../widgets/common/character_counter.dart';
import '../widgets/common/choice_pair.dart';
import '../widgets/common/inline_status.dart';
import 'draft_controls.dart';
import 'drafts.dart';
import 'intent_picker.dart';
import 'post_artwork.dart';
import 'state.dart';

part 'compose_controls.dart';
part 'compose_preview.dart';
part 'reply_context.dart';
part 'story_composer.dart';

String replyConfirmation(ProviderContainer scope) {
  if (scope.read(temporarySessionProvider)) {
    return tr('اتضاف ردّك في الجلسة المؤقتة.');
  }
  return scope.read(repositoryProvider).demo
      ? tr('اتضاف ردّك للنقاش على جهازك.')
      : tr('تم نشر ردّك.');
}

/// [anonymousContext] hides speaker labels while reading a demo reply.
/// The published response still belongs to the current member.
Future<bool> compose(
  BuildContext context, {
  String? topic,
  Entry? parent,
  String? replyTo,
  String kind = 'ask',
  bool anonymousContext = false,
}) async {
  // A second activation can arrive before the first dialog has painted.
  if (!context.mounted || (parent == null && replyTo != null)) return false;
  final scope = ProviderScope.containerOf(context, listen: false);
  final board = scope.read(communityProvider).asData?.value;
  final owner = board?.me?.id;
  if (board == null || owner == null) return false;
  final repository = scope.read(repositoryProvider);
  // Never fall back to a labelled editor from a hidden-identity surface.
  if (anonymousContext &&
      (!repository.demo || parent == null || replyTo == null)) {
    return false;
  }
  final source = board.entries[replyTo ?? parent?.id];
  if (parent != null &&
      (source == null ||
          board.entries[parent.id]?.authorId != parent.authorId ||
          source.parent != (replyTo == null ? null : parent.id))) {
    return false;
  }
  final editor = _Editor(
    owner: owner,
    repository: repository,
    anonymousContext: anonymousContext,
    topic: parent?.topic ?? topic ?? 'work',
    parent: parent?.id,
    threadAuthor: parent?.authorId,
    replyTo: replyTo,
    sourceAuthor: source?.authorId,
    kind: parent == null ? kind : 'reply',
  );
  return await showPageDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => editor,
      ) ??
      false;
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({
    required this.owner,
    required this.anonymousContext,
    required this.repository,
    required this.topic,
    required this.parent,
    required this.replyTo,
    required this.sourceAuthor,
    required this.threadAuthor,
    required this.kind,
  });

  // Keep IDs only. Resolve the quote from the live, visible board.
  final CommunityRepository repository;
  final bool anonymousContext;
  final String owner, topic, kind;
  final String? parent, replyTo, sourceAuthor, threadAuthor;

  Entry? source(Community board) {
    if (anonymousContext && !repository.demo) return null;
    final item = board.entries[replyTo ?? parent];
    final thread = board.entries[parent];
    if (thread == null ||
        thread.parent != null ||
        thread.authorId != threadAuthor ||
        item == null ||
        item.authorId != sourceAuthor ||
        item.parent != (replyTo == null ? null : parent)) {
      return null;
    }
    return item;
  }

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late String topic, kind;
  late Draft? saved;
  PostIntent? intent, savedIntent;
  final content = TextEditingController();
  final editorFocus = FocusNode(debugLabel: 'Post editor');
  final bodyFocus = FocusNode(debugLabel: 'Post body');
  bool busy = false;
  bool revoked = false;
  bool sourceRevoked = false;
  bool showContext = false;
  bool writingStory = false;

  bool illustrated = false, savedIllustrated = false, previewing = false;
  String? error;
  ({TextEditingValue original, String translated})? _undo;

  Entry? _source(Community board) =>
      sourceRevoked ? null : widget.source(board);

  bool get sameSession =>
      !revoked &&
      identical(ref.read(repositoryProvider), widget.repository) &&
      ref.read(communityProvider).value?.me?.id == widget.owner;

  bool get current => mounted && !busy && canOpenPage(context) && sameSession;
  bool get canAct => !writingStory && current;

  void startStory() {
    if (!canAct ||
        previewing ||
        parent != null ||
        !widget.repository.demo ||
        kind != 'story') {
      return;
    }
    editorFocus.requestFocus();
    setState(() => writingStory = true);
  }

  void finishStory(String? text) {
    if (!writingStory || !current) return;
    setState(() {
      writingStory = false;
      if (text == null) return;
      error = null;
      _undo = null;
      content.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  String? get parent => widget.parent;
  Draft get draft => (body: content.text, topic: topic, kind: kind);
  bool get dirty => saved == null
      ? content.text.trim().isNotEmpty
      : saved != draft ||
            savedIntent != intent ||
            savedIllustrated != illustrated;
  bool get directed => widget.replyTo != null;
  bool get canSave =>
      !directed &&
      !sourceRevoked &&
      content.text.trim().isNotEmpty &&
      content.text.runes.length <= 1200;

  @override
  void initState() {
    super.initState();
    if (!sameSession) {
      revoked = true;
      return;
    }
    // Never apply the thread draft to a different person's reply.
    saved = directed ? null : ref.read(draftsProvider)[parent];
    if (saved != null &&
        parent == null &&
        ref.read(communityProvider).requireValue.postIntents) {
      intent = savedIntent = ref.read(draftsProvider.notifier).rootIntent;
    }
    if (saved != null && parent == null && ref.read(repositoryProvider).demo) {
      illustrated = savedIllustrated = ref
          .read(draftsProvider.notifier)
          .rootIllustrated;
    }
    topic = parent == null ? saved?.topic ?? widget.topic : widget.topic;
    kind = saved?.kind ?? widget.kind;
    content.text = saved?.body ?? '';
  }

  @override
  void dispose() {
    bodyFocus.dispose();
    editorFocus.dispose();
    content.dispose();
    super.dispose();
  }

  void togglePreview() {
    if (!canAct || (!previewing && !canSave)) return;
    editorFocus.requestFocus();
    setState(() => previewing = !previewing);
  }

  bool _canTranslate(Community? board) =>
      mounted &&
      !revoked &&
      !busy &&
      !previewing &&
      board != null &&
      board.me?.id == widget.owner &&
      (parent == null || _source(board) != null);

  Future<void> _translate() async {
    if (!canAct || !_canTranslate(ref.read(communityProvider).asData?.value)) {
      return;
    }
    final original = content.value;
    if (original.text.trim().isEmpty || original.text.runes.length > 1200) {
      return;
    }
    final translated = await translateDraft(
      context,
      original.text,
      isCurrent: (scope) =>
          identical(scope.watch(repositoryProvider), widget.repository) &&
          _canTranslate(scope.watch(communityProvider).asData?.value),
    );
    if (!canAct ||
        !_canTranslate(ref.read(communityProvider).asData?.value) ||
        content.text != original.text ||
        translated == null ||
        translated.trim().isEmpty ||
        translated == original.text) {
      return;
    }
    if (translated.runes.length > 1200) {
      setState(() => error = tr('اختصر النص لحد ١٢٠٠ حرف.'));
      return;
    }
    setState(() {
      error = null;
      _undo = (
        original: original.copyWith(composing: TextRange.empty),
        translated: translated,
      );
      content.value = TextEditingValue(
        text: translated,
        selection: TextSelection.collapsed(offset: translated.length),
      );
    });
  }

  void _restoreText() {
    final undo = _undo;
    if (!canAct ||
        previewing ||
        undo == null ||
        content.text != undo.translated) {
      return;
    }
    setState(() {
      content.value = undo.original;
      _undo = null;
      error = null;
    });
  }

  Future<void> close() async {
    if (!canAct) return;
    if (previewing) {
      togglePreview();
      return;
    }
    if (!dirty) {
      closePage<bool>(context);
      return;
    }
    final choice = await confirmDraftExit(
      context,
      saved: saved != null,
      canSave: canSave,
      temporary: ref.read(temporarySessionProvider),
    );
    if (!mounted || !canAct) return;
    if (choice == DraftChoice.discard) closePage<bool>(context);
    if (choice == DraftChoice.save) await saveDraft();
  }

  Future<void> saveDraft() async {
    if (!canAct || !dirty || !canSave) return;
    setState(() => busy = true);
    try {
      await ref
          .read(draftsProvider.notifier)
          .save(parent, draft, intent: intent, illustrated: illustrated);
      if (!mounted || !sameSession) return;
      notice(
        context,
        ref.read(temporarySessionProvider)
            ? tr('اتحفظت المسودة لحد نهاية الجلسة.')
            : tr('اتحفظت المسودة على الجهاز ده.'),
      );
      finishPage<bool>(context);
    } catch (e) {
      failed(e);
    }
  }

  Future<void> deleteDraft() async {
    if (!canAct || !await confirmDraftDelete(context) || !canAct) return;
    setState(() => busy = true);
    try {
      await ref.read(draftsProvider.notifier).remove(parent);
      if (!mounted || !sameSession) return;
      content.clear();
      setState(() {
        _undo = null;
        busy = false;
        saved = null;
        intent = savedIntent = null;
        illustrated = savedIllustrated = false;
        topic = widget.topic;
        kind = widget.kind;
        error = null;
      });
    } catch (e) {
      failed(e);
    }
  }

  void failed(Object cause) {
    if (!mounted) return;
    if (!sameSession) {
      finishPage<bool>(context);
      return;
    }
    setState(() {
      busy = false;
      error = errorText(cause);
    });
  }

  Future<void> publish() async {
    if (!canAct) return;
    final board = ref.read(communityProvider).asData?.value;
    if (board == null || (parent != null && _source(board) == null)) {
      return;
    }
    final body = content.text.trim();
    if (body.isEmpty) {
      setState(
        () => error = parent == null
            ? tr('اكتب مشاركتك الأول.')
            : tr('اكتب ردّك الأول.'),
      );
      bodyFocus.requestFocus();
      return;
    }
    if (body.runes.length > 1200) {
      setState(() => error = tr('اختصر النص لحد ١٢٠٠ حرف.'));
      bodyFocus.requestFocus();
      return;
    }
    // Resolve the writer before publishing. A successful mutation can still
    // leave the board in an error state when the subsequent reload fails.
    final drafts = directed ? null : ref.read(draftsProvider.notifier);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(communityProvider.notifier)
          .publish(
            topic,
            kind,
            body,
            parent: parent,
            replyTo: widget.replyTo,
            intent: intent,
            illustrated: illustrated,
          );
    } catch (e) {
      failed(e);
      return;
    }
    if (!mounted) return;
    if (drafts != null &&
        identical(ref.read(draftsProvider.notifier), drafts)) {
      try {
        await drafts.remove(parent);
      } catch (_) {
        if (!mounted) return;
        if (sameSession) await _warnAboutRemainingDraft(context);
      }
    }
    if (mounted) finishPage<bool>(context, sameSession);
  }

  @override
  Widget build(BuildContext context) {
    // Revoke even if the old account is restored before the next frame.
    ref.listen(communityProvider, (_, next) {
      if (next.value?.me?.id != widget.owner) revoked = true;
      // Do not revive an open quote if a block and unblock are coalesced.
      final board = next.asData?.value;
      if (parent != null && board != null && widget.source(board) == null) {
        sourceRevoked = true;
      }
    });
    ref.listen(repositoryProvider, (_, next) {
      if (!identical(next, widget.repository)) revoked = true;
    });
    final board = ref.watch(communityProvider).value;
    final me = board?.me;
    final repository = ref.watch(repositoryProvider);
    if (revoked ||
        board == null ||
        me == null ||
        me.id != widget.owner ||
        !identical(repository, widget.repository)) {
      revoked = true;
      return _EditorBack(
        focus: editorFocus,
        onClose: () => closePage<bool>(context),
        child: AlertDialog(
          scrollable: true,
          content: Text(
            context.tr('الجلسة اتغيّرت. افتح المحرّر من شخصيتك الحالية.'),
          ),
          actions: [
            TextButton(
              onPressed: () => closePage<bool>(context),
              child: Text(context.tr('إغلاق')),
            ),
          ],
        ),
      );
    }
    // Keep the private prompts on this route, under the editor's session
    // guard. Leaving the helper disposes its fields, even after revocation.
    if (writingStory) {
      return _StoryComposer(existing: content.text, finish: finishStory);
    }
    final c = Theme.of(context).colorScheme;
    final reply = widget.parent != null;
    final compact = MediaQuery.sizeOf(context).width < 520;
    final inset = compact ? 16.0 : 24.0;
    final length = content.text.runes.length;
    final source = _source(board);
    final available = !reply || source != null;
    final canTranslate =
        available && !busy && length <= 1200 && content.text.trim().isNotEmpty;
    final temporary = ref.watch(temporarySessionProvider);
    // Only the original post states a preference. Never attribute it
    // to a different person whose comment is the actual reply target.
    final replyIntent = source?.intent;
    final offerArtwork = !reply && repository.demo;
    final offerIntent = !reply && board.postIntents;
    final stackControls =
        compact && MediaQuery.textScalerOf(context).scale(14) > 17;
    final communityMenu = _TopicMenu(
      topic: topic,
      enabled: !busy,
      onChanged: (next) => setState(() => topic = next),
    );
    final intentMenu = IntentPicker(
      selected: intent,
      onChanged: busy ? null : (next) => setState(() => intent = next),
    );
    final counter = CharacterCounter(length, 1200);

    return _EditorBack(
      focus: editorFocus,
      onClose: close,
      child: Dialog(
        key: widget.anonymousContext
            ? const ValueKey('anonymous-reply-editor')
            : null,
        insetPadding: EdgeInsets.all(compact ? 8 : 24),
        constraints: const BoxConstraints(maxWidth: 560),
        clipBehavior: Clip.antiAlias,
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        child: SingleChildScrollView(
          key: ValueKey(previewing),
          padding: EdgeInsets.fromLTRB(inset, 10, inset, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        previewing
                            ? context.tr('معاينة المنشور')
                            : directed
                            ? context.tr('ردّ على تعليق')
                            : reply
                            ? context.tr('ردّ على النقاش')
                            : context.tr('مشاركة جديدة'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (!previewing)
                    if (_undo != null)
                      IconButton(
                        key: const ValueKey('translation-undo'),
                        tooltip: context.tr('استرجاع النص السابق'),
                        onPressed: busy ? null : _restoreText,
                        icon: const Icon(Icons.undo_rounded),
                        color: c.primary,
                      )
                    else
                      IconButton(
                        key: const ValueKey('translate-draft'),
                        tooltip: context.tr('ترجمة المسودة'),
                        onPressed: canTranslate ? _translate : null,
                        icon: const Icon(Icons.translate_rounded, size: 21),
                        color: c.primary,
                      ),
                  if (saved != null && !previewing)
                    IconButton(
                      tooltip: context.tr('حذف المسودة'),
                      onPressed: busy ? null : deleteDraft,
                      icon: const Icon(Icons.delete_outline_rounded),
                      color: c.error,
                    ),
                  if (previewing)
                    TextButton.icon(
                      key: const ValueKey('compose-edit'),
                      onPressed: busy ? null : togglePreview,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(context.tr('تعديل')),
                    )
                  else
                    IconButton(
                      tooltip: context.tr('إغلاق'),
                      onPressed: busy ? null : close,
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 12),
              if (previewing)
                _PostPreview(
                  key: const ValueKey('post-preview'),
                  author: me,
                  kind: kind,
                  topic: topic,
                  intent: intent,
                  text: content.text.trim(),
                  illustrated: offerArtwork && illustrated,
                )
              else ...[
                if (widget.anonymousContext) ...[
                  if (available)
                    Text(
                      context.tr('ردّك هيظهر في النقاش بلقبك.'),
                      key: const ValueKey('anonymous-reply-notice'),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: c.primary,
                        height: 1.6,
                      ),
                    ),
                ] else
                  Row(
                    children: [
                      PersonaAvatar(index: me.avatar, size: 34),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              me.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (saved != null)
                              Text(
                                dirty
                                    ? context.tr('تعديلات غير محفوظة')
                                    : temporary
                                    ? context.tr('مسودة مؤقتة')
                                    : context.tr('مسودة على الجهاز'),
                                style: TextStyle(
                                  color: c.primary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            if (!reply && stackControls) communityMenu,
                          ],
                        ),
                      ),
                      if (!reply && !stackControls)
                        Flexible(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: communityMenu,
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 10),
                if (!reply)
                  ChoicePair<String>(
                    selected: kind,
                    first: ('ask', context.tr('اسأل سؤال')),
                    second: ('story', context.tr('احكي تجربة')),
                    onChanged: (v) {
                      if (!busy) setState(() => kind = v);
                    },
                  )
                else ...[
                  if (source != null)
                    _ReplyContext(
                      source: source,
                      author: widget.anonymousContext
                          ? null
                          : board.members[source.authorId]!.name,
                      thread: directed ? board.entries[parent] : null,
                      expanded: showContext,
                      toggle: busy
                          ? null
                          : () {
                              if (!canAct || sourceRevoked) return;
                              setState(() => showContext = !showContext);
                            },
                    )
                  else
                    InlineStatus(
                      context.tr('المشاركة لم تعد متاحة.'),
                      error: true,
                    ),
                ],
                if (!reply && repository.demo && kind == 'story')
                  TextButton.icon(
                    key: const ValueKey('story-open'),
                    onPressed: busy ? null : startStory,
                    icon: const SizedBox(
                      width: 54,
                      height: 34,
                      child: CharacterScene.listen(),
                    ),
                    label: Text(context.tr('احكي موقف عشته')),
                  ),
                if (offerIntent) ...[const SizedBox(height: 8), intentMenu],
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('post-body'),
                  focusNode: bodyFocus,
                  controller: content,
                  textDirection: content.text.isEmpty
                      ? null
                      : contentDirection(content.text, null),
                  onChanged: (_) => setState(() {
                    _undo = null;
                    error = null;
                  }),
                  enabled: !busy,
                  minLines: 3,
                  maxLines: 7,
                  maxLength: 1200,
                  style: const TextStyle(fontSize: 17, height: 1.65),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: c.surfaceContainerLow,
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: c.primary, width: 1.6),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 14,
                    ),
                    counterText: '',
                    errorText: length > 1200
                        ? context.tr('اختصر النص لحد ١٢٠٠ حرف.')
                        : null,
                    errorMaxLines: 2,
                    hintText: reply
                        ? replyIntent?.replyHint ??
                              (directed
                                  ? context.tr('اكتب ردّك بلطف')
                                  : context.tr('شارك ردًّا يساعد صاحب الكلام…'))
                        : kind == 'ask'
                        ? context.tr('إيه السؤال اللي شاغلك؟')
                        : context.tr('إيه اللي حصل واتعلمت منه؟'),
                    hintMaxLines: 3,
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: counter,
                ),
                if (source != null &&
                    showContext &&
                    content.text.trim().isNotEmpty)
                  _ReplyCheck(intent: replyIntent),
                if (!reply)
                  _PostToolbar(
                    enablePreview: !busy && canSave,
                    preview: togglePreview,
                    illustrated: illustrated,
                    showArtwork: offerArtwork,
                    onChanged: (next) {
                      if (!busy) setState(() => illustrated = next);
                    },
                  ),
              ],
              const Divider(),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.shield_outlined,
                      color: c.primary,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.anonymousContext
                          ? context.tr('الردّ الموجّه مش بيتحفظ كمسودة.')
                          : directed
                          ? context.tr(
                              'ردّك هيظهر لكل اللي في النقاش. الردّ الموجّه مش بيتحفظ كمسودة.',
                            )
                          : temporary
                          ? context.tr(
                              'بلاش أسماء حقيقية أو بيانات تواصل. المسودات هتتمسح مع نهاية الجلسة.',
                            )
                          : context.tr(
                              'بلاش أسماء حقيقية أو بيانات تواصل. احفظ المسودات على جهازك الشخصي بس.',
                            ),
                      style: TextStyle(
                        fontSize: 13,
                        color: c.onSurfaceVariant,
                        height: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                InlineStatus(error!, error: true),
              ],
              const SizedBox(height: 12),
              _EditorActions(
                onPublish: busy || !available ? null : publish,
                showDraft: !directed,
                onSave: !busy && dirty && canSave ? saveDraft : null,
                saved: saved != null,
                publishLabel: busy
                    ? context.tr('لحظة…')
                    : reply
                    ? context.tr('نشر الرد')
                    : kind == 'ask'
                    ? context.tr('نشر السؤال')
                    : context.tr('نشر الحكاية'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
