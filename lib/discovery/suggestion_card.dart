import 'package:flutter/material.dart';

import '../identity/avatar.dart';
import '../l10n/messages.dart';
import 'matcher.dart';

/// Training and ordinary discovery use the same explanation. The optional
/// block action is only provided for a real entry on the local board.
class SuggestionCard extends StatelessWidget {
  const SuggestionCard({
    super.key,
    required this.name,
    required this.avatar,
    required this.suggestion,
    required this.demo,
    this.onBlock,
    this.onAuthor,
  });

  final bool demo;
  final String name;
  final int avatar;
  final Suggestion suggestion;
  final VoidCallback? onBlock, onAuthor;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final difference = suggestion.differed;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('في موقف «{0}» اخترتوا نفس التصرّف', [
                suggestion.title,
              ]),
              style: TextStyle(
                height: 1.65,
                color: c.onSurfaceVariant,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(width: 3, color: c.primary),
                ),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 10),
                child: Text(
                  '«${suggestion.sharedChoice}»',
                  style: TextStyle(
                    color: c.onSurface,
                    height: 1.65,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr('واتفقتوا كمان في «{0}»{1}.', [
                suggestion.alsoAgreed,
                difference == null
                    ? ''
                    : context.tr('، واختلفتوا في «{0}»', [difference]),
              ]),
              style: TextStyle(
                height: 1.65,
                color: c.onSurfaceVariant,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: [
                PersonaAvatar(index: avatar, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          color: c.onSurface,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (demo)
                        Text(
                          context.tr('شخصية وهمية'),
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ),
                if (onBlock != null)
                  IconButton(
                    onPressed: onBlock,
                    tooltip: context.tr('حظر {0}', [name]),
                    icon: const Icon(Icons.block_rounded, size: 20),
                  ),
              ],
            ),
            if (onAuthor != null)
              TextButton.icon(
                key: ValueKey('suggestion-author-${suggestion.memberId}'),
                onPressed: onAuthor,
                icon: const Icon(Icons.forum_outlined, size: 20),
                label: Text(context.tr('مشاركات وردود')),
              ),
          ],
        ),
      ),
    );
  }
}
