import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'phrase_picker.dart';
import 'translate_button.dart';

/// This editor action can replace text, but has no access to the send action.
/// A single undo is scoped to the controller and expires on the next edit.
class LocalDraftButton extends StatefulWidget {
  const LocalDraftButton({
    super.key,
    required this.id,
    required this.controller,
    required this.isCurrent,
    required this.maxLength,
    required this.onChanged,
    this.enabled = true,
  });

  final String id;
  final TextEditingController controller;
  final bool Function(WidgetRef) isCurrent;
  final int maxLength;
  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  State<LocalDraftButton> createState() => _LocalDraftButtonState();
}

class _LocalDraftButtonState extends State<LocalDraftButton> {
  TextEditingValue? _previous;
  String? _applied;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_checkUndo);
  }

  @override
  void didUpdateWidget(LocalDraftButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller ||
        widget.id != oldWidget.id) {
      oldWidget.controller.removeListener(_checkUndo);
      widget.controller.addListener(_checkUndo);
      _previous = null;
      _applied = null;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_checkUndo);
    super.dispose();
  }

  void _checkUndo() {
    if (_previous != null && _applied != widget.controller.text) {
      setState(() {
        _previous = null;
        _applied = null;
      });
    }
  }

  Future<void> _translate() async {
    final controller = widget.controller;
    final before = controller.value;
    final guard = widget.isCurrent;
    bool unchanged() =>
        mounted &&
        widget.enabled &&
        widget.controller == controller &&
        controller.text == before.text &&
        canOpenPage(context);
    PhraseSelection? choice;
    if (before.text.trim().isEmpty) {
      final language = defaultTarget(context);
      choice = await pickPhrase(
        context,
        source: language,
        target: defaultTarget(context, source: language),
        isCurrent: guard,
      );
      if (choice == null || !unchanged()) return;
    }
    if (!mounted) return;
    final output = await translateDraft(
      context,
      choice?.text ?? before.text,
      isCurrent: guard,
      initialSource: choice?.source,
      initialTarget: choice?.target,
      maxLength: widget.maxLength,
      message: true,
    );
    if (output == null ||
        !unchanged() ||
        output.runes.length > widget.maxLength) {
      return;
    }
    setState(() {
      _previous = before.copyWith(composing: TextRange.empty);
      _applied = output;
    });
    controller.value = TextEditingValue(
      text: output,
      selection: TextSelection.collapsed(offset: output.length),
    );
    widget.onChanged(output);
  }

  void _undo() {
    final old = _previous;
    if (old == null || widget.controller.text != _applied) return;
    setState(() {
      _applied = null;
      _previous = null;
    });
    widget.controller.value = old;
    widget.onChanged(old.text);
  }

  @override
  Widget build(BuildContext context) {
    final undo = _previous != null;
    return IconButton(
      key: ValueKey(
        undo ? 'translation-undo-${widget.id}' : 'translate-draft-${widget.id}',
      ),
      tooltip: undo
          ? context.tr('استرجاع النص السابق')
          : context.tr('ترجمة أو اختيار عبارة'),
      onPressed: widget.enabled ? (undo ? _undo : _translate) : null,
      icon: Icon(undo ? Icons.undo_rounded : Icons.translate_rounded, size: 21),
    );
  }
}
