part of 'compose.dart';

/// A writing aid, not a second store. Only the author's words go into the
/// regular editable post. The prompts never become part of a published story.
class _StoryComposer extends StatefulWidget {
  const _StoryComposer({required this.existing, required this.finish});

  final String existing;
  final ValueChanged<String?> finish;

  @override
  State<_StoryComposer> createState() => _StoryComposerState();
}

class _StoryComposerState extends State<_StoryComposer> {
  final focus = FocusNode(debugLabel: 'Story prompts');
  final situation = TextEditingController();
  final action = TextEditingController();
  final followUp = TextEditingController();
  static const limit = 1200;
  String? error;

  @override
  void dispose() {
    focus.dispose();
    situation.dispose();
    action.dispose();
    followUp.dispose();
    super.dispose();
  }

  List<String> get paragraphs => [
    situation.text.trim(),
    action.text.trim(),
    if (followUp.text.trim().isNotEmpty) followUp.text.trim(),
  ];

  String get body => [
    if (widget.existing.isNotEmpty) widget.existing,
    ...paragraphs.where((text) => text.isNotEmpty),
  ].join('\n\n');

  Future<void> cancel() async {
    if (!mounted || !canOpenPage(context)) return;
    if (paragraphs.any((text) => text.isNotEmpty)) {
      final choice = await confirmDraftExit(
        context,
        saved: false,
        canSave: false,
      );
      if (!mounted || choice != DraftChoice.discard) return;
    }
    widget.finish(null);
  }

  void review() {
    if (!mounted || !canOpenPage(context)) return;
    final result = body;
    if (result.runes.length > limit) {
      setState(() => error = tr('اختصر النص لحد ١٢٠٠ حرف.'));
      return;
    }
    // Screen each new field before merging. An invisible placeholder must
    // not pass just because there was real text in a different paragraph.
    try {
      for (final paragraph in paragraphs) {
        screenDemoText(paragraph);
      }
    } on CommunityError catch (e) {
      setState(() {
        error = e.code == 'gh_invalid'
            ? tr('اكتب الموقف وتصرّفك فيه الأول.')
            : errorText(e);
      });
      return;
    }
    widget.finish(result);
  }

  Widget prompt(String key, String label, TextEditingController controller) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Semantics(
            label: label,
            child: TextField(
              key: ValueKey(key),
              controller: controller,
              enableIMEPersonalizedLearning: false,
              autocorrect: false,
              enableSuggestions: false,
              textDirection: controller.text.isEmpty
                  ? null
                  : contentDirection(controller.text, null),
              minLines: 2,
              maxLines: 5,
              maxLength: limit,
              style: const TextStyle(fontSize: 16, height: 1.55),
              onChanged: (_) => setState(() => error = null),
              scrollPadding: const EdgeInsets.only(bottom: 110),
              onTapOutside: (_) => focus.requestFocus(),
              decoration: InputDecoration(
                filled: true,
                fillColor: c.surfaceContainerLow,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                counterText: '',
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 520;
    final large = MediaQuery.textScalerOf(context).scale(16) > 20;
    return _EditorBack(
      focus: focus,
      onClose: cancel,
      child: Dialog(
        key: const ValueKey('story-composer'),
        insetPadding: EdgeInsets.all(compact ? 8 : 24),
        constraints: const BoxConstraints(maxWidth: 560),
        clipBehavior: Clip.antiAlias,
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            compact ? 16 : 24,
            12,
            compact ? 16 : 24,
            16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (!large) ...[
                    const SizedBox(
                      width: 84,
                      height: 54,
                      child: CharacterScene.listen(),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        context.tr('احكي موقف عشته'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('story-cancel'),
                    tooltip: context.tr('إلغاء'),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: cancel,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                context.tr(
                  'اكتب من غير أسماء أو تفاصيل تعرّف بحد. هتراجع الحكاية قبل النشر.',
                ),
                style: TextStyle(
                  color: c.onSurfaceVariant,
                  fontSize: 14,
                  height: 1.55,
                ),
              ),
              if (widget.existing.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  context.tr('الحكاية هتتضاف بعد الكلام اللي كتبته.'),
                  style: TextStyle(color: c.primary, height: 1.55),
                ),
              ],
              prompt('story-situation', context.tr('إيه اللي حصل؟'), situation),
              prompt(
                'story-action',
                context.tr('وقتها، قلت أو عملت إيه؟'),
                action,
              ),
              prompt(
                'story-follow-up',
                context.tr(
                  'الطرف التاني ردّ إزاي وإنت عملت إيه بعدها؟ (اختياري)',
                ),
                followUp,
              ),
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: CharacterCounter(body.runes.length, limit),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                InlineStatus(error!, error: true),
              ],
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('story-review'),
                onPressed: review,
                child: Text(context.tr('راجع الحكاية')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
