part of 'network.dart';

enum _PortraitSection {
  stories,
  conflict,
  support,
  repair,
  people,
  impact,
  changes,
  together;

  String title(BuildContext context, bool self) => switch (this) {
    stories => self ? context.tr('حكايتي') : context.tr('حكايته'),
    conflict => context.tr('وقت الاختلاف'),
    support => context.tr('وقت الشدة'),
    repair => context.tr('تصليح الموقف'),
    people => context.tr('مع الناس'),
    impact => self ? context.tr('أثر كلامي') : context.tr('أثر كلامه'),
    changes => self ? context.tr('اتغيّرت إزاي؟') : context.tr('اتغيّر إزاي؟'),
    together => context.tr('بينكم'),
  };
}

/// Every example has a single focal contribution by this profile. The words
/// before and after it are context, never evidence of a trait or endorsement.
class _PortraitExample {
  const _PortraitExample(
    this.own, {
    this.earlier,
    this.before,
    this.after,
    this.returned,
    this.personal,
  });
  final Entry own;
  final Entry? earlier, before, after, returned;
  final _PersonalTurn? personal;
}

/// No alias, engagement counters, DMs or private reactions enter this reader.
/// Regenerate the shelves from the current visibility projection on change.
class _PortraitReader {
  final replies = <Entry>[];
  late final List<_PortraitPath70> paths;
  late final List<_PortraitPair71> pairs;
  final groups = <_PortraitSection, List<_PortraitExample>>{};
  _PortraitReader(Community board, String person) {
    final index = _circleIndex(board);
    final recorded = <(_PortraitSection, String)>{};
    void add(
      _PortraitSection section,
      Entry own, {
      Entry? earlier,
      Entry? before,
      Entry? after,
      Entry? returned,
      _PersonalTurn? personal,
    }) {
      if (own.authorId != person ||
          !index.visible(own.id) ||
          earlier != null && !index.visible(earlier.id) ||
          returned != null && !index.visible(returned.id) ||
          before != null && !index.visible(before.id) ||
          after != null && !index.visible(after.id) ||
          !recorded.add((section, own.id))) {
        return;
      }
      (groups[section] ??= []).add(
        _PortraitExample(
          own,
          earlier: earlier,
          before: before,
          after: after,
          returned: returned,
          personal: personal,
        ),
      );
    }

    // Start with a real two-sided conversation. Keep the origin of each
    // direct response, even when that origin was itself a comment.
    final samples = portraitFor(board, person);
    final continued = portraitContinuations(board, samples);
    for (final row in samples) {
      if (continued.containsKey(row.response.id)) {
        add(
          _PortraitSection.stories,
          row.response,
          before: row.prompt,
          after: row.followUp,
          returned: continued[row.response.id],
        );
      }
    }
    for (final post in board.threads) {
      if (post.authorId == person) {
        add(
          _PortraitSection.stories,
          post,
          before: board.entries[post.quoteId],
        );
      }
    }
    for (final row in samples) {
      add(
        _PortraitSection.stories,
        row.response,
        before: row.prompt,
        after: row.followUp,
      );
    }

    for (final row in _personalTurns(board, person)) {
      final care = row.care;
      final ground = row.ground;
      if (care != null) {
        if (row.own.id == care.question.id) {
          add(
            _PortraitSection.support,
            row.own,
            before: care.source,
            after: care.update,
          );
        }
        add(
          _PortraitSection.people,
          row.own,
          before: care.source,
          after: care.update,
          personal: row,
        );
      } else if (ground != null) {
        add(
          _PortraitSection.people,
          row.own,
          before: ground.source,
          after: ground.follow,
          personal: row,
        );
        add(
          _PortraitSection.conflict,
          row.own,
          before: ground.source,
          after: ground.follow,
          personal: row,
        );
      }
    }
    for (final row in samples) {
      if (continued[row.response.id] case final next?) {
        add(_PortraitSection.people, next, before: row.followUp);
      }
    }
    final responses = _publicReplies(board);
    // A result only belongs to the person originally addressed by this
    // exact reply. Ignore later comments from anyone else in the thread.
    final answers = <String, Entry>{};
    for (final row in responses) {
      final prompt = index.contextFor(row.prompt);
      if (row.prompt.authorId == person &&
          prompt?.authorId == row.response.authorId &&
          index.visible(row.response.id)) {
        answers.putIfAbsent(row.prompt.id, () => row.response);
      }
    }
    for (final row in responses) {
      final own = row.response;
      if (own.authorId != person || !index.visible(own.id)) continue;
      replies.add(own);
      if (own.replyStyle == ReplyStyle.disagree ||
          row.prompt.replyStyle == ReplyStyle.disagree) {
        add(
          _PortraitSection.conflict,
          own,
          before: row.prompt,
          after: answers[own.id],
        );
      }
      if (own.replyStyle == ReplyStyle.support) {
        add(
          _PortraitSection.support,
          own,
          before: row.prompt,
          after: answers[own.id],
        );
      }
      if (own.replyStyle == ReplyStyle.support ||
          own.understanding == Understanding.check) {
        add(
          _PortraitSection.people,
          own,
          before: row.prompt,
          after: answers[own.id],
        );
      }
      if (own.replyStyle == ReplyStyle.rethink) {
        add(
          _PortraitSection.changes,
          own,
          before: row.prompt,
          after: answers[own.id],
        );
      }
    }
    paths = _portraitPaths70(board, person, replies);
    pairs = _portraitPairs71(board, replies, answers);
    for (final story in _effectIndex(board).all) {
      final prompt = index.contextFor(story.target);
      add(
        _PortraitSection.impact,
        story.target,
        before: prompt,
        after: story.reply,
      );
      if (story.kind == ImpactKind.support) {
        add(
          _PortraitSection.support,
          story.target,
          before: prompt,
          after: story.reply,
        );
      }
    }
    for (final row in _outcomes(board)) {
      if (row.source case final source?) {
        add(
          _PortraitSection.impact,
          source,
          before: index.contextFor(source),
          after: row.update,
        );
      }
      if (row.update.outcome == Outcome.repaired) {
        add(
          _PortraitSection.repair,
          row.update,
          earlier: row.source == null ? null : row.root,
          before: row.source ?? row.root,
        );
      }
      if (row.update.outcome == Outcome.changed ||
          row.update.outcome == Outcome.repaired) {
        add(
          _PortraitSection.changes,
          row.update,
          before: row.source ?? row.root,
        );
      }
    }
    for (final row in _practiceStories(board)) {
      if (row.source case final source?) {
        if (source.authorId != row.story.authorId) {
          add(
            _PortraitSection.impact,
            source,
            before: index.contextFor(source),
            after: row.story,
          );
        }
        if (row.story.practice?.kind == PracticeKind.didRethink) {
          add(_PortraitSection.changes, row.story, before: source);
        }
      }
    }
    for (final row in _heardIndex(board).started) {
      if (row.again case final again?) {
        add(
          _PortraitSection.changes,
          again,
          earlier: row.peer,
          before: row.note,
        );
      }
    }
    for (final row in _sharedWith(board, person)) {
      if (row.response.authorId == person) {
        add(_PortraitSection.together, row.response, before: row.prompt);
      } else {
        add(_PortraitSection.together, row.prompt, after: row.response);
      }
    }
    for (final group in groups.entries) {
      if (group.key != _PortraitSection.stories) {
        group.value.sort((a, b) {
          if ((a.personal == null) != (b.personal == null)) {
            return a.personal == null ? 1 : -1;
          }
          return _byNewest(a.own, b.own);
        });
      }
    }
  }
}

class _PortraitOverview extends ConsumerStatefulWidget {
  const _PortraitOverview({
    super.key,
    required this.author,
    required this.board,
    required this.mutual,
    this.deep = false,
    required this.revealed,
    required this.onReveal,
    required this.initialSection,
    this.originId,
    required this.onSection,
    required this.onMessage,
  });
  final Member author;
  final Community board;
  final bool mutual, revealed;

  /// Opened from the member's own page, which already has the first steps.
  final bool deep;
  final VoidCallback onReveal, onMessage;
  final _PortraitSection? initialSection;
  final String? originId;
  final ValueChanged<_PortraitSection> onSection;

  @override
  ConsumerState<_PortraitOverview> createState() => _PortraitOverviewState();
}

class _PortraitOverviewState extends ConsumerState<_PortraitOverview> {
  String? spotlightId;
  late _PortraitSection? selected = widget.initialSection;
  String get person => widget.author.id;
  bool get self => widget.board.me?.id == person;
  late _PortraitReader reader = _PortraitReader(widget.board, person);

  @override
  void didUpdateWidget(_PortraitOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.board, oldWidget.board) ||
        oldWidget.author.id != person) {
      reader = _PortraitReader(widget.board, person);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final state = ref.watch(liveProvider);
    final enhanced = _community72(ref);
    final impact =
        reader.groups[_PortraitSection.impact] ?? const <_PortraitExample>[];
    final groups = {
      ...reader.groups,
      if (enhanced && state.post69.isNotEmpty)
        _PortraitSection.impact: _withPins69(state, person, impact),
    };
    final sections = _PortraitSection.values
        .where(
          (scope) =>
              groups[scope]?.isNotEmpty == true ||
              scope == _PortraitSection.stories && widget.originId != null,
        )
        .toList();
    final section = selected ?? sections.firstOrNull;
    if (section != null && !sections.contains(section)) sections.add(section);
    final available = groups[section] ?? const <_PortraitExample>[];
    final hidden = !widget.revealed && !self;
    final picks = _picksFor(state, person);
    final highlights = section == _PortraitSection.stories
        ? _startHere78(
            widget.board,
            person,
            widget.originId,
            _spotlights(widget.board, person, picks, reader),
            picks,
          )
        : const <_Spotlight>[];
    final independent = highlights.isEmpty
        ? const <_PortraitExample>[]
        : _otherConversations69(available, highlights, picks, widget.board);
    // Don't repeat all three highlights immediately below the same cover.
    // Keep the original text available from each slide or the full archive.
    final rows = highlights.isNotEmpty ? independent : available;
    final position = math.max(
      0,
      highlights.indexWhere((e) => e.own.id == spotlightId),
    );
    final focus = highlights.isEmpty ? null : highlights[position];
    final traceIndex = focus == null || !enhanced
        ? -1
        : reader.paths.indexWhere(
            (p) => p.lines.any((e) => e.id == focus.own.id),
          );
    void open() {
      if (focus == null || !canOpenPage(context)) return;
      final now = ref.read(liveProvider);
      final board = now.board;
      final own = focus.own;
      if (board == null ||
          now.me?.id != widget.board.me?.id ||
          !identical(board.entries[own.id], own) ||
          !_circleIndex(board).visible(own.id)) {
        return;
      }
      // A reveal in this profile is scoped to the profile owner.
      _thread(context, own.id);
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView.builder(
          key: ValueKey(('portrait-overview', person, section)),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
          itemCount: math.max(1, rows.length),
          itemBuilder: (ctx, i) {
            if (i > 0) {
              return _PortraitMoment(
                key: ValueKey(('portrait-moment', rows[i].own.id)),
                row: rows[i],
                viewer: widget.board.me!.id,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(
                  context,
                  anchor: focus?.own ?? rows.firstOrNull?.own,
                  enhanced: enhanced,
                  lens: focus?.pick?.lens,
                  hasPicks: picks.isNotEmpty,
                  reel: focus == null
                      ? null
                      : _PortraitReel(
                          rows: highlights,
                          position: position,
                          originId: widget.originId,
                          board: widget.board,
                          revealed: widget.revealed,
                          select: (i) => setState(
                            () => spotlightId = highlights[i].own.id,
                          ),
                          open: open,
                          sameConversation: traceIndex >= 0,
                          onTrace: !enhanced || reader.paths.isEmpty
                              ? null
                              : () => _openPortraitPath70(
                                  context,
                                  ref,
                                  reader.paths,
                                  viewer: widget.board.me!.id,
                                  position: math.max(0, traceIndex),
                                ),
                          self: self,
                        ),
                ),
                const SizedBox(height: 10),
                if (sections.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      for (final scope in sections)
                        ChoiceChip(
                          key: ValueKey(
                            scope == _PortraitSection.people
                                ? 'live-profile-care'
                                : 'portrait-scope-${scope.name}',
                          ),
                          showCheckmark: false,
                          selectedColor: c.primary,
                          selected: scope == section,
                          labelStyle: TextStyle(
                            color: scope == section ? c.onPrimary : c.onSurface,
                            fontWeight: scope == section
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                          label: Text(scope.title(context, self)),
                          onSelected: (_) {
                            if (selected != scope) {
                              widget.onSection(scope);
                              setState(() => selected = scope);
                            }
                          },
                        ),
                    ],
                  ),
                if (rows.isNotEmpty &&
                    section != null &&
                    (independent.isNotEmpty ||
                        section == _PortraitSection.impact ||
                        section == _PortraitSection.support ||
                        section == _PortraitSection.repair ||
                        section == _PortraitSection.changes && !self))
                  _PortraitCaption69(section),
                if (rows.isEmpty && highlights.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      context.tr('مفيش مشاركات متاحة دلوقتي.'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (rows.isEmpty && self && enhanced && sections.isEmpty)
                  FilledButton.tonal(
                    key: const ValueKey('portrait-start69'),
                    onPressed: () => _openWelcome69(context),
                    child: Text(context.tr('بدايتك في غريب')),
                  ),
                if (rows.isEmpty && highlights.isEmpty && self && enhanced)
                  FilledButton(
                    onPressed: () => _composeLive(context),
                    child: Text(context.tr('اكتب منشور')),
                  ),
                if (rows.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _PortraitMoment(
                      key: ValueKey(('portrait-moment', rows.first.own.id)),
                      row: rows.first,
                      viewer: widget.board.me!.id,
                    ),
                  ),
                if (enhanced)
                  Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      _ProfileHeard(person: person, hidden: hidden),
                      _ProfileVoices(person: person, hidden: hidden),
                      _ProfilePassages(person: person, hidden: hidden),
                    ],
                  ),
                const SizedBox(height: 2),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(
    BuildContext context, {
    required Entry? anchor,
    required bool enhanced,
    required HighlightLens? lens,
    required bool hasPicks,
    required Widget? reel,
  }) {
    final c = Theme.of(context).colorScheme;
    final dark = c.brightness == Brightness.dark;
    final compact =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    final shade = dark ? c.onPrimary : c.primary;
    final gradient = [
      Color.alphaBlend(shade.withValues(alpha: .55), const Color(0xff38245b)),
      Color.alphaBlend(shade.withValues(alpha: .36), const Color(0xff252050)),
      Color.alphaBlend(shade.withValues(alpha: .24), const Color(0xff152641)),
    ];
    return Material(
      color: c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: c.outlineVariant),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topEnd,
                end: AlignmentDirectional.bottomStart,
                colors: gradient,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _PortraitScene70(
                        avatar: widget.revealed ? widget.author.avatar : null,
                        lens: lens,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.revealed
                              ? widget.author.name
                              : self
                              ? context.tr('من مواقفي')
                              : compact
                              ? context.tr('من كلامه')
                              : context.tr('ردوده بتحكي عنه'),
                          key: widget.revealed
                              ? const ValueKey('live-profile-name')
                              : null,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1.45,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      if (!widget.deep)
                        IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: .11,
                            ),
                          ),
                          key: const ValueKey('live-profile-reveal'),
                          onPressed: widget.onReveal,
                          tooltip: widget.revealed
                              ? context.tr('إخفاء اللقب')
                              : context.tr('إظهار اللقب'),
                          icon: Icon(
                            widget.revealed
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                  if (reel != null) reel,
                ],
              ),
            ),
          ),
          // Two people who follow each other can already see one another's
          // alias, so the conversation doesn't wait for the reveal button.
          if (enhanced && !self && widget.mutual && !widget.deep)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: FilledButton.icon(
                key: const ValueKey('live-profile-chat'),
                onPressed: widget.onMessage,
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                label: Text(context.tr('افتح المحادثة')),
              ),
            ),
          if (enhanced) _ProfileLinks75(person, deep: widget.deep),
          if (enhanced)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (!self && anchor != null && !widget.deep)
                    _PortraitFollow69(anchor, hidden: !widget.revealed),
                  if (reader.pairs.isNotEmpty)
                    _PortraitCompareLink71(
                      pairs: reader.pairs,
                      viewer: widget.board.me!.id,
                    ),
                  if (self || hasPicks)
                    TextButton.icon(
                      key: ValueKey('profile-story-$person'),
                      icon: Icon(
                        self
                            ? Icons.edit_outlined
                            : Icons.auto_stories_outlined,
                        size: 18,
                      ),
                      label: Text(
                        self
                            ? context.tr('اختار مواقفك')
                            : context.tr('شوف حكايته'),
                      ),
                      onPressed: self
                          ? () => _managePicks(context)
                          : () => _readStory(
                              context,
                              person,
                              hidden: !widget.revealed,
                            ),
                    ),
                  if (widget.revealed &&
                      !self &&
                      anchor == null &&
                      !widget.deep)
                    _Follow(memberId: person),
                  if ((widget.revealed || self) && !(self && widget.deep))
                    FilledButton.tonal(
                      key: const ValueKey('portrait-friendship'),
                      onPressed: () => _openTies67(context, member: person),
                      child: Text(
                        self ? context.tr('أصحابي') : context.tr('الصداقة'),
                      ),
                    ),
                  _PlaceProfile69(person: person),
                  _ProfilePlace70(person: person),
                  _RoleLink68(person: person, hidden: self || !widget.revealed),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PortraitMoment extends ConsumerWidget {
  const _PortraitMoment({super.key, required this.row, required this.viewer});
  final _PortraitExample row;
  final String viewer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final own = row.own;
    final self = viewer == own.authorId;
    final c = Theme.of(context).colorScheme;
    final topic = topics[own.topic];

    void open(Entry entry) {
      if (!canOpenPage(context)) return;
      final board = ref.read(liveProvider).board;
      if (board == null ||
          board.me?.id != viewer ||
          !identical(board.entries[entry.id], entry) ||
          !_circleIndex(board).visible(entry.id)) {
        return;
      }
      _thread(context, entry.id);
    }

    final enhanced = _community72(ref);
    final hidden = ref.watch(_names91) == Names91.hidden;
    final pinned =
        enhanced &&
        own.parent != null &&
        _pin69(ref.watch(liveProvider), own.parent!) == own.id;
    if ((enhanced ? row.personal : null) case final personal?) {
      final ground = personal.ground;
      final care = personal.care;
      if (care != null || ground != null) {
        return Column(
          key: ValueKey(
            ground != null
                ? 'ground-profile-row-${ground.split.id}'
                : 'care-profile-row-${care!.question.id}',
          ),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
              child: Text(
                ground != null
                    ? own.ground == Ground.split
                          ? context.tr(
                              'قال إيه اللي متفق عليه وإيه اللي هيعمله بشكل تاني',
                            )
                          : context.tr('ردّ على وجهة نظر مختلفة')
                    : own.checkIn == CheckIn.ask
                    ? context.tr('رجع يسأل على حد')
                    : context.tr('رجع يحكي اللي حصل'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            if (ground != null)
              _GroundCard(turn: ground, hidden: hidden)
            else
              _CareCard(turn: care!, hidden: hidden),
          ],
        );
      }
    }

    Widget words(Entry entry, String role) {
      final focal = identical(entry, own);
      final samePerson = entry.authorId == own.authorId;
      final accent = samePerson ? c.primary : c.tertiary;
      final writer =
          role == 'earlier' &&
              entry.outcome == null &&
              own.outcome == Outcome.repaired
          ? context.tr('الموقف في البداية')
          : role == 'returned' && !self
          ? context.tr('نفس الشخص ردّ تاني')
          : role == 'after' &&
                row.before != null &&
                entry.authorId != row.before!.authorId &&
                entry.authorId != viewer
          ? context.tr('مشارك تاني')
          : samePerson
          ? self
                ? context.tr('بكلامي')
                : context.tr('بكلامه')
          : entry.authorId == viewer
          ? context.tr('أنت')
          : _other91(context, entry);
      final intent =
          entry.outcome?.label ??
          entry.heard?.label ??
          entry.publicEffect?.label ??
          entry.checkIn?.label ??
          entry.replyStyle?.label ??
          entry.understanding?.label ??
          entry.practice?.kind.label ??
          entry.move?.label ??
          entry.intent?.label;
      return Material(
        color: samePerson
            ? Color.alphaBlend(c.primary.withValues(alpha: .075), c.surface)
            : role == 'after'
            ? Color.alphaBlend(
                _heardInk(context).withValues(alpha: .06),
                c.surface,
              )
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: ValueKey('portrait-$role-${own.id}'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => open(entry),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        intent == null ? writer : '$writer · $intent',
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          height: 1.6,
                        ),
                      ),
                    ),
                    Icon(Icons.open_in_new_rounded, size: 16, color: accent),
                  ],
                ),
                const SizedBox(height: 4),
                if (entry.ground == Ground.split)
                  _GroundText(entry, compact: true)
                else if (entry.heard != null)
                  _HeardWords(entry, compact: true)
                else
                  _EntryWords(
                    entry,
                    child: Text(
                      entry.body,
                      maxLines: focal ? 6 : 3,
                      overflow: TextOverflow.ellipsis,
                      textDirection: contentDirection(entry.body, null),
                      style: TextStyle(
                        color: focal ? c.onSurface : c.onSurfaceVariant,
                        fontSize: focal ? 17 : 15,
                        height: 1.65,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  if (topic != null)
                    Text(
                      topic.label,
                      style: TextStyle(
                        color: topicInk(context, topic),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  Text(
                    _age(context, own.created),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            if (row.earlier case final earlier?) words(earlier, 'earlier'),
            if (row.before case final before?) words(before, 'before'),
            if (pinned) _PinBadge69(own.id),
            words(own, 'own'),
            if (enhanced)
              _EntryActions(
                entryId: own.id,
                inThread: true,
                hidden: hidden,
                includeHeardLink: false,
                includeVoiceLink: false,
              ),
            if (row.after case final after?) ...[
              const SizedBox(height: 6),
              words(after, 'after'),
              const SizedBox(height: 6),
            ],
            if (row.returned case final returned?) words(returned, 'returned'),
            if (enhanced &&
                (row.earlier != null ||
                    row.after != null ||
                    row.returned != null) &&
                row.after?.practice == null)
              TextButton.icon(
                key: ValueKey('portrait-branch69-${own.id}'),
                onPressed: () => _openBranch68(
                  context,
                  (row.returned ?? row.after ?? own).id,
                  hidden: hidden,
                ),
                icon: const Icon(Icons.forum_outlined, size: 18),
                label: Text(context.tr('الحوار خطوة بخطوة')),
              ),
          ],
        ),
      ),
    );
  }
}
