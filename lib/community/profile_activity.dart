part of 'profile.dart';

/// Only the current member's visible contributions are counted. Replies
/// disappear along with a hidden or blocked parent discussion.
class _ProfileActivity extends ConsumerStatefulWidget {
  const _ProfileActivity({
    super.key,
    required this.me,
    required this.board,
    required this.onPrivacy,
  });

  final Member me;
  final Community board;
  final VoidCallback onPrivacy;

  @override
  ConsumerState<_ProfileActivity> createState() => _ProfileActivityState();
}

class _ProfileActivityState extends ConsumerState<_ProfileActivity> {
  bool replies = false;
  int limit = 3;

  void select(bool next) => setState(() {
    replies = next;
    limit = 3;
  });

  Future<void> communities() async {
    final counts = widget.board.topicCounts;
    if (await manageTopics(context, counts) && mounted) {
      ref
          .read(navigationProvider.notifier)
          .showFeed(following: ref.read(followedProvider).isNotEmpty);
    }
  }

  @override
  Widget build(BuildContext context) {
    final board = widget.board;
    final mine = _Contributions(board);
    final entries = replies ? mine.replies : mine.posts;
    final repository = ref.watch(repositoryProvider);
    final recent =
        repository.demo &&
            mine.replies.isNotEmpty &&
            identical(board, ref.watch(communityProvider).asData?.value)
        ? encountersFor(board, widget.me.id).firstOrNull
        : null;
    final followed = ref.watch(
      followedProvider.select((value) => value.length),
    );
    final c = Theme.of(context).colorScheme;
    return Paper(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(21),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _IdentityCover(widget.me, onPrivacy: widget.onPrivacy),
            if (recent != null)
              _MyEncounters(
                prompt: recent.prompt,
                onOpen: () async {
                  if (!identical(repository, ref.read(repositoryProvider)) ||
                      !identical(
                        board,
                        ref.read(communityProvider).asData?.value,
                      )) {
                    return;
                  }
                  await showEncounters(context, memberId: widget.me.id);
                },
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                _Counter(
                  'posts',
                  context.tr('منشوراتي'),
                  mine.posts.length,
                  selected: !replies,
                  onTap: () => select(false),
                ),
                _Counter(
                  'replies',
                  context.tr('ردودي'),
                  mine.replies.length,
                  selected: replies,
                  onTap: () => select(true),
                ),
                _Counter(
                  'communities',
                  context.tr('مجتمعاتي'),
                  followed,
                  onTap: communities,
                ),
              ],
            ),
            const Divider(),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                child: Column(
                  spacing: 8,
                  children: [
                    Text(
                      !replies
                          ? context.tr('عندك سؤال أو حكاية تحب تشاركها؟')
                          : repository.demo
                          ? context.tr(
                              'جرّب تقرأ حكاية وتسأل عن تفصيلة لفتت نظرك.',
                            )
                          : context.tr('ردودك في النقاشات المتاحة هتظهر هنا.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
                    ),
                    FilledButton.tonalIcon(
                      key: const ValueKey('profile-start'),
                      onPressed: replies
                          ? () =>
                                ref.read(navigationProvider.notifier).showFeed()
                          : () => compose(context),
                      icon: Icon(
                        replies ? Icons.forum_outlined : Icons.edit_outlined,
                        size: 19,
                      ),
                      label: Text(
                        replies
                            ? context.tr('استكشف النقاشات')
                            : context.tr('اكتب منشور'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            for (final (index, entry) in entries.take(limit).indexed) ...[
              if (index > 0) const Divider(indent: 16, endIndent: 16),
              _Preview(entry: entry, board: board, member: widget.me),
            ],
            if (entries.length > limit)
              TextButton(
                onPressed: () => setState(() => limit += 5),
                child: Text(
                  replies
                      ? context.tr('ردود أقدم')
                      : context.tr('منشورات أقدم'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MyEncounters extends StatelessWidget {
  const _MyEncounters({required this.prompt, required this.onOpen});

  final Entry prompt;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: TextButton(
        key: const ValueKey('profile-encounters'),
        onPressed: onOpen,
        style: TextButton.styleFrom(
          backgroundColor: c.primaryContainer.withValues(alpha: .45),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          spacing: 10,
          children: [
            const Icon(Icons.forum_outlined, size: 22),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.tr('ردودي في سياقها'),
                    style: TextStyle(
                      color: c.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      height: 1.5,
                    ),
                  ),
                  ReadingBody(
                    entry: prompt,
                    compact: true,
                    builder: (text, _) => Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        fontSize: 14,
                        fontWeight: FontWeight.normal,
                        height: 1.55,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, size: 19),
          ],
        ),
      ),
    );
  }
}

class _IdentityCover extends ConsumerWidget {
  const _IdentityCover(this.me, {required this.onPrivacy});
  final Member me;
  final VoidCallback onPrivacy;

  // Only split a number already included in the visible pseudonym. Account
  // identifiers and storage keys never become public handles.
  static final suffix = RegExp(r'\s+([0-9٠-٩۰-۹]+)$');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(privateSpaceEnabled);
    final look = enabled ? ref.watch(lookProvider) : originalLook;
    final c = Theme.of(context).colorScheme;
    final joined = MaterialLocalizations.of(
      context,
    ).formatMonthYear(me.since.toLocal());
    final tag = suffix.firstMatch(me.name)?.group(1);
    return LayoutBuilder(
      builder: (context, box) {
        final narrow = box.maxWidth < 350;
        final size = narrow ? 60.0 : 68.0;
        final inset = narrow ? 12.0 : 18.0;
        final coverHeight = (box.maxWidth * .29).clamp(105.0, 130.0).toDouble();
        final textSize = MediaQuery.textScalerOf(context).scale(14);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                SizedBox(
                  height: coverHeight,
                  width: double.infinity,
                  child: CoverArt(look.palette),
                ),
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: Material(
                    color: c.surface.withValues(alpha: .96),
                    shape: const StadiumBorder(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: const ValueKey('profile-privacy'),
                          tooltip: context.tr('الظهور والخصوصية'),
                          onPressed: onPrivacy,
                          icon: Icon(
                            Icons.shield_outlined,
                            color: c.onSurface,
                            size: 21,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 18,
                          color: c.outlineVariant,
                        ),
                        const AppearanceMenu(),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: inset - 4,
                    end: 10,
                    top: coverHeight - size * .55,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DecoratedBox(
                        key: const ValueKey('profile-portrait'),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.surface,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: PersonaAvatar(index: me.avatar, size: size),
                        ),
                      ),
                      if (enabled) ...[
                        const SizedBox(width: 4),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(top: size * .55 + 4),
                            child: TextButtonTheme(
                              data: TextButtonThemeData(
                                style: TextButton.styleFrom(
                                  foregroundColor: c.onSurface,
                                  backgroundColor: c.surfaceContainerLow,
                                  minimumSize: const Size(48, 48),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: narrow ? 5 : 9,
                                  ),
                                  shape: const StadiumBorder(),
                                  textStyle: Theme.of(context)
                                      .textTheme
                                      .labelLarge!
                                      .copyWith(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                ),
                              ),
                              child: Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 6,
                                runSpacing: 5,
                                children: const [
                                  PrivateAction(notebook: false),
                                  PrivateAction(notebook: true),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(inset, 5, inset, 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 9,
                    runSpacing: 3,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          me.name.replaceFirst(suffix, ''),
                          style: TextStyle(
                            fontSize: narrow ? 22 : 24,
                            height: 1.5,
                            fontWeight: FontWeight.w700,
                            color: c.onSurface,
                          ),
                        ),
                      ),
                      if (tag != null)
                        Text(
                          '#$tag',
                          key: const ValueKey('profile-public-tag'),
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 15,
                            color: c.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      if (look.mood != Mood.none)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: look.palette.color,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            child: MoodLabel(look.mood),
                          ),
                        ),
                    ],
                  ),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        size: textSize + 2,
                        color: c.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          context.tr('في غريب من {0}', [joined]),
                          style: TextStyle(
                            fontSize: 13,
                            color: c.onSurfaceVariant,
                            height: 1.65,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      _HistoryButton(owner: me.id),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter(
    this.id,
    this.label,
    this.value, {
    this.selected,
    required this.onTap,
  });
  final String id, label;
  final int value;
  final bool? selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final active = selected == true;
    final number = MaterialLocalizations.of(context).formatDecimal(value);
    final ink = active ? c.primary : c.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          key: ValueKey('profile-$id'),
          onTap: onTap,
          child: Container(
            alignment: Alignment.center,
            constraints: const BoxConstraints(minHeight: 50),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: active ? ink : Colors.transparent,
                  width: 2.5,
                ),
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 3),
            child: Wrap(
              spacing: 6,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: ink,
                    fontWeight: active ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: active ? c.primaryContainer : c.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    number,
                    style: TextStyle(
                      fontSize: 13,
                      color: active ? c.onPrimaryContainer : c.onSurfaceVariant,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// All text and counts come from the member's currently visible board.
class _Preview extends ConsumerWidget {
  const _Preview({
    required this.entry,
    required this.board,
    required this.member,
    this.showContext = false,
  });
  final Entry entry;
  final Community board;
  final Member member;
  final bool showContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(repositoryProvider);
    final c = Theme.of(context).colorScheme;
    final topic = topics[entry.topic];
    final parent = board.entries[entry.parent];
    final author = board.members[parent?.authorId];
    final replyCount = board.replies[entry.id]?.length ?? 0;
    final meta = TextStyle(
      color: c.onSurfaceVariant,
      fontSize: 13,
      height: 1.55,
    );
    return Semantics(
      button: true,
      child: InkWell(
        key: ValueKey('profile-entry-${entry.id}'),
        onTap: () {
          if (!identical(repository, ref.read(repositoryProvider)) ||
              ref.read(communityProvider).asData?.value.me?.id != member.id) {
            return;
          }
          ThreadPage.openEntry(context, entry);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PersonaAvatar(index: member.avatar, size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              member.name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(elapsed(entry.created), style: meta),
                          ],
                        ),
                        if (author != null)
                          Text(
                            context.tr('ردّ على {0}', [author.name]),
                            style: meta,
                          )
                        else if (topic != null)
                          Text(
                            context.tr('{0} في {1}', [
                              entry.kind == 'story'
                                  ? context.tr('حكاية')
                                  : context.tr('سؤال'),
                              topic.label,
                            ]),
                            style: meta.copyWith(
                              color: topicInk(context, topic),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              ReadingBody(
                entry: entry,
                builder: (value, expanded) => entry.illustrated
                    ? PostArtwork.fromText(
                        avatar: member.avatar,
                        topic: entry.topic,
                        text: value,
                        maxBodyLines: expanded ? null : 5,
                      )
                    : Text(
                        value,
                        maxLines: expanded ? null : 5,
                        overflow: expanded ? null : TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, height: 1.7),
                      ),
              ),
              if (showContext && parent != null) ...[
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: c.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: ReadingBody(
                    entry: parent,
                    compact: true,
                    builder: (value, _) => Text(
                      value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: meta.copyWith(fontSize: 14),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.mode_comment_outlined,
                    size: 17,
                    color: c.onSurfaceVariant,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      entry.parent == null
                          ? context.tr('الردود  {0}', [
                              MaterialLocalizations.of(
                                context,
                              ).formatDecimal(replyCount),
                            ])
                          : context.tr('افتح النقاش'),
                      style: meta.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: c.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
