import 'package:flutter/material.dart';

import '../data/models.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../styles/brand.dart';
import 'entry_card.dart';
import 'reading_body.dart';

/// One visible reply per discussion. Do not infer an author's presence or
/// sort people by status. Filtering and moderation happen before this view.
class RecentReplies extends StatelessWidget {
  const RecentReplies({super.key, required this.board, required this.posts});
  final Community board;
  final Iterable<Entry> posts;

  @override
  Widget build(BuildContext context) {
    final latest = <Entry>[];
    for (final post in posts) {
      final reply = board.replies[post.id]?.lastOrNull;
      if (reply != null) latest.add(reply);
    }
    if (latest.isEmpty) return const SizedBox.shrink();
    latest.sort((a, b) => b.created.compareTo(a.created));
    final c = Theme.of(context).colorScheme;
    return Paper(
      key: const ValueKey('recent-replies'),
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(Icons.forum_outlined, size: 20, color: c.primary),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    context.tr('آخر الردود'),
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          for (final (index, reply) in latest.take(3).indexed) ...[
            if (index > 0) const Divider(indent: 12, endIndent: 12),
            _CommentLink(reply: reply, author: board.members[reply.authorId]!),
          ],
        ],
      ),
    );
  }
}

class _CommentLink extends StatelessWidget {
  const _CommentLink({required this.reply, required this.author});
  final Entry reply;
  final Member author;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('recent-reply-${reply.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => ThreadPage.openEntry(context, reply),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PersonaAvatar(index: author.avatar, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 7,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          author.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          elapsed(reply.created),
                          style: TextStyle(
                            fontSize: 12,
                            color: c.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    ReadingBody(
                      entry: reply,
                      compact: true,
                      builder: (value, _) => Text(
                        value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 14,
                          height: 1.65,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
