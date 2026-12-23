import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../translation/local_draft_button.dart';
import '../translation/text_panel.dart';
import 'cafe_session.dart';
import 'cafe_translation.dart';

class CafeComposer extends StatefulWidget {
  const CafeComposer({
    super.key,
    required this.target,
    required this.translation,
    required this.id,
    required this.hint,
    required this.initial,
    required this.editing,
    required this.onChanged,
    required this.onCancel,
    required this.onSend,
  });
  final Member? target;
  final CafeTranslation translation;
  final String id, hint, initial;
  final bool editing;
  final ValueChanged<String> onChanged;
  final VoidCallback onCancel;
  final bool Function(String) onSend;

  @override
  State<CafeComposer> createState() => _CafeComposerState();
}

class _CafeComposerState extends State<CafeComposer> {
  late final _field = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void initState() {
    super.initState();
    _field.selection = TextSelection.collapsed(offset: _field.text.length);
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _changed(String value) {
    if (_error != null) setState(() => _error = null);
    widget.onChanged(value);
  }

  void _send() {
    try {
      if (widget.onSend(_field.text)) FocusScope.of(context).unfocus();
    } on CommunityError catch (e) {
      setState(() => _error = errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final to = widget.target;
    final large = MediaQuery.textScalerOf(context).scale(15) > 20;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (to != null || widget.editing)
            Row(
              children: [
                Icon(
                  widget.editing ? Icons.edit_outlined : Icons.reply_rounded,
                  size: 19,
                  color: c.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.editing
                        ? context.tr('تعديل مشاركتك')
                        : context.tr('ردّ على {0}', [to!.name]),
                    style: TextStyle(
                      color: c.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('coffee-cancel'),
                  tooltip: widget.editing
                      ? context.tr('إلغاء التعديل')
                      : context.tr('رجوع للسؤال وترك الردّ كمسودة'),
                  onPressed: widget.onCancel,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          if (_error != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  _error!,
                  style: TextStyle(color: c.error, fontSize: 14),
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _field,
                  builder: (context, value, _) => TextField(
                    textDirection: value.text.isEmpty
                        ? null
                        : contentDirection(value.text, null),
                    key: ValueKey('coffee-text-${widget.id}'),
                    autofocus: to != null || widget.editing,
                    controller: _field,
                    minLines: 1,
                    maxLines: large ? 2 : 4,
                    maxLength: cafeMessageLimit,
                    textInputAction: TextInputAction.newline,
                    enableIMEPersonalizedLearning: false,
                    autocorrect: false,
                    enableSuggestions: false,
                    buildCounter:
                        (
                          context, {
                          required currentLength,
                          required isFocused,
                          required maxLength,
                        }) => currentLength >= cafeMessageLimit - 50
                        ? Text(
                            '$currentLength / $maxLength',
                            textDirection: TextDirection.ltr,
                          )
                        : null,
                    decoration: InputDecoration(
                      hintText: to == null
                          ? widget.hint
                          : context.tr('اكتب ردّك بلطف'),
                      hintMaxLines: 1,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    onChanged: _changed,
                  ),
                ),
              ),
              LocalDraftButton(
                id: 'coffee',
                controller: _field,
                isCurrent: widget.translation.isCurrent,
                maxLength: cafeMessageLimit,
                onChanged: _changed,
              ),
              IconButton.filled(
                key: ValueKey('coffee-add-${widget.id}'),
                tooltip: widget.editing
                    ? context.tr('حفظ التعديل')
                    : context.tr('إضافة للجلسة فقط'),
                style: IconButton.styleFrom(minimumSize: const Size.square(48)),
                onPressed: _send,
                icon: Icon(
                  widget.editing ? Icons.check_rounded : Icons.send_rounded,
                  size: 22,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class CafeAnswered extends StatelessWidget {
  const CafeAnswered({super.key, required this.onNext, required this.onReveal});
  final VoidCallback onNext, onReveal;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TextButton.icon(
          onPressed: onReveal,
          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
          label: Text(context.tr('إجابتي')),
        ),
        FilledButton.tonal(
          onPressed: onNext,
          child: Text(context.tr('سؤال كمان')),
        ),
      ],
    ),
  );
}
