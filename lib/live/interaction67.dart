part of 'network.dart';

/// The cues below are writing aids, not automatic public statements, badges
/// or extra reactions. Only the author's words and chosen wire style are sent.
enum _ReplyCue {
  empathize(Expression.understood, ReplyStyle.support),
  respect(Expression.respect),
  insight(Expression.perspective),
  same(Expression.same),
  disagree(Expression.disagree, ReplyStyle.disagree),
  learn(Expression.learn),
  apologize(Expression.apologize);

  const _ReplyCue(this.gesture, [this.style]);
  final Expression gesture;
  final ReplyStyle? style;
  String label(BuildContext context) => switch (this) {
    empathize => context.tr('حاسس بيك'),
    respect => context.tr('احترمت تصرّفك'),
    insight => context.tr('فتّحت عيني'),
    same => context.tr('كنت هعمل زيك'),
    disagree => context.tr('مختلف معاك'),
    learn => context.tr('اتعلّمت منك'),
    apologize => context.tr('حقك عليّا'),
  };
  String question(BuildContext context) => switch (this) {
    empathize => context.tr(
      'إيه اللي لمسك في كلامه؟ اسمعه من غير ما تحاول تصلّح كل حاجة.',
    ),
    respect => context.tr('أنهي تصرّف وقفت عنده؟ وليه احترمته؟'),
    insight => context.tr('كنت شايف الموقف إزاي؟ وإيه اللي بقيت شايفه دلوقتي؟'),
    same => context.tr('إيه اللي كان هيخلّيك تاخد نفس القرار؟'),
    disagree => context.tr(
      'في إيه اتفقتوا؟ وإيه اللي كنت هتعمله بطريقة مختلفة؟',
    ),
    learn => context.tr('إيه اللي اتعلّمته وهتجرّبه في موقف تاني؟'),
    apologize => context.tr(
      'إيه اللي عملته وضايقه؟ هتصلّح ده إزاي من غير ما تطلب منه يسامحك؟',
    ),
  };
  bool allows(Community board, Entry e) {
    if (!_circleIndex(board).visible(e.id) || !_canDiscussWith(board, e)) {
      return false;
    }
    final listening =
        board.entries[e.parent ?? e.id]?.intent == PostIntent.listen;
    return !listening ||
        this == empathize ||
        this == respect ||
        this == apologize;
  }
}

/// Private appreciations live in the row above. These shortcuts always open a
/// writer or navigate to an existing conversation. No action publishes on tap.
class _ResponseTray extends StatelessWidget {
  const _ResponseTray(
    this.state,
    this.entry,
    this.heard, {
    required this.includeCircle,
    required this.includeOpinions,
  });
  final LiveState state;
  final Entry entry;
  final Heard? heard;
  final bool includeCircle, includeOpinions;
  @override
  Widget build(BuildContext context) {
    final b = state.board!;
    final id = entry.id;
    final c = Theme.of(context).colorScheme;
    final cues = _ReplyCue.values.where((cue) => cue.allows(b, entry));
    final ask =
        b.entries[entry.parent ?? entry.id]?.intent != PostIntent.listen &&
        _canCheckIn(b, entry, CheckIn.ask);
    final shortcuts = <Widget>[];
    Widget action(
      String key,
      String value,
      String label, {
      IconData? icon,
      Expression? gesture,
      bool toned = false,
    }) {
      return TextButton(
        key: ValueKey(key),
        style: TextButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.padded,
          minimumSize: const Size(48, 44),
          foregroundColor: toned ? c.onSurface : c.primary,
          backgroundColor: toned ? c.surfaceContainerLow : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 11, 6),
        ),
        onPressed: state.busy || state.offline
            ? null
            : () => closePage(context, value),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (gesture != null) ExpressionFace(gesture, size: 36),
            if (icon != null) Icon(icon, color: c.primary, size: 19),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (includeOpinions && _opinionIndex(b).canInvite(id)) {
      shortcuts.add(
        action(
          'opinion-react-$id',
          'opinions',
          context.tr('أكتر من رأي'),
          icon: Icons.forum_outlined,
        ),
      );
    }
    if (includeCircle && _canDiscover(b, entry)) {
      shortcuts.add(
        action(
          'circle-react-$id',
          'circle',
          context.tr('شوفه في موقف تاني'),
          icon: Icons.auto_stories_outlined,
        ),
      );
    }
    if (heard case final option?) {
      shortcuts.add(
        action(
          'heard-react-$id',
          option.wire,
          option.label,
          icon: Icons.hearing_outlined,
        ),
      );
    }
    if (_canVoice(b, entry)) {
      shortcuts.add(
        action(
          'voice-react-$id',
          'voice',
          context.tr('هتقول إيه؟'),
          icon: Icons.chat_bubble_outline_rounded,
        ),
      );
    }
    if (_canPassage(b, entry)) {
      shortcuts.add(
        action(
          'passage-react-$id',
          'passage',
          context.tr('ردّ على جملة'),
          icon: Icons.format_quote_rounded,
        ),
      );
    }
    if (_canGround(b, entry, Ground.split) ||
        _canGround(b, entry, Ground.follow)) {
      shortcuts.add(
        action(
          'ground-react-$id',
          'ground',
          entry.ground == Ground.split
              ? Ground.follow.label
              : Ground.split.label,
          icon: Icons.compare_arrows_rounded,
        ),
      );
    }
    if (ask) {
      final later = state.later.contains(id);
      shortcuts.add(
        action(
          'care-react-later-$id',
          'careLater',
          later ? context.tr('شيل من «أسأل بعدين»') : context.tr('أسأل بعدين'),
          icon: later ? Icons.check_circle_rounded : Icons.schedule_outlined,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cues.isNotEmpty || ask) ...[
          const Divider(height: 24),
          Text(
            context.tr('ردّ بكلامك'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            context.tr(
              'اختار بداية واكتب ردّك. هيظهر في النقاش بعد المعاينة والنشر.',
            ),
            style: TextStyle(
              color: c.onSurfaceVariant,
              fontSize: 14,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              for (final cue in cues)
                action(
                  'reply-cue-${cue.name}-$id',
                  'cue/${cue.name}',
                  cue.label(context),
                  gesture: cue.gesture,
                  toned: true,
                ),
              if (ask)
                action(
                  'care-react-$id',
                  'careAsk',
                  CheckIn.ask.label,
                  gesture: Expression.wave,
                  toned: true,
                ),
            ],
          ),
        ],
        if (shortcuts.isNotEmpty) ...[
          const Divider(height: 20),
          Wrap(spacing: 6, children: shortcuts),
        ],
      ],
    );
  }
}

/// Narrative starters are never copied into the published text. The stored
/// intent describes the type of response the author wants and is editable.
enum _StoryStart {
  free(2),
  vent(4, PostIntent.listen),
  place(5),
  regret(6, PostIntent.confession),
  secret(7, PostIntent.kindness),
  today(3, PostIntent.today),
  opinion(2, PostIntent.perspective),
  dilemma(1, PostIntent.advice),
  thanks(0),
  later(5);

  const _StoryStart(this.pose, [this.intent]);
  final int pose;
  final PostIntent? intent;
  String label(BuildContext context) => switch (this) {
    free => context.tr('اكتب بطريقتك'),
    vent => context.tr('فضفضة'),
    place => context.tr('لو مكاني؟'),
    regret => context.tr('أعترف إني غلطت'),
    secret => context.tr('سر صغير'),
    today => context.tr('حصل معايا النهارده'),
    opinion => context.tr('وجهة نظر'),
    dilemma => context.tr('موقف أخلاقي'),
    thanks => context.tr('رسالة شكر'),
    later => context.tr('وبعدين؟'),
  };
  String question(BuildContext context) => switch (this) {
    free => context.tr('إيه اللي شاغلك؟'),
    vent => context.tr('إيه اللي نفسك حد يسمعه منك من غير نصيحة؟'),
    place => context.tr('محتار بين إيه وإيه؟ وإيه اللي مصعّب عليك القرار؟'),
    regret => context.tr('إيه اللي غلطت فيه؟ وحاولت تصلّحه إزاي؟'),
    secret => context.tr(
      'ده منشور ظاهر للكل. احكي من غير أسماء أو تفاصيل تكشفك.',
    ),
    today => context.tr('إيه اللي حصل النهارده؟ وإيه اللي عملته وقتها؟'),
    opinion => context.tr('إيه رأيك؟ وأنهي تجربة خلّتك تفكّر كده؟'),
    dilemma => context.tr(
      'أنهي اختيارين كانوا صعبين عليك؟ مين هيتأثّر بكل اختيار؟',
    ),
    thanks => context.tr(
      'إيه اللي عمله حد عشانك ولسه فاكره؟ قوله شكرًا من غير ما تذكر اسمه.',
    ),
    later => context.tr('إيه اللي حصل بعد كده؟'),
  };
}

Future<_StoryStart?> _chooseStart67(
  BuildContext context, {
  required bool allowUpdate,
  _StoryStart? current,
}) => showPageSheet<_StoryStart>(
  context: context,
  constraints: const BoxConstraints(maxWidth: 540),
  builder: (ctx) {
    final c = Theme.of(ctx).colorScheme;
    const quick = {
      _StoryStart.vent,
      _StoryStart.place,
      _StoryStart.today,
      _StoryStart.opinion,
    };
    bool expanded = current != null && !quick.contains(current);
    return StatefulBuilder(
      builder: (context, update) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      ctx.tr('تحب تحكي إيه؟'),
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('post-start-close'),
                    onPressed: () => closePage<_StoryStart>(ctx),
                    tooltip: ctx.tr('إغلاق'),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const ValueKey('post-start-free'),
                onPressed: () => closePage(ctx, _StoryStart.free),
                icon: const Icon(Icons.edit_outlined, size: 20),
                label: Text(_StoryStart.free.label(ctx)),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, box) {
                  final cols =
                      box.maxWidth >=
                          MediaQuery.textScalerOf(context).scale(282)
                      ? 2
                      : 1;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final choice in _StoryStart.values.skip(1))
                        if ((expanded || quick.contains(choice)) &&
                            (choice != _StoryStart.later || allowUpdate))
                          SizedBox(
                            width: choice == _StoryStart.later
                                ? box.maxWidth
                                : (box.maxWidth - (cols - 1) * 8) / cols,
                            child: TextButton(
                              key: ValueKey('post-start-${choice.name}'),
                              onPressed: () => closePage(ctx, choice),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(50, 64),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                backgroundColor: choice == current
                                    ? c.primaryContainer
                                    : c.surfaceContainerLow,
                                foregroundColor: choice == current
                                    ? c.onPrimaryContainer
                                    : c.onSurface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Row(
                                children: [
                                  CharacterPose(
                                    index: choice.pose,
                                    size: 36,
                                    fallback: choice.label(ctx),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      choice.label(ctx),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                  if (choice == _StoryStart.later)
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 20,
                                    ),
                                ],
                              ),
                            ),
                          ),
                    ],
                  );
                },
              ),
              TextButton.icon(
                key: const ValueKey('post-more94'),
                onPressed: () => update(() => expanded = !expanded),
                icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
                label: Text(
                  expanded ? ctx.tr('عرض أقل') : ctx.tr('عرض المزيد'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  },
);

Future<void> _createPost67(BuildContext context, {String? topic}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  if (!_scopeCommunity72(scope)) {
    return _composeLive(context, topic: topic);
  }
  final state = scope.read(liveProvider);
  final board = state.board;
  final viewer = state.me?.id;
  if (board == null || viewer == null || state.offline || state.busy) return;
  final hasStory = board.threads.any(
    (e) => e.authorId == viewer && _circleIndex(board).visible(e.id),
  );
  final start = await _chooseStart67(context, allowUpdate: hasStory);
  if (!context.mounted ||
      start == null ||
      scope.read(liveProvider).me?.id != viewer) {
    return;
  }
  if (start != _StoryStart.later) {
    return _composeLive(context, topic: topic, storyStart: start);
  }
  final origin = await showPageSheet<Entry>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 540),
    builder: (ctx) => Consumer(
      builder: (context, ref, _) {
        final s = ref.watch(liveProvider);
        final b = s.board;
        if (b == null || s.me?.id != viewer) return const SizedBox.shrink();
        final own =
            b.threads
                .where(
                  (e) => e.authorId == viewer && _circleIndex(b).visible(e.id),
                )
                .toList()
              ..sort(_byNewest);
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('اختار موقف تحكي اللي حصل بعده'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('إغلاق'),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => closePage<Entry>(context),
                    ),
                  ],
                ),
                if (own.isEmpty) Text(context.tr('المشاركة دي مبقتش متاحة.')),
                for (final root in own)
                  ListTile(
                    key: ValueKey('post-update-${root.id}'),
                    title: Text(
                      root.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textDirection: contentDirection(root.body, null),
                    ),
                    trailing: const Icon(Icons.arrow_forward_rounded),
                    onTap: () => closePage(context, root),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (!context.mounted || origin == null) return;
  final latest = scope.read(liveProvider);
  final b = latest.board;
  if (b == null ||
      latest.me?.id != viewer ||
      !_circleAnchorMatches(b, origin)) {
    return;
  }
  await _composeLive(context, parent: origin.id, outcome: true);
}

// A private, draft-only reminder. Possible names are never uploaded or
// extracted. Existing contact and abuse rules still run before preview.
final _identityWords67 = RegExp(
  r'(?:^|\s)(?:اسمي الحقيقي|إسمي الحقيقي|اسمي بالكامل|عنواني|عنوان البيت|عنوان الشغل|ساكن في شارع|ساكنة في شارع|رقم بيتي|رقم بطاقتي|my (?:full name|real name|address) is)\s*[:،-]?\s+\S+',
  caseSensitive: false,
);
String? _draftNotice67(BuildContext context, String body) {
  if (body.isEmpty || body.runes.length > 1200) return null;
  try {
    screenDemoText(body);
  } on CommunityError catch (e) {
    if (e.code == 'gh_contact' || e.code == 'gh_abuse') return errorText(e);
  }
  return _identityWords67.hasMatch(body)
      ? context.tr(
          'راجع الكلام قبل النشر. شيل أي اسم حقيقي أو عنوان يعرّفك أو يعرّف غيرك.',
        )
      : null;
}
