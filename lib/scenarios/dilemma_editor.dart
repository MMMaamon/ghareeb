part of 'dilemma.dart';

/// Keep the full draft (including leading spaces) for edits. Only preview the
/// trimmed reply, as written. A direction mark alone is not a message.
class _ReplyEditor extends StatelessWidget {
  const _ReplyEditor({required this.controller, required this.onRead});

  static const _limit = 240;
  static final _visible = RegExp(r'[\p{L}\p{N}\p{P}\p{S}]', unicode: true);
  final TextEditingController controller;
  final ValueChanged<String> onRead;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final count = value.text.characters.length;
        final reply = value.text.trim();
        final ready = count <= _limit && _visible.hasMatch(reply);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 6),
            TextField(
              key: const ValueKey('dilemma-input'),
              controller: controller,
              autofocus: true,
              enableIMEPersonalizedLearning: false,
              autocorrect: false,
              enableSuggestions: false,
              minLines: 2,
              maxLines: 4,
              maxLength: _limit,
              textDirection: reply.isEmpty
                  ? null
                  : contentDirection(reply, null),
              scrollPadding: const EdgeInsets.only(bottom: 104),
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              decoration: InputDecoration(
                labelText: context.tr('ردّك التاني'),
                alignLabelWithHint: true,
                counter: CharacterCounter(count, _limit),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr('ردّك هنا للتمرين بس. مش هيتحفظ أو يتبعت لحد.'),
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 14,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('dilemma-show'),
              onPressed: ready ? () => onRead(reply) : null,
              child: Text(context.tr('شوف الحوار')),
            ),
          ],
        );
      },
    );
  }
}
