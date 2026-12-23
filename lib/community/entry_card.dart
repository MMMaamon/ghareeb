import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/moderation/report_dialog.dart';
import '../data/models.dart';
import '../identity/avatar.dart';
import '../impact/impact.dart';
import '../impact/impact_picker.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../navigation/search_shortcut.dart';
import '../styles/brand.dart';
import '../topics/topics.dart';
import 'actions.dart';
import 'activity_state.dart';
import 'author.dart';
import 'bookmark_actions.dart';
import 'compose.dart';
import 'drafts.dart';
import 'intent_picker.dart';
import 'post_artwork.dart';
import 'reading_body.dart';
import 'reply_search.dart';
import 'search.dart' show replyExcerpt, searchFragments;
import 'state.dart';
import 'withdraw_entry.dart';

part 'social_actions.dart';
part 'stream_details.dart';
part 'inline_replies.dart';
part 'inline_comment.dart';
part 'thread_page.dart';
part 'thread_controls.dart';
part 'thread_position.dart';
part 'thread_unread.dart';
part 'thread_toolbar.dart';
part 'thread_search.dart';
part 'thread_result.dart';
part 'thread_people.dart';

String elapsed(DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return tr('الآن');
  if (diff.inHours < 1) return tr('منذ {0} د', [diff.inMinutes]);
  if (diff.inDays < 1) return tr('منذ {0} س', [diff.inHours]);
  if (diff.inDays == 1) return tr('أمس');
  return '${date.day}/${date.month}/${date.year}';
}

class EntryCard extends ConsumerWidget {
  const EntryCard(
    this.post, {
    super.key,
    this.inThread = false,
    this.inSaved = false,
    this.previewReply = false,
    this.highlighted = false,
    this.onReply,
    this.onCommunity,
    this.onReveal,
  });

  final Entry post;
  final bool inThread, inSaved, highlighted;

  /// Enabled only for the home stream. Search results own their own excerpts.
  final bool previewReply;
  final VoidCallback? onReply, onCommunity;
  final ValueChanged<String>? onReveal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(communityProvider).value;
    final author = board?.members[post.authorId];
    if (author == null || board == null) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final mine = board.me?.id == author.id;
    final reply = post.parent != null;
    final nested = reply && inThread;
    final canAppreciate = !mine && board.scenario != null;
    final isHost = reply && board.entries[post.parent]?.authorId == author.id;
    final mobile = MediaQuery.sizeOf(context).width < 880;
    final continuous = !inThread && !reply;
    final quickReply = continuous && board.me != null;
    void open() => ThreadPage.openEntry(context, post);

    final heading = _Byline(
      author: author,
      post: post,
      isHost: isHost,
      stream: continuous,
      onCommunity: onCommunity,
      mine: mine,
    );
    final content = _EntryText(
      post,
      avatar: author.avatar,
      onOpen: inThread ? null : open,
    );
    final impact = ImpactPicker(
      compact: true,
      target: reply ? ContentRef.reply(post.id) : ContentRef.post(post.id),
    );

    // Replies share one reading surface. Keep the text aligned to the name
    // where there is room, leaving the full line for readers on small screens.
    if (nested) {
      final original = _replySource(board, post);
      final from = board.members[original?.authorId];
      return LayoutBuilder(
        builder: (context, limits) {
          final indent =
              limits.maxWidth > 19 * MediaQuery.textScalerOf(context).scale(16);
          return ColoredBox(
            color: highlighted ? c.primaryContainer : c.surface,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: highlighted
                    ? BorderDirectional(
                        start: BorderSide(color: c.primary, width: 3),
                      )
                    : null,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  canAppreciate || onReply != null ? 4 : 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heading,
                    const SizedBox(height: 6),
                    // Slim thread guide under the author's portrait. At
                    // large type on phones the full line goes back to text.
                    Container(
                      margin: EdgeInsetsDirectional.only(
                        start: indent ? 18 : 0,
                      ),
                      padding: EdgeInsetsDirectional.only(
                        start: indent ? 28 : 0,
                      ),
                      decoration: indent
                          ? BoxDecoration(
                              border: BorderDirectional(
                                start: BorderSide(
                                  color: highlighted
                                      ? c.primary
                                      : c.outlineVariant,
                                  width: 2,
                                ),
                              ),
                            )
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (original != null &&
                              from != null &&
                              onReveal != null)
                            _ReplyReference(
                              key: ValueKey('source-${post.id}'),
                              author: from.name,
                              source: original,
                              onTap: () => onReveal!(original.id),
                            ),
                          content,
                          if (canAppreciate || onReply != null)
                            Wrap(
                              spacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (canAppreciate) impact,
                                if (onReply != null)
                                  TextButton.icon(
                                    key: ValueKey('reply-to-${post.id}'),
                                    onPressed: onReply,
                                    icon: const Icon(
                                      Icons.reply_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      context.tr('ردّ'),
                                      semanticsLabel: context.tr(
                                        'ردّ على {0}',
                                        [author.name],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    final featuredReply = continuous && previewReply
        ? _readerReply(board, post)
        : null;
    final inset = mobile ? 16.0 : 22.0;
    final padding = EdgeInsets.fromLTRB(
      inset,
      continuous ? 12 : 15,
      inset,
      featuredReply == null ? 5 : 15,
    );
    final article = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (continuous) ...[
          _PostContext(post),
          const SizedBox(height: 6),
          content,
          heading,
        ] else ...[
          heading,
          const SizedBox(height: 9),
          content,
          const SizedBox(height: 8),
        ],
        LayoutBuilder(
          builder: (context, bounds) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            // Keep the tap targets available before allocating space for faces.
            final selected = board.myImpacts.containsKey(impact.target.key);
            final spacing = !mobile
                ? 24.0
                : quickReply
                ? (selected ? 4.0 : 8.0)
                : 14.0;
            final room =
                bounds.maxWidth -
                (canAppreciate ? (selected ? 135 : 64) * scale + 36 : 0) -
                55 * scale -
                76 -
                spacing -
                (quickReply ? 48 : 0);
            final showReplyLabel = quickReply && room >= 98 && scale <= 1.15;
            final faceRoom = room - (showReplyLabel ? 28 : 0);
            final maxFaces = faceRoom >= 70
                ? 3
                : faceRoom >= 54
                ? 2
                : faceRoom >= 37
                ? 1
                : 0;
            return Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: spacing,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (canAppreciate) impact,
                      _DiscussionLink(
                        post: post,
                        board: board,
                        maxFaces: maxFaces,
                        onTap: inThread ? onReply : open,
                      ),
                    ],
                  ),
                ),
                if (quickReply)
                  _QuickReply(
                    post: post,
                    ownerId: board.me!.id,
                    showLabel: showReplyLabel,
                  ),
                if (!reply)
                  BookmarkButton(
                    id: post.id,
                    controlKey: ValueKey('bookmark-${post.id}'),
                    offerUndo: inSaved,
                  ),
              ],
            );
          },
        ),
        if (featuredReply != null)
          _InlineReplies(
            key: ValueKey((
              board.me!.id,
              post.id,
              ref.watch(repositoryProvider),
            )),
            board: board,
            post: post,
            featured: featuredReply,
          ),
      ],
    );
    if (!continuous) return Paper(padding: padding, child: article);
    return Material(
      color: c.surface,
      child: Container(
        key: ValueKey('feed-surface-${post.id}'),
        padding: padding,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.outlineVariant)),
        ),
        child: article,
      ),
    );
  }
}

class _Byline extends ConsumerWidget {
  const _Byline({
    required this.author,
    required this.post,
    required this.isHost,
    required this.stream,
    required this.onCommunity,
    required this.mine,
  });

  final Member author;
  final Entry post;
  final bool isHost, mine, stream;
  final VoidCallback? onCommunity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final reply = post.parent != null;
    final topic = topics[post.topic]!;
    final canView = !mine && ref.watch(repositoryProvider).demo;
    final label = Text(
      author.name,
      style: TextStyle(
        fontSize: reply ? 15 : 16,
        height: 1.48,
        fontWeight: FontWeight.bold,
      ),
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final inlineTopic =
            bounds.maxWidth < 26 * MediaQuery.textScalerOf(context).scale(14);
        final kind = post.kind == 'ask'
            ? context.tr('سؤال')
            : context.tr('حكاية');
        return Row(
          children: [
            _AuthorPortrait(author: author, post: post, interactive: canView),
            const SizedBox(width: 4),
            Expanded(
              child: stream
                  ? _StreamByline(post: post, author: author, canView: canView)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (canView)
                          Semantics(
                            button: true,
                            hint: context.tr('افتح «مشاركات وردود»'),
                            child: InkWell(
                              key: ValueKey('author-name-${post.id}'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => showAuthor(context, author.id),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(child: label),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 12,
                                      color: c.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else
                          label,
                        DefaultTextStyle.merge(
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            fontSize: 13,
                            height: 1.6,
                          ),
                          child: Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (post.intent case final intent?)
                                IntentLabel(intent),
                              if (isHost)
                                Text(
                                  context.tr('صاحب النقاش'),
                                  style: TextStyle(
                                    color: c.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              if (!reply)
                                Text(
                                  inlineTopic
                                      ? context.tr('{0} في {1}', [
                                          kind,
                                          topic.label,
                                        ])
                                      : kind,
                                  style: TextStyle(
                                    color: inlineTopic
                                        ? topicInk(context, topic)
                                        : c.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              Text(
                                (!reply || isHost)
                                    ? '·  ${elapsed(post.created)}'
                                    : elapsed(post.created),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            if (!stream && !reply && !inlineTopic) ...[
              const SizedBox(width: 8),
              TopicPill(post.topic),
            ],
            if (mine)
              WithdrawEntryButton(entry: post)
            else
              PopupMenuButton<String>(
                tooltip: context.tr('خيارات المشاركة'),
                icon: Icon(Icons.more_horiz_rounded, color: c.onSurfaceVariant),
                onSelected: (action) async {
                  if (action == 'community') {
                    onCommunity?.call();
                    return;
                  }
                  if (action == 'report') {
                    await showPostReport(context, post, author);
                  } else if (action == 'block') {
                    await changeBlock(context, ref, author);
                  }
                },
                itemBuilder: (_) => [
                  for (final (value, label, icon) in [
                    if (onCommunity != null)
                      (
                        'community',
                        context.tr('افتح مجتمع {0}', [topic.label]),
                        topic.icon,
                      ),
                    (
                      'report',
                      context.tr('إبلاغ'),
                      Icons.outlined_flag_rounded,
                    ),
                    ('block', context.tr('حظر الشخصية'), Icons.block_rounded),
                  ])
                    PopupMenuItem(
                      key: value == 'community'
                          ? ValueKey('post-community-${post.id}')
                          : null,
                      value: value,
                      child: Row(
                        children: [
                          Icon(icon, size: 20, color: c.onSurfaceVariant),
                          const SizedBox(width: 10),
                          Flexible(child: Text(label)),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _EntryText extends StatelessWidget {
  const _EntryText(this.post, {required this.avatar, required this.onOpen});
  final int avatar;

  final Entry post;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => ReadingBody(
    entry: post,
    builder: (value, expanded) => _content(context, value, expanded),
  );

  Widget _content(BuildContext context, String value, bool expanded) {
    final c = Theme.of(context).colorScheme;
    final reply = post.parent != null;
    final line = value.indexOf('\n');
    final hasTitle = !reply && line > 0 && line <= 100;
    final short = !reply && (hasTitle || value.length < 90);
    final body = hasTitle ? value.substring(line).trim() : value;
    final preview = onOpen != null;
    final truncate = preview && !expanded;
    final text = post.illustrated && !reply
        ? PostArtwork.fromText(
            key: ValueKey('post-art-${post.id}'),
            avatar: avatar,
            topic: post.topic,
            text: value,
            maxBodyLines: truncate ? 5 : null,
            compact: preview,
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (short)
                Semantics(
                  header: true,
                  child: Text(
                    hasTitle ? value.substring(0, line) : body,
                    style: TextStyle(
                      fontSize: preview ? 17 : 20,
                      fontWeight: FontWeight.bold,
                      height: 1.55,
                    ),
                  ),
                ),
              if (!short || hasTitle) ...[
                if (short) const SizedBox(height: 4),
                Text(
                  body,
                  maxLines: truncate ? 5 : null,
                  overflow: truncate ? TextOverflow.ellipsis : null,
                  style: TextStyle(
                    fontSize: 16,
                    height: preview ? 1.63 : 1.72,
                    color: Color.lerp(c.onSurface, c.onSurfaceVariant, .16),
                  ),
                ),
              ],
            ],
          );
    if (!preview) return text;
    return Semantics(
      hint: context.tr('افتح النقاش'),
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: text,
          ),
        ),
      ),
    );
  }
}
