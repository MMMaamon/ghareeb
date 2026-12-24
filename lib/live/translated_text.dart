part of 'network.dart';

/// Keep the original rich layout (including quotes and action labels) when
/// returning to the original. A translated copy never enters the board.
class _EntryWords extends ConsumerWidget {
  const _EntryWords(
    this.entry, {
    required this.child,
    this.onOpen,
    this.onDark = false,
  });
  final Entry entry;
  final Widget child;
  final VoidCallback? onOpen;
  final bool onDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final local = ref.watch(_playground) != null;
    final locale = Localizations.localeOf(context);
    final original = entry.body;
    if (original.trim().isEmpty) return child;
    if (_community72(ref) && _ownScript81(context, original)) {
      // Without the translation button between them, a screen reader would
      // join these words to the name above, and lose its own action.
      return Semantics(
        container: true,
        child: onOpen == null ? child : InkWell(onTap: onOpen, child: child),
      );
    }
    return InlineReader(
      key: ValueKey((entry.id, entry.authorId, locale, local)),
      id: entry.id,
      original: original,
      onDark: onDark,
      allowOnline: !local,
      englishExample: local ? exampleReadings[original] : null,
      builder: (value, expanded) {
        final source = child;
        final words = value == original
            ? child
            : Text(
                value,
                key: child.key,
                style: source is Text
                    ? source.style
                    : const TextStyle(fontSize: 16, height: 1.7),
              );
        return onOpen == null ? words : InkWell(onTap: onOpen, child: words);
      },
    );
  }
}

/// Only the already opened body of a single bubble is passed to the device.
/// Neither the quoted parent nor any sender or group metadata is included.
class _MessageWords extends StatelessWidget {
  const _MessageWords({
    required this.id,
    required this.body,
    required this.locked,
    required this.style,
    this.textKey,
  });
  final String id, body;
  final TextStyle style;
  final Key? textKey;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    Widget words(String text) => Text(text, key: textKey, style: style);
    if (locked || body.trim().isEmpty || _ownScript81(context, body)) {
      return words(body);
    }
    return InlineReader(
      key: ValueKey((id, Localizations.localeOf(context))),
      id: id,
      original: body,
      builder: (value, _) => words(value),
    );
  }
}
