part of 'network.dart';

/// In-memory guard for the exact contribution the writer saw. Neither the
/// source text nor the author's identity is persisted with the sentence index.
typedef _ComposerLineOrigin = ({
  _ReadTurn root,
  _ReadTurn source,
  PostIntent? intent,
});

_ComposerLineOrigin? _composerLineOrigin(Community board, String target) {
  final source = board.entries[target];
  if (source == null || !_canPassage(board, source)) return null;
  final root = board.entries[source.parent ?? target];
  if (root == null) return null;
  return (
    root: _readTurn(root),
    source: _readTurn(source),
    intent: source.intent,
  );
}

/// The composer owns the scroll view. Even long passages stay readable
/// without a second scroll area or losing the writer's existing draft.
class _PassagePicker extends StatelessWidget {
  const _PassagePicker({
    required this.text,
    required this.index,
    required this.choosing,
    required this.reviewing,
    required this.onSelect,
    required this.onChange,
  });

  final String text;
  final int? index;
  final bool choosing, reviewing;
  final ValueChanged<int?> onSelect;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final lines = splitPassages(text);
    const reading = TextStyle(fontSize: 16, height: 1.6);
    Widget option(int i) {
      final current = index == i;
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Semantics(
          selected: current,
          button: true,
          child: Material(
            color: current ? c.primaryContainer : c.surfaceContainerLow,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
              side: BorderSide(color: current ? c.primary : c.outlineVariant),
            ),
            child: InkWell(
              key: ValueKey('passage-option-$i'),
              onTap: () => onSelect(i),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        current
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        size: 18,
                        color: current ? c.primary : c.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          lines[i],
                          textDirection: contentDirection(lines[i], null),
                          style: reading.copyWith(
                            color: current ? c.onPrimaryContainer : c.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (choosing) ...[
          Text(
            context.tr('اختار الجملة اللي بتردّ عليها'),
            style: reading.copyWith(fontWeight: FontWeight.w700),
          ),
          for (var i = 0; i < lines.length; i++) option(i),
        ] else if (index case final selected?)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              border: BorderDirectional(
                start: BorderSide(color: c.primary, width: 3),
              ),
              color: c.surfaceContainerLow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr('ردّ على جملة'),
                  style: TextStyle(
                    fontSize: 14,
                    color: c.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  lines[selected],
                  key: ValueKey(
                    reviewing ? 'passage-preview' : 'passage-selected',
                  ),
                  textDirection: contentDirection(lines[selected], null),
                  style: reading,
                ),
              ],
            ),
          ),
        if (!reviewing)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              if (!choosing && lines.length > 1)
                TextButton(
                  key: const ValueKey('passage-toggle'),
                  onPressed: onChange,
                  child: Text(context.tr('غيّر الجملة')),
                ),
              TextButton(
                key: const ValueKey('passage-clear'),
                onPressed: () => onSelect(null),
                child: Text(
                  context.tr('من غير تحديد جملة'),
                  style: TextStyle(color: c.onSurfaceVariant),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
