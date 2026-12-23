part of 'network.dart';

/// Indexes belong to a single immutable, visibility-filtered board. Relinking
/// by author, by root, or by the newest step would credit the wrong words.
bool _canPractice(Community board, Entry source) =>
    board.me != null &&
    source.move != null &&
    identical(_moveIndex(board).suggestions[source.id], source);

class _PracticeStory {
  const _PracticeStory(this.story, this.source);
  final Entry story;
  final Entry? source;
  bool matches(String q) =>
      q.isEmpty ||
      story.body.toLowerCase().contains(q) ||
      story.practice!.kind.label.toLowerCase().contains(q) ||
      (source?.body.toLowerCase().contains(q) ?? false) ||
      (source?.move?.label.toLowerCase().contains(q) ?? false);
}

final _practiceIndex = Expando<List<_PracticeStory>>();
List<_PracticeStory> _practiceStories(Community board) =>
    _practiceIndex[board] ??= List.unmodifiable([
      for (final story in board.threads)
        if (story.practice != null)
          _PracticeStory(story, _quoteSource(board, story)),
    ]);

enum _PracticeScope {
  all,
  own,
  other,
  mine;

  String label(BuildContext context) => switch (this) {
    all => context.tr('الكل'),
    own => context.tr('من اقتراحه'),
    other => context.tr('من حدّ تاني'),
    mine => context.tr('ليّ فيها دور'),
  };

  bool accepts(_PracticeStory item, String viewer) => switch (this) {
    all => true,
    own => item.source?.authorId == item.story.authorId,
    other =>
      item.source != null && item.source!.authorId != item.story.authorId,
    mine => item.story.authorId == viewer || item.source?.authorId == viewer,
  };
}

class _PracticeBody extends StatelessWidget {
  const _PracticeBody(this.practice, {this.compact = false});
  final Practice practice;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget paragraph(String label, String value, Color accent) => Padding(
      padding: const EdgeInsetsDirectional.only(top: 7),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: accent.withValues(alpha: .46), width: 2),
          ),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: accent,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.55,
                ),
              ),
              Text(
                value,
                textDirection: contentDirection(value, null),
                maxLines: compact ? 4 : null,
                overflow: compact ? TextOverflow.ellipsis : null,
                style: TextStyle(
                  color: c.onSurface,
                  fontSize: compact ? 16 : 17,
                  height: 1.65,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          practice.kind.label,
          style: TextStyle(
            color: c.primary,
            fontWeight: FontWeight.w800,
            fontSize: 16,
            height: 1.65,
          ),
        ),
        paragraph(context.tr('اللي عملته'), practice.action, c.primary),
        paragraph(context.tr('اللي حصل بعدها'), practice.result, c.tertiary),
      ],
    );
  }
}

class _PracticeCard extends StatelessWidget {
  const _PracticeCard({
    super.key,
    required this.item,
    required this.hidden,
    this.showAuthor = true,
  });
  final _PracticeStory item;
  final bool hidden, showAuthor;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final story = item.story;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showAuthor)
              _MemberBar(
                memberId: story.authorId,
                time: story.created,
                fromEntry: story,
                hidden: hidden,
              )
            else
              Text(
                _age(context, story.created),
                style: TextStyle(color: c.onSurfaceVariant),
              ),
            _SourceQuote(story: story, hidden: hidden),
            InkWell(
              key: ValueKey('live-practice-read-${story.id}'),
              onTap: () => _thread(context, story.id, hidden: hidden),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _EntryWords(
                      story,
                      child: _PracticeBody(story.practice!, compact: true),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr('اقرأ التجربة والردود'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: c.primary,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _EntryActions(entryId: story.id, inThread: true, hidden: hidden),
            _QuickReplies(root: story, hidden: hidden),
          ],
        ),
      ),
    );
  }
}

class _PracticeHeader extends StatelessWidget {
  const _PracticeHeader({
    required this.scope,
    required this.onChoose,
    required this.onPick,
  });
  final _PracticeScope scope;
  final ValueChanged<_PracticeScope> onChoose;
  final VoidCallback? onPick;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 8),
      Row(
        children: [
          const SizedBox(width: 72, height: 49, child: CharacterScene.repair()),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.tonal(
              key: const ValueKey('live-practice-pick'),
              onPressed: onPick,
              child: Text(
                context.tr('احكي تجربة حصلت'),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final option in _PracticeScope.values)
            ChoiceChip(
              key: ValueKey('live-practice-${option.name}'),
              selected: scope == option,
              label: Text(option.label(context)),
              showCheckmark: false,
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
              onSelected: (_) => onChoose(option),
            ),
        ],
      ),
    ],
  );
}
