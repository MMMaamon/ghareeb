import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../widgets/common/character_counter.dart';
import '../widgets/common/inline_status.dart';
import 'scenario.dart';
import 'scenario_audience.dart';
import 'scenario_results.dart' show AnswerSummary;

// Ephemeral drafts are scoped to this repository and member. They survive
// closing the dialog, navigating the feed and a change of calendar day. They
// are never sent to storage or used as a submitted choice.
typedef ScenarioDraft = ({ScenarioDay day, String? option, String note});

final scenarioDraftProvider =
    NotifierProvider<ScenarioDraftController, ScenarioDraft?>(
      ScenarioDraftController.new,
    );

class ScenarioDraftController extends Notifier<ScenarioDraft?> {
  @override
  ScenarioDraft? build() {
    ref.watch(repositoryProvider);
    ref.watch(communityProvider.select((v) => v.value?.me?.id));
    return null;
  }

  void edit(ScenarioDay day, String? option, String note) {
    state = option == null && note.trim().isEmpty
        ? null
        : (day: day, option: option, note: note);
  }

  void clear() => state = null;
}

final scenarioSkipProvider = NotifierProvider<ScenarioSkipController, String?>(
  ScenarioSkipController.new,
);

class ScenarioSkipController extends Notifier<String?> {
  @override
  String? build() {
    ref.watch(repositoryProvider);
    ref.watch(communityProvider.select((v) => v.value?.me?.id));
    return null;
  }

  void setSkipped(String? dayId) => state = dayId;
}

Future<bool?> showScenarioEditor(BuildContext context, ScenarioDay day) async {
  final scope = ProviderScope.containerOf(context, listen: false);
  final owner = scope.read(communityProvider).value?.me?.id;
  if (owner == null) return null;
  final repository = scope.read(repositoryProvider);
  return showPageDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Editor(day, owner, repository),
  );
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.day, this.owner, this.repository);
  final String owner;
  final CommunityRepository repository;
  final ScenarioDay day;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final TextEditingController note;
  String? option, error;
  bool preview = false, saving = false;
  // Consent belongs to this open editor, never to the restored draft.
  bool includeReason = false;
  bool revoked = false;

  bool get sameSession =>
      !revoked &&
      identical(widget.repository, ref.read(repositoryProvider)) &&
      ref.read(communityProvider).value?.me?.id == widget.owner;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(scenarioDraftProvider);
    final resume = draft?.day.dayId == widget.day.dayId;
    option = resume ? draft!.option : null;
    note = TextEditingController(text: resume ? draft!.note : null);
  }

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  void _returnToEditor() {
    if (saving || !preview || !sameSession) return;
    setState(() => preview = false);
  }

  void edit(String? value) {
    if (saving || !sameSession) return;
    setState(() {
      option = value;
      if (note.text.trim().isEmpty) includeReason = false;
      error = null;
    });
    ref.read(scenarioDraftProvider.notifier).edit(widget.day, value, note.text);
  }

  Future<void> submit() async {
    if (saving ||
        !preview ||
        option == null ||
        !sameSession ||
        ref.read(communityProvider).value?.scenario?.dayId !=
            widget.day.dayId) {
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final controller = ref.read(communityProvider.notifier);
    try {
      await controller.answerScenario(
        widget.day.dayId,
        option!,
        includeReason ? note.text.trim() : '',
      );
      if (!mounted || !sameSession) return;
      ref.read(scenarioDraftProvider.notifier).clear();
      finishPage(context, true);
    } catch (e) {
      if (!mounted) return;
      if (e is CommunityError && e.code == 'gh_day') {
        // The server or local clock may advance before the next UI refresh.
        // A refresh will show the old choice as read-only. Never rebind it.
        try {
          await controller.refresh();
        } catch (_) {
          // Keep the draft intact if refresh also failed.
        }
      }
      if (!mounted) return;
      setState(() {
        saving = false;
        error = errorText(e);
        preview = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(repositoryProvider);
    final member = ref.watch(communityProvider.select((v) => v.value?.me?.id));
    // The modal route can outlive the profile underneath it. Once revoked,
    // never redisplay this in-memory draft, even if the same ID comes back.
    if (revoked ||
        !identical(repository, widget.repository) ||
        member != widget.owner) {
      revoked = true;
      return AlertDialog(
        content: Text(
          context.tr('الحساب اتغيّر. افتح الموقف من شخصيتك الحالية.'),
        ),
        actions: [
          TextButton(
            onPressed: () => closePage(context),
            child: Text(context.tr('إغلاق')),
          ),
        ],
      );
    }
    final day = widget.day;
    final current = ref.watch(
      communityProvider.select((v) => v.value?.scenario),
    );
    final expired = current?.dayId != day.dayId;
    final c = Theme.of(context).colorScheme;
    final over = note.text.runes.length > 280;
    final readOnly = expired || preview;
    final hasReason = note.text.trim().isNotEmpty;
    final discardReason = hasReason && !includeReason;

    final compact = MediaQuery.sizeOf(context).width < 380;
    final heading = expired
        ? context.tr('مسوّدة الموقف السابق')
        : preview
        ? context.tr('راجع إجابتك')
        : context.tr('لو مكانك');
    return PopScope<bool>(
      canPop: !saving && (!preview || expired),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !expired) _returnToEditor();
      },
      child: Dialog(
        insetPadding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 510),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          key: ValueKey(readOnly),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.all(compact ? 16 : 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.brightness == Brightness.light
                          ? const Color(0xffffe6d3)
                          : const Color(0xff573832),
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(9),
                      child: Icon(
                        expired
                            ? Icons.history_rounded
                            : preview
                            ? Icons.fact_check_outlined
                            : Icons.wb_twilight_rounded,
                        color: c.brightness == Brightness.light
                            ? const Color(0xff933b11)
                            : const Color(0xffffbe98),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      liveRegion: true,
                      child: Text(
                        heading,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('إغلاق الموقف'),
                    onPressed: saving ? null : () => closePage(context),
                    icon: Icon(Icons.close_rounded, color: c.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                day.scenario.question,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 16),
              if (readOnly) ...[
                AnswerSummary(
                  choice: day.scenario.options[option],
                  note: expired || includeReason ? note.text.trim() : '',
                  submitted: false,
                ),
                if (!expired)
                  ScenarioAudience(
                    demo: repository.demo,
                    hasReason: hasReason,
                    includeReason: includeReason,
                  ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      expired
                          ? Icons.event_busy_outlined
                          : Icons.info_outline_rounded,
                      size: 20,
                      color: c.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        expired
                            ? context.tr(
                                'اليوم اتغيّر. المسوّدة دي للقراءة بس، ومش هتتنقل لموقف النهارده.',
                              )
                            : context.tr(
                                'بعد التأكيد، مش هتقدر تغيّر إجابتك على الموقف ده.',
                              ),
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          height: 1.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                _Choices(
                  options: day.scenario.options,
                  selected: option,
                  onChanged: edit,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('scenario-note'),
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 280,
                  controller: note,
                  onChanged: (_) => edit(option),
                  scrollPadding: const EdgeInsets.only(bottom: 90),
                  onTapOutside: (_) => FocusScope.of(context).unfocus(),
                  decoration: InputDecoration(
                    labelText: context.tr('ليه؟ (اختياري)'),
                    alignLabelWithHint: true,
                    counter: CharacterCounter(note.text.runes.length, 280),
                    errorText: over ? context.tr('اكتب لحد ٢٨٠ حرف.') : null,
                  ),
                ),
                ScenarioAudience(
                  demo: repository.demo,
                  hasReason: hasReason,
                  includeReason: includeReason,
                  onChanged: (value) => setState(() => includeReason = value),
                ),
              ],
              if (error != null && !expired) InlineStatus(error!, error: true),
              SizedBox(height: readOnly ? 22 : 10),
              if (expired)
                FilledButton(
                  key: const ValueKey('scenario-today'),
                  onPressed: () => closePage(context),
                  child: Text(context.tr('ارجع لموقف النهارده')),
                )
              else if (preview)
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 10,
                  overflowSpacing: 6,
                  children: [
                    TextButton.icon(
                      key: const ValueKey('scenario-edit'),
                      onPressed: saving ? null : _returnToEditor,
                      icon: const Icon(Icons.edit_outlined, size: 19),
                      label: Text(context.tr('تعديل')),
                    ),
                    FilledButton(
                      key: const ValueKey('scenario-confirm'),
                      onPressed: saving ? null : submit,
                      child: Text(
                        saving
                            ? context.tr('بنحفظ…')
                            : discardReason
                            ? context.tr('تأكيد الاختيار ومسح السبب')
                            : context.tr('تأكيد الإجابة'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                )
              else
                FilledButton(
                  key: const ValueKey('scenario-preview'),
                  onPressed: option == null || over
                      ? null
                      : () {
                          FocusScope.of(context).unfocus();
                          setState(() => preview = true);
                        },
                  child: Text(context.tr('راجع إجابتك')),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.options,
    required this.selected,
    required this.onChanged,
  });
  final Map<String, String> options;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return RadioGroup<String>(
      groupValue: selected,
      onChanged: onChanged,
      child: Column(
        children: [
          for (final item in options.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: RadioListTile<String>(
                key: ValueKey('scenario-option-${item.key}'),
                value: item.key,
                title: Text(
                  item.value,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.55,
                    fontWeight: selected == item.key
                        ? FontWeight.bold
                        : FontWeight.w500,
                    color: selected == item.key
                        ? c.onPrimaryContainer
                        : c.onSurface,
                  ),
                ),
                selected: item.key == selected,
                selectedTileColor: c.primaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: item.key == selected ? c.primary : c.outlineVariant,
                    width: item.key == selected ? 1.5 : 1,
                  ),
                ),
                controlAffinity: ListTileControlAffinity.trailing,
                contentPadding: const EdgeInsetsDirectional.only(
                  start: 16,
                  end: 6,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
