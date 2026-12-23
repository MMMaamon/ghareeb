import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../community/state.dart';
import '../../data/repository.dart';
import '../../discovery/matcher.dart';
import '../../l10n/messages.dart';
import '../../navigation/page_actions.dart';
import '../../translation/local_draft_button.dart';
import '../../translation/reader.dart';
import 'controller.dart';
import 'round.dart';

class PracticeTranscript extends ConsumerStatefulWidget {
  const PracticeTranscript({
    super.key,
    required this.name,
    required this.suggestion,
  });
  final String name;
  final Suggestion suggestion;

  @override
  ConsumerState<PracticeTranscript> createState() => _PracticeTranscriptState();
}

class _PracticeTranscriptState extends ConsumerState<PracticeTranscript> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _report(int index, String body) async {
    final selected = await showPageDialog<PracticeReason>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(tr('تجربة بلاغ عن رسالة')),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '«$body»',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              tr(
                'اختار سبب للرسالة دي بس. البلاغ هيتشال مع الجولة ومش هيوصل لمشرف.',
              ),
              style: TextStyle(height: 1.6),
            ),
            const SizedBox(height: 12),
            for (final reason in PracticeReason.values)
              TextButton(
                key: ValueKey('practice-reason-${reason.name}'),
                style: TextButton.styleFrom(
                  alignment: AlignmentDirectional.centerStart,
                ),
                onPressed: () => closePage(ctx, reason),
                child: Text(reason.label),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => closePage(ctx), child: Text(tr('إلغاء'))),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    ref.read(practiceProvider.notifier).report(index, selected);
  }

  @override
  Widget build(BuildContext context) {
    final round = ref.watch(practiceProvider);
    final repository = ref.watch(repositoryProvider);
    final viewer = ref.watch(communityProvider).value?.me?.id;
    final visitor = context.tr('صاحب الدعوة');
    final match = widget.name;
    String author(Side side) => side == Side.visitor ? visitor : match;

    // A side change creates a fresh round even if the device is handed
    // back immediately. Never reuse an old sheet or draft after that.
    bool isCurrent(WidgetRef scope) =>
        mounted &&
        round.step == StepInChat.chatting &&
        identical(scope.watch(practiceProvider), round) &&
        identical(scope.watch(repositoryProvider), repository) &&
        scope.watch(communityProvider).asData?.value.me?.id == viewer;

    List<ReaderItem> readItems(WidgetRef scope) {
      if (!isCurrent(scope)) return const [];
      return [
        for (final (i, line) in round.lines.indexed)
          ReaderItem(id: '$i', author: author(line.author), text: line.text),
      ];
    }

    final c = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, bounds) {
        final compact = bounds.maxHeight < 285;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: ListView.builder(
                  key: const ValueKey('practice-transcript'),
                  controller: _scroll,
                  reverse: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  itemCount: round.lines.length + 1,
                  itemBuilder: (ctx, offset) {
                    final i = round.lines.length - 1 - offset;
                    if (i < 0) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 18),
                        child: Text(
                          round.lines.isEmpty
                              ? context.tr(
                                  'وافقتوا على الكلام. ممكن تبدأ بسؤال عن «{0}». بدّل الدور عشان تجرّب الرد بنفسك.',
                                  [widget.suggestion.title],
                                )
                              : context.tr('بداية المحادثة التجريبية'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            height: 1.65,
                            color: c.onSurfaceVariant,
                            fontSize: 14,
                          ),
                        ),
                      );
                    }
                    final line = round.lines[i];
                    final mine = round.side == line.author;
                    final foreground = mine ? c.onPrimary : c.onSurface;
                    final translate = TranslationReaderButton(
                      key: ValueKey('translate-practice-$i'),
                      startId: '$i',
                      items: readItems,
                    );
                    final bubble = Container(
                      key: ValueKey('practice-line-$i'),
                      constraints: BoxConstraints(
                        maxWidth: bounds.maxWidth * .8,
                      ),
                      margin: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(
                        color: mine ? c.primary : c.surface,
                        border: mine
                            ? null
                            : Border.all(color: c.outlineVariant),
                        borderRadius: BorderRadiusDirectional.only(
                          topStart: Radius.circular(mine ? 4 : 18),
                          topEnd: Radius.circular(mine ? 18 : 4),
                          bottomEnd: const Radius.circular(18),
                          bottomStart: const Radius.circular(18),
                        ),
                      ),
                      padding: EdgeInsets.fromLTRB(14, 10, 14, mine ? 12 : 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            author(line.author),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: foreground,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            line.text,
                            style: TextStyle(
                              color: foreground,
                              height: 1.6,
                              fontSize: 16,
                            ),
                          ),
                          if (!mine)
                            if (round.canReport(i))
                              TextButton.icon(
                                key: ValueKey('practice-report-$i'),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: () => _report(i, line.text),
                                icon: const Icon(
                                  Icons.outlined_flag_rounded,
                                  size: 17,
                                ),
                                label: Text(context.tr('تجربة الإبلاغ')),
                              )
                            else
                              Semantics(
                                liveRegion: true,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  child: Text(
                                    context.tr('بلاغ تجريبي · {0}', [
                                      round.reports[i]!.label,
                                    ]),
                                    style: TextStyle(
                                      color: c.primary,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    );
                    return Align(
                      alignment: mine
                          ? AlignmentDirectional.centerStart
                          : AlignmentDirectional.centerEnd,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (!mine) translate,
                          Flexible(child: bubble),
                          if (mine) translate,
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: bounds.maxHeight * (compact ? .68 : .5),
              ),
              child: SingleChildScrollView(
                child: _Composer(
                  key: ValueKey((round.side, repository, viewer)),
                  isCurrent: isCurrent,
                  side: round.side,
                  prompt: round.lines.isEmpty && !compact
                      ? context.tr('إيه اللي خلّاك تختار كده في موقف «{0}»؟', [
                          widget.suggestion.title,
                        ])
                      : null,
                  compact: compact,
                  sent: () {
                    if (_scroll.hasClients) _scroll.jumpTo(0);
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Composer extends ConsumerStatefulWidget {
  const _Composer({
    super.key,
    required this.side,
    required this.isCurrent,
    required this.sent,
    required this.compact,
    required this.prompt,
  });
  final Side side;
  final bool Function(WidgetRef) isCurrent;
  final VoidCallback sent;
  final bool compact;
  final String? prompt;
  @override
  ConsumerState<_Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<_Composer> {
  final _input = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _onDraftChanged(String _) {
    if (_error != null) setState(() => _error = null);
  }

  void _send() {
    if (ref.read(practiceProvider).side != widget.side ||
        _input.text.trim().isEmpty) {
      return;
    }
    try {
      ref.read(practiceProvider.notifier).write(_input.text);
      _input.clear();
      setState(() => _error = null);
      widget.sent();
    } on CommunityError catch (e) {
      setState(
        () => _error = e.code == 'gh_limit'
            ? tr('خلصت رسائل الجولة التجريبية.')
            : errorText(e),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        10,
        widget.compact ? 2 : 8,
        10,
        widget.compact ? 2 : 10,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.prompt case final String question)
            ValueListenableBuilder(
              valueListenable: _input,
              builder: (_, value, _) => value.text.isNotEmpty
                  ? const SizedBox.shrink()
                  : TextButton.icon(
                      key: const ValueKey('practice-starter'),
                      icon: const Icon(
                        Icons.lightbulb_outline_rounded,
                        size: 18,
                      ),
                      onPressed: () => _input.value = TextEditingValue(
                        text: question,
                        selection: TextSelection.collapsed(
                          offset: question.length,
                        ),
                      ),
                      label: Text(context.tr('اقترح سؤال أعدّله قبل الإرسال')),
                    ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('practice-text'),
                  controller: _input,
                  minLines: 1,
                  maxLines: widget.compact ? 1 : 3,
                  maxLength: 1200,
                  enableSuggestions: false,
                  autocorrect: false,
                  enableIMEPersonalizedLearning: false,
                  decoration: InputDecoration(
                    hintText: context.tr('رسالة تجريبية'),
                    hintStyle: const TextStyle(fontSize: 14),
                    isDense: widget.compact,
                    counterText: '',
                    helperText: widget.compact
                        ? null
                        : context.tr('الرسائل بتتمسح بالخروج'),
                    helperMaxLines: 2,
                    errorMaxLines: 3,
                    errorText: _error,
                  ),
                  onChanged: _onDraftChanged,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                ),
              ),
              LocalDraftButton(
                id: 'practice',
                controller: _input,
                isCurrent: widget.isCurrent,
                maxLength: 1200,
                onChanged: _onDraftChanged,
              ),
              ValueListenableBuilder(
                valueListenable: _input,
                builder: (_, value, _) => IconButton.filled(
                  key: const ValueKey('practice-send'),
                  tooltip: context.tr('إرسال في المحاكاة'),
                  onPressed: value.text.trim().isEmpty ? null : _send,
                  icon: const Icon(Icons.send_rounded),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
