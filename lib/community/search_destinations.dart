import 'package:flutter/material.dart';

import '../data/models.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../topics/topics.dart';
import 'author.dart';
import 'post_artwork.dart';
import 'search.dart';

final _labels = topics.map((id, info) => MapEntry(id, info.label));

DestinationMatches searchDestinations(
  Community board,
  String query,
  bool demo,
) => findDestinations(board, query, labels: _labels, demo: demo);

class SearchLanding extends StatelessWidget {
  const SearchLanding({
    super.key,
    required this.board,
    required this.demo,
    required this.onTopic,
  });

  final Community board;
  final bool demo;
  final ValueChanged<String> onTopic;

  @override
  Widget build(BuildContext context) {
    final matches = searchDestinations(board, '', demo);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          child: ListView(
            key: const PageStorageKey('search-start'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              _Heading(context.tr('تصفّح المجتمعات')),
              _CommunityGrid(
                board: board,
                ids: matches.topics,
                onTopic: onTopic,
              ),
              if (matches.authors.isNotEmpty) ...[
                const SizedBox(height: 22),
                _Heading(context.tr('شخصيات من الساحة')),
                for (final author in matches.authors.take(6))
                  _Person(author: author),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SearchShortcuts extends StatelessWidget {
  const SearchShortcuts({
    super.key,
    required this.board,
    required this.matches,
    required this.onTopic,
  });
  final Community board;
  final DestinationMatches matches;
  final ValueChanged<String> onTopic;

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (matches.topics.isNotEmpty) ...[
            _Heading(context.tr('مجتمعات')),
            _CommunityGrid(board: board, ids: matches.topics, onTopic: onTopic),
            const SizedBox(height: 10),
          ],
          if (matches.authors.isNotEmpty) ...[
            _Heading(context.tr('شخصيات')),
            for (final member in matches.authors) _Person(author: member),
          ],
          const Divider(height: 18),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        label,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
    ),
  );
}

class _CommunityGrid extends StatelessWidget {
  const _CommunityGrid({
    required this.board,
    required this.ids,
    required this.onTopic,
  });

  final Community board;
  final List<String> ids;
  final ValueChanged<String> onTopic;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final textSize = MediaQuery.textScalerOf(context).scale(16);
      final paired = bounds.maxWidth >= 20 * textSize + 10;
      final wideFirst = paired && ids.length.isOdd;
      final unit = (bounds.maxWidth - 10) / 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final (i, id) in ids.indexed)
            SizedBox(
              width: !paired || (wideFirst && i == 0) ? bounds.maxWidth : unit,
              child: _TopicTile(
                id: id,
                count: board.topicCounts[id] ?? 0,
                onTap: () => onTopic(id),
              ),
            ),
        ],
      );
    },
  );
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({
    required this.id,
    required this.count,
    required this.onTap,
  });
  final String id;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final topic = topics[id]!;
    final amount = MaterialLocalizations.of(context).formatDecimal(count);
    return Semantics(
      button: true,
      label: context.tr('مجتمع {0}، عدد النقاشات {1}', [topic.label, amount]),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: CommunityArtwork(
          topic: id,
          avatar: 0,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('find-topic-$id'),
              onTap: onTap,
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 14, 10, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(topic.icon, size: 19, color: Colors.white),
                      const SizedBox(height: 8),
                      Text(
                        topic.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        context.tr('النقاشات  {0}', [amount]),
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({required this.author});
  final Member author;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: InkWell(
        key: ValueKey('find-author-${author.id}'),
        onTap: () => showAuthor(context, author.id),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          child: Row(
            children: [
              ExcludeSemantics(
                child: PersonaAvatar(index: author.avatar, size: 44),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  author.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
