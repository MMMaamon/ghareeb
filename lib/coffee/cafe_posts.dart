import 'package:flutter/material.dart';

import '../data/models.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../translation/text_panel.dart';
import 'cafe_session.dart';
import 'cafe_translation.dart';

class CafePost extends StatelessWidget {
  const CafePost({
    super.key,
    required this.author,
    required this.translation,
    required this.session,
    required this.onMore,
    required this.onLike,
    required this.onReply,
  });
  final Member author;
  final CafeTranslation translation;
  final CafeState session;
  final VoidCallback onMore, onLike, onReply;
  @override
  Widget build(BuildContext context) {
    final id = author.id;
    final key = session.key(id);
    final c = Theme.of(context).colorScheme;
    final liked = session.likes.contains(key);
    final report = session.reports[key];
    final body = report == null ? session.topic.replies[id] : null;
    final hasReply = session.messages.containsKey(key);
    final large = MediaQuery.textScalerOf(context).scale(15) > 20;
    final active = session.target == id;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PersonaAvatar(index: author.avatar, size: 41),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  author.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              if (body != null) translation.reader(context, 'post-$id'),
              IconButton(
                key: ValueKey('coffee-more-$id'),
                tooltip: context.tr('خيارات {0}', [author.name]),
                onPressed: onMore,
                icon: Icon(Icons.more_horiz_rounded, color: c.onSurfaceVariant),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: large ? 0 : 51,
              end: 6,
              bottom: report == null ? 0 : 14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (report != null)
                  Text(
                    context.tr(
                      'المشاركة مخفية. بلاغ مؤقت على جهازك فقط ({0}).',
                      [report],
                    ),
                    style: TextStyle(color: c.onSurfaceVariant),
                  )
                else if (body != null) ...[
                  Text(
                    body,
                    style: const TextStyle(fontSize: 16, height: 1.62),
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      IconButton(
                        key: ValueKey('coffee-react-$id'),
                        isSelected: liked,
                        tooltip: liked
                            ? context.tr('إلغاء الإعجاب')
                            : context.tr('عجبني'),
                        onPressed: onLike,
                        icon: Icon(
                          Icons.favorite_border_rounded,
                          color: c.onSurfaceVariant,
                          size: 22,
                        ),
                        selectedIcon: Icon(
                          Icons.favorite_rounded,
                          color: c.brightness == Brightness.dark
                              ? const Color(0xffff9bb0)
                              : const Color(0xffb62950),
                          size: 22,
                        ),
                      ),
                      if (!hasReply)
                        TextButton.icon(
                          key: ValueKey('coffee-reply-$id'),
                          onPressed: onReply,
                          icon: const Icon(Icons.reply_rounded, size: 19),
                          label: Text(
                            active
                                ? context.tr('بتردّ هنا')
                                : context.tr('ردّ'),
                          ),
                        )
                      else
                        Text(
                          context.tr('ردّيت هنا'),
                          style: TextStyle(
                            fontSize: 13,
                            color: c.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CafeMessage extends StatelessWidget {
  const CafeMessage({
    super.key,
    required this.author,
    required this.translation,
    required this.id,
    required this.text,
    required this.edit,
    required this.delete,
  });
  final Member author;
  final CafeTranslation translation;
  final String text, id;
  final VoidCallback edit, delete;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final large =
        MediaQuery.textScalerOf(context).scale(15) > 20 ||
        MediaQuery.sizeOf(context).width < 370;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        id == ownAnswer || large ? 12 : 44,
        4,
        12,
        12,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          color: c.primaryContainer.withValues(alpha: .55),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PersonaAvatar(index: author.avatar, size: 32),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      id == ownAnswer
                          ? context.tr('إجابتك')
                          : context.tr('ردّك'),
                      style: TextStyle(
                        color: c.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  translation.reader(context, 'message-$id'),
                  IconButton(
                    key: ValueKey('coffee-edit-$id'),
                    onPressed: edit,
                    tooltip: context.tr('تعديل مشاركتي'),
                    icon: const Icon(Icons.edit_outlined, size: 19),
                  ),
                  IconButton(
                    key: ValueKey('coffee-delete-$id'),
                    onPressed: delete,
                    tooltip: context.tr('حذف مشاركتي'),
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Text(
                  text,
                  textDirection: contentDirection(text, null),
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
