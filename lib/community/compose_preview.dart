part of 'compose.dart';

class _TopicMenu extends StatelessWidget {
  const _TopicMenu({
    required this.topic,
    required this.enabled,
    required this.onChanged,
  });
  final String topic;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = topics[topic]!;
    final c = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      key: const ValueKey('compose-topic'),
      tooltip: context.tr('اختار المجتمع'),
      enabled: enabled,
      onSelected: onChanged,
      initialValue: topic,
      itemBuilder: (context) => [
        for (final entry in topics.entries)
          PopupMenuItem(
            key: ValueKey('compose-topic-${entry.key}'),
            value: entry.key,
            child: Row(
              children: [
                Icon(
                  entry.value.icon,
                  size: 19,
                  color: topicInk(context, entry.value),
                ),
                const SizedBox(width: 10),
                Flexible(child: Text(entry.value.label)),
              ],
            ),
          ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          widthFactor: 1,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: c.surfaceContainerLow,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 6, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      selected.label,
                      style: TextStyle(
                        fontSize: 14,
                        color: c.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: c.onSurfaceVariant,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Preview never mutates the repository or draft. The user must explicitly
/// choose to save or publish, exactly as in the editing state.
class _PostToolbar extends StatelessWidget {
  const _PostToolbar({
    required this.enablePreview,
    required this.preview,
    required this.illustrated,
    required this.showArtwork,
    required this.onChanged,
  });
  final bool enablePreview, illustrated, showArtwork;
  final VoidCallback preview;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget mode(bool card, IconData icon, String label) {
      final active = illustrated == card;
      return Semantics(
        selected: active,
        child: TextButton.icon(
          key: ValueKey(card ? 'compose-card' : 'compose-text'),
          onPressed: () => onChanged(card),
          style: TextButton.styleFrom(
            backgroundColor: active ? c.primaryContainer : null,
            foregroundColor: active ? c.onPrimaryContainer : c.onSurfaceVariant,
            shape: const StadiumBorder(),
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 9),
          ),
          icon: Icon(icon, size: 18),
          label: Text(label),
        ),
      );
    }

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (showArtwork)
          Wrap(
            children: [
              mode(false, Icons.subject_rounded, context.tr('نص')),
              mode(true, Icons.landscape_outlined, context.tr('بطاقة')),
            ],
          ),
        TextButton.icon(
          key: const ValueKey('compose-preview'),
          onPressed: enablePreview ? preview : null,
          icon: const Icon(Icons.visibility_outlined, size: 18),
          label: Text(context.tr('معاينة')),
        ),
      ],
    );
  }
}

class _PostPreview extends StatelessWidget {
  const _PostPreview({
    required super.key,
    required this.author,
    required this.kind,
    required this.topic,
    required this.intent,
    required this.text,
    required this.illustrated,
  });

  final Member author;
  final String kind, topic, text;
  final PostIntent? intent;
  final bool illustrated;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final separator = text.indexOf('\n');
    final titled = separator > 0 && separator <= 100;
    final short = titled || text.length < 90;
    final body = titled ? text.substring(separator).trim() : text;
    final label = kind == 'ask' ? context.tr('سؤال') : context.tr('حكاية');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PersonaAvatar(index: author.avatar, size: 46),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    author.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    children: [
                      Text(
                        context.tr('{0} في {1}', [label, topics[topic]!.label]),
                        style: TextStyle(
                          fontSize: 13,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                      if (intent != null) IntentLabel(intent!),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (illustrated)
          PostArtwork.fromText(
            avatar: author.avatar,
            topic: topic,
            text: text,
            maxBodyLines: 5,
          )
        else ...[
          if (short)
            Text(
              titled ? text.substring(0, separator) : text,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                height: 1.55,
              ),
            ),
          if (titled) const SizedBox(height: 4),
          if (!short || titled)
            Text(
              body,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                height: 1.63,
                color: Color.lerp(c.onSurface, c.onSurfaceVariant, .16),
              ),
            ),
        ],
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            if (!short || titled)
              Text(
                context.tr('النص بيظهر في الرئيسية لحد ٥ سطور.'),
                style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
              ),
            CharacterCounter(text.runes.length, 1200),
          ],
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}
