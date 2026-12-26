part of 'network.dart';

enum _ProfileView {
  care,
  practice,
  effects,
  moments,
  dialogue,
  moves,
  outcomes,
  bridges,
  after,
  shared,
  posts,
  replies,
}

enum _ProfileDialogueScope {
  ask,
  disagree,
  check,
  answer;

  String label(BuildContext context, bool self) => switch (this) {
    ask => context.tr('بعد سؤال'),
    disagree => context.tr('وقت الاختلاف'),
    check => self ? context.tr('اتأكدت إني فهمت') : context.tr('اتأكد إنه فهم'),
    answer => self ? context.tr('وضّحت قصدي') : context.tr('وضّح قصده'),
  };
}

// A check addressed to this member is not their contribution. Only include
// it here if they actually wrote a linked confirmation or clarification.
Entry? _profileEcho(_UnderstandingExchange row, String person) =>
    row.check.authorId == person
    ? row.check
    : row.answer?.authorId == person
    ? row.answer
    : null;

/// A public exchange may start with the member's own post as well as a
/// reply. [context] exists only when the regular portrait reader can expand
/// the very same branch without substituting a sibling or a third speaker.
typedef _ProfileExample = ({
  Entry root,
  Entry first,
  Entry? prompt,
  Entry? feedback,
  Entry? next,
  Encounter? context,
});

/// The newest complete A → B → A exchange per discussion. Both directed
/// edges must survive the current visibility projection. Never use a reply
/// simply because it was posted after another one.
List<_ProfileExample> _profileReturns(
  Community board,
  String person,
  List<_ProfileExample> portraits,
) {
  final visible = _publicReplies(board);
  final feedbackById = {
    for (final row in visible)
      if (row.prompt.authorId == person) row.response.id: row,
  };
  final byLast = {
    for (final example in portraits)
      if (example.next case final last?) last.id: example,
  };
  final roots = <String>{};
  final returns = <_ProfileExample>[];
  for (final row in visible) {
    if (row.response.authorId != person) continue;
    final link = feedbackById[row.prompt.id];
    if (link == null ||
        link.root.id != row.root.id ||
        !roots.add(row.root.id)) {
      continue;
    }
    // Keep an existing portrait's expansion controls. For other branches
    // show only the three linked lines and open the full discussion on tap.
    returns.add(
      byLast[row.response.id] ??
          (
            root: row.root,
            first: link.prompt,
            prompt: null,
            feedback: link.response,
            next: row.response,
            context: null,
          ),
    );
    if (returns.length == 24) break;
  }
  return returns;
}

/// Collapse revisions only for the same speaker and the same target. Sorting
/// by this member's own reply keeps later visitors from reordering the profile.
typedef _ProfileMove = ({Entry target, _MoveChoice choice});

List<_ProfileMove> _profileMoves(Community board, String person) {
  final moves = <_ProfileMove>[
    for (final group in _moveGroups(board))
      for (final choice in group.choices)
        if (choice.answer.authorId == person)
          (target: group.target, choice: choice),
  ];
  moves.sort((a, b) {
    final order = b.choice.answer.created.compareTo(a.choice.answer.created);
    return order != 0
        ? order
        : a.choice.answer.id.compareTo(b.choice.answer.id);
  });
  return moves;
}

/// Read the member's own words across conversations. Only consent to see a
/// nickname is local to this route. No profile copy or message is cached.
class _LiveProfile extends ConsumerStatefulWidget {
  const _LiveProfile({
    required this.memberId,
    this.revealed = false,
    this.origin,
  });
  final _Origin78? origin;

  final String memberId;
  final bool revealed;

  @override
  ConsumerState<_LiveProfile> createState() => _LiveProfileState();
}

class _LiveProfileState extends ConsumerState<_LiveProfile> {
  late final String? owner = ref.read(liveProvider).me?.id;
  late bool revealed = widget.revealed;
  bool revoked = false;
  bool archive = false;

  /// What the answers say about this member, behind their page.
  bool deep = false;
  _PortraitSection? portraitSection;
  String? currentRoot;
  String? expandedReply;
  late _ProfileView? selected = _initialTab();
  _ProfileDialogueScope? dialogueFilter;
  bool practiceFromOthers = false;
  bool? effectsReceived;
  bool? linkedUpdates;
  bool? inspiredByMember;
  String get person => widget.memberId;
  bool get self => owner == person;

  // Pick the opening view once, so polling never swaps the conversation
  // the reader was looking at for a newer one.
  _ProfileView? _initialTab() {
    final board = ref.read(liveProvider).board;
    if (board == null) return null;
    if (board.threads.any(
      (story) => story.authorId == person && story.practice != null,
    )) {
      return _ProfileView.practice;
    }
    final effects = _effectIndex(board).all;
    if (effects.any((row) => row.reply.authorId == person)) {
      effectsReceived = false;
      return _ProfileView.effects;
    }
    if (effects.any((row) => row.target.authorId == person)) {
      effectsReceived = true;
      return _ProfileView.effects;
    }
    if (_dialogues(board).any((row) => row.response.authorId == person) ||
        _understandingIndex(
          board,
        ).all.any((row) => _profileEcho(row, person) != null)) {
      return _ProfileView.dialogue;
    }
    return _profileMoves(board, person).isEmpty ? null : _ProfileView.moves;
  }

  @override
  void didUpdateWidget(_LiveProfile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.memberId != person) {
      revealed = widget.revealed;
      archive = deep = false;
      portraitSection = null;
      effectsReceived = null;
      selected = _initialTab();
      dialogueFilter = null;
      practiceFromOthers = false;
      linkedUpdates = null;
      inspiredByMember = null;
      currentRoot = null;
      expandedReply = null;
    }
  }

  bool allowed(LiveState state) {
    if (!state.signedIn ||
        owner == null ||
        state.me?.id != owner ||
        state.board?.members.containsKey(person) != true ||
        !_originAvailable78(state.board!, person, widget.origin)) {
      revoked = true;
    }
    return !revoked;
  }

  bool get active =>
      mounted && canOpenPage(context) && allowed(ref.read(liveProvider));

  /// One nickname can be shown without the others' beside it.
  bool get masked => !revealed || _nameless91(context);

  void open(String id) {
    if (!active) return;
    final entry = ref.read(liveProvider).board?.entries[id];
    if (entry == null || entry.authorId != person) return;
    // These stand on somebody else's words, so the other name stays out.
    final shared =
        entry.practice != null ||
        entry.understanding != null ||
        entry.publicEffect != null;
    _thread(context, id, hidden: shared ? masked : !revealed);
  }

  void message() {
    // Two people who follow each other see one another's alias in the
    // conversation anyway, so its button works before the reveal too.
    if (!active ||
        self ||
        (!revealed && !_readCommunity72(ref)) ||
        !ref.read(liveProvider).talksTo(person)) {
      return;
    }
    _chat(context, person);
  }

  @override
  Widget build(BuildContext context) => _HistoryPane92(
    'person:$person',
    _screen92(context),
    anchor: widget.origin?.id,
  );
  Widget _screen92(BuildContext context) {
    // Do not restore old routes on a quick unblock or account change.
    ref.listen(liveProvider, (_, value) {
      allowed(value);
    });
    final state = ref.watch(liveProvider);
    final board = state.board;
    final author = allowed(state) ? board?.members[person] : null;
    final enhanced = _community72(ref);
    // Older servers can preview the reader without enabling newer writes.
    final overview =
        enhanced || const bool.fromEnvironment('GHAREEB_PORTRAIT_PREVIEW');
    // Somebody reading without names starts from the words instead, and can
    // show this one name where they stand.
    final page = overview && !archive && !deep && (self || widget.revealed);
    void back() => setState(() => archive ? archive = false : deep = false);
    return PopScope(
      canPop: !overview || !archive && !deep,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && mounted) back();
      },
      child: Scaffold(
        key: const ValueKey('live-profile'),
        appBar: AppBar(
          leading: IconButton(
            tooltip: context.tr('رجوع'),
            onPressed: () {
              if (overview && (archive || deep)) {
                back();
              } else {
                closePage(context);
              }
            },
            icon: const BackButtonIcon(),
          ),
          title: Text(
            overview && archive
                ? context.tr('كل المشاركات')
                : overview && deep
                ? self
                      ? context.tr('اعرف نفسك أكتر')
                      : context.tr('اعرفه أكتر')
                : self
                ? context.tr('شخصيتي')
                : overview && revealed
                ? context.tr('الصفحة الشخصية')
                : context.tr('من مواقفه'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            if (self &&
                author != null &&
                !archive &&
                state.extended72 &&
                ref.watch(_playground) == null)
              IconButton(
                key: const ValueKey('profile-share72'),
                tooltip: context.tr('شارك رابط شخصيتي'),
                onPressed: () {
                  if (active) _shareMember(context, person);
                },
                icon: const Icon(Icons.link),
              ),
            if (author != null && overview && !archive && !page)
              IconButton(
                key: const ValueKey('portrait-all'),
                tooltip: context.tr('كل المشاركات'),
                icon: const Icon(Icons.view_list_rounded),
                onPressed: () {
                  if (active) setState(() => archive = true);
                },
              ),
            if (author != null && !self) _SafetyMenu(memberId: person),
          ],
        ),
        body: SafeArea(
          child: author == null || board == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(context.tr('المشاركات دي مبقتش متاحة.')),
                  ),
                )
              : page
              ? _Person91(
                  key: ValueKey(('person91', person)),
                  author: author,
                  origin: widget.origin?.id,
                  board: board,
                  onMessage: message,
                  onMore: () {
                    if (active) setState(() => deep = true);
                  },
                )
              : overview && !archive
              ? _PortraitOverview(
                  key: ValueKey(person),
                  author: author,
                  initialSection: portraitSection,
                  originId: widget.origin?.id,
                  onSection: (section) => portraitSection = section,
                  board: board,
                  deep: deep,
                  revealed: revealed,
                  mutual: state.talksTo(person),
                  onReveal: () {
                    if (active) setState(() => revealed = !revealed);
                  },
                  onMessage: message,
                )
              : _content(board, author, state.talksTo(person)),
        ),
      ),
    );
  }

  Widget _content(Community board, Member author, bool mutual) {
    // A person can try their own suggestion. Count that story only as
    // first-hand, and never infer a link from the root or a nearby move.
    final ownPractice = <_PracticeStory>[];
    final peerPractice = <_PracticeStory>[];
    for (final item in _practiceStories(board)) {
      if (item.story.authorId == person) {
        ownPractice.add(item);
      } else if (item.source?.authorId == person) {
        peerPractice.add(item);
      }
    }
    // Keep a chosen view stable if its last result disappears on refresh.
    final bySuggestion = selected == _ProfileView.practice
        ? practiceFromOthers
        : ownPractice.isEmpty;
    final practices = bySuggestion ? peerPractice : ownPractice;
    // Attribute only an explicit public exchange. A thread host need not be
    // the author of the words that prompted this acknowledgement.
    final writtenEffects = <_EffectStory>[];
    final receivedEffects = <_EffectStory>[];
    final effectIndex = _effectIndex(board);
    for (final item in effectIndex.all) {
      if (item.reply.authorId == person) {
        writtenEffects.add(item);
      } else if (item.target.authorId == person) {
        receivedEffects.add(item);
      }
    }
    final received = effectsReceived ?? writtenEffects.isEmpty;
    final effects = received ? receivedEffects : writtenEffects;
    final moves = _profileMoves(board, person);
    final moments = portraitFor(board, person);
    final continued = portraitContinuations(board, moments);
    final portraits = <_ProfileExample>[
      for (final row in moments)
        (
          root: row.root,
          first: row.response,
          prompt: row.prompt,
          feedback: row.followUp,
          next: continued[row.response.id],
          context: row,
        ),
    ];
    final returns = _profileReturns(board, person, portraits);
    final dialogues = {
      for (final row in _dialogues(board))
        if (row.response.authorId == person) row.response.id: row,
    };
    final understanding = _understandingIndex(board);
    final echoes = {
      for (final row in understanding.all)
        if (_profileEcho(row, person) case final contribution?)
          contribution: row,
    };
    // Sort by what this person authored. A later response from someone else
    // can supply context, but cannot promote an older question.
    final contributions = {
      for (final row in dialogues.values)
        row.response: row.prompt.replyStyle == ReplyStyle.ask
            ? _ProfileDialogueScope.ask
            : _ProfileDialogueScope.disagree,
      for (final entry in echoes.keys)
        entry: entry.understanding == Understanding.check
            ? _ProfileDialogueScope.check
            : _ProfileDialogueScope.answer,
    };
    final styles = contributions.values.toSet();
    final conversations =
        [
          for (final e in contributions.keys)
            if (dialogueFilter == null || contributions[e] == dialogueFilter) e,
        ]..sort((a, b) {
          final time = b.created.compareTo(a.created);
          return time == 0 ? a.id.compareTo(b.id) : time;
        });
    // Keep the general return reader for longer branches or exchanges
    // without a question or disagreement. Avoid two tabs for the same trio.
    final shown = {for (final entry in contributions.keys) entry.id};
    final otherReturns = returns.any(
      (row) =>
          !shown.contains(row.next?.id) ||
          (row.context != null &&
              _surroundingTurns(board, row.context!) != null),
    );
    final own = <_OutcomeStory>[];
    final linked = <_OutcomeStory>[];
    final validUpdates = <String>{};
    for (final story in _outcomes(board)) {
      validUpdates.add(story.update.id);
      if (story.root.authorId == person) {
        own.add(story);
        continue;
      }
      // A reply elsewhere in the same thread does not imply a connection.
      final source = story.source;
      if (source != null &&
          source.authorId == person &&
          !story.update.replyTargetUnavailable &&
          story.update.replyTo == source.id) {
        linked.add(story);
      }
    }
    final byLink = linkedUpdates ?? own.isEmpty;
    final updates = byLink ? linked : own;
    final ownStories = <_Bridge>[];
    final otherStories = <_Bridge>[];
    for (final bridge in _bridges(board)) {
      if (bridge.story.authorId == person) {
        ownStories.add(bridge);
      } else if (bridge.source.authorId == person) {
        // A link to someone's reply belongs to that speaker, not the host
        // of the thread or another participant in the same discussion.
        otherStories.add(bridge);
      }
    }
    final byOthers = inspiredByMember ?? ownStories.isEmpty;
    final related = byOthers ? otherStories : ownStories;
    final posts = board.threads.where((p) => p.authorId == person).toList();
    final replies =
        board.entries.values
            .where((e) => e.authorId == person && e.parent != null)
            .toList()
          ..sort((a, b) => b.created.compareTo(a.created));
    final shared = self ? const <Encounter>[] : _sharedWith(board, person);
    final care = !_community72(ref)
        ? const <_PersonalTurn>[]
        : _personalTurns(board, person);
    final views = [
      if (care.isNotEmpty || selected == _ProfileView.care) _ProfileView.care,
      if (ownPractice.isNotEmpty ||
          peerPractice.isNotEmpty ||
          selected == _ProfileView.practice)
        _ProfileView.practice,
      if (writtenEffects.isNotEmpty ||
          receivedEffects.isNotEmpty ||
          selected == _ProfileView.effects)
        _ProfileView.effects,
      if (moments.isNotEmpty) _ProfileView.moments,
      if (contributions.isNotEmpty || selected == _ProfileView.dialogue)
        _ProfileView.dialogue,
      if (moves.isNotEmpty || selected == _ProfileView.moves)
        _ProfileView.moves,
      if (own.isNotEmpty ||
          linked.isNotEmpty ||
          selected == _ProfileView.outcomes)
        _ProfileView.outcomes,
      if (ownStories.isNotEmpty ||
          otherStories.isNotEmpty ||
          selected == _ProfileView.bridges)
        _ProfileView.bridges,
      if (otherReturns || selected == _ProfileView.after) _ProfileView.after,
      if (shared.isNotEmpty || selected == _ProfileView.shared)
        _ProfileView.shared,
      if (posts.isNotEmpty) _ProfileView.posts,
      if (replies.isNotEmpty) _ProfileView.replies,
    ];
    final view = views.contains(selected) ? selected : views.firstOrNull;
    final examples = switch (view) {
      _ProfileView.moments => portraits,
      _ProfileView.after => returns,
      _ => const <_ProfileExample>[],
    };
    // Follow the discussion, not its old position, when another post arrives.
    final position = math.max(
      0,
      examples.indexWhere((row) => row.root.id == currentRoot),
    );
    final sample = examples.isEmpty ? null : examples[position];
    final rows = switch (view) {
      _ProfileView.moments || _ProfileView.after => sample == null ? 0 : 1,
      _ProfileView.dialogue => conversations.length,
      _ProfileView.moves => moves.length,
      _ProfileView.practice => practices.length,
      _ProfileView.care => care.length,
      _ProfileView.effects => effects.length,
      _ProfileView.outcomes => updates.length,
      _ProfileView.bridges => related.length,
      _ProfileView.shared => shared.length,
      _ProfileView.posts => posts.length,
      _ProfileView.replies => replies.length,
      null => 0,
    };
    void select(_ProfileView? tab, {String? root}) {
      if (!active) return;
      setState(() {
        if (tab != _ProfileView.dialogue) dialogueFilter = null;
        practiceFromOthers = tab == _ProfileView.practice && bySuggestion;
        effectsReceived = tab == _ProfileView.effects ? received : null;
        linkedUpdates = tab == _ProfileView.outcomes ? byLink : null;
        inspiredByMember = tab == _ProfileView.bridges ? byOthers : null;
        selected = tab;
        currentRoot = root;
        expandedReply = null;
      });
    }

    final margin = MediaQuery.sizeOf(context).width < 420 ? 12.0 : 20.0;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView.builder(
          key: ValueKey((
            'live-profile-list',
            person,
            view,
            sample?.root.id,
            view == _ProfileView.practice && bySuggestion,
            view == _ProfileView.effects && received,
            view == _ProfileView.outcomes && byLink,
            view == _ProfileView.bridges && byOthers,
            dialogueFilter,
          )),
          padding: EdgeInsets.fromLTRB(margin, 14, margin, 32),
          itemCount: rows + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _identity(
                    author,
                    mutual,
                    moments.isNotEmpty,
                    view: view,
                    includesEchoes: echoes.isNotEmpty,
                  ),
                  if (_readCommunity72(ref))
                    _ProfileStory(person: person, hidden: !revealed && !self),
                  if (_readCommunity72(ref))
                    Wrap(
                      spacing: 8,
                      children: [
                        _ProfileHeard(
                          person: person,
                          hidden: !revealed && !self,
                        ),
                        _ProfileVoices(
                          person: person,
                          hidden: !revealed && !self,
                        ),
                        _ProfilePassages(
                          person: person,
                          hidden: !revealed && !self,
                        ),
                      ],
                    ),
                  if (self &&
                      view != _ProfileView.effects &&
                      board.impactSummary.isNotEmpty)
                    _ownImpact(board.impactSummary),
                  if (views.length > 1)
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final tab in views)
                          ChoiceChip(
                            key: ValueKey('live-profile-${tab.name}'),
                            showCheckmark: false,
                            selected: tab == view,
                            label: Text(switch (tab) {
                              _ProfileView.practice => context.tr('جرّبتها'),
                              _ProfileView.care => context.tr('بين الناس'),
                              _ProfileView.effects => context.tr('فرق معايا'),
                              _ProfileView.moments => context.tr('مواقف'),
                              _ProfileView.dialogue => context.tr('في الحوار'),
                              _ProfileView.moves => context.tr('أول خطوة'),
                              _ProfileView.outcomes => context.tr('وبعدين؟'),
                              _ProfileView.bridges => context.tr(
                                'مواقف شبه بعض',
                              ),
                              _ProfileView.after => context.tr('رجع وردّ'),
                              _ProfileView.shared => context.tr('بينكم'),
                              _ProfileView.posts => context.tr('المنشورات'),
                              _ProfileView.replies => context.tr('الردود'),
                            }),
                            onSelected: (_) => select(tab),
                          ),
                      ],
                    ),
                  if (view == _ProfileView.dialogue &&
                      (styles.length > 1 || dialogueFilter != null))
                    _dialogueScopes(styles),
                  if (view == _ProfileView.effects)
                    _relatedScopes(
                      group: 'effects',
                      byLink: received,
                      hasOther: received
                          ? writtenEffects.isNotEmpty
                          : receivedEffects.isNotEmpty,
                      empty: effects.isEmpty,
                      own: self
                          ? context.tr('كلام أثّر فيّ')
                          : context.tr('كلام أثّر فيه'),
                      linked: self
                          ? context.tr('أثر كلامي')
                          : context.tr('أثر كلامه'),
                      note: self
                          ? context.tr('ناس حكت إزاي كلامك فرّق معاها.')
                          : context.tr('ناس حكت إزاي كلامه فرّق معاها.'),
                      emptyNote: context.tr('مفيش ردود متاحة دلوقتي.'),
                      onSelect: (value) => setState(() {
                        selected = _ProfileView.effects;
                        effectsReceived = value;
                      }),
                    ),
                  if (view == _ProfileView.practice)
                    _relatedScopes(
                      group: 'practice',
                      byLink: bySuggestion,
                      hasOther: bySuggestion
                          ? ownPractice.isNotEmpty
                          : peerPractice.isNotEmpty,
                      empty: practices.isEmpty,
                      own: self ? context.tr('تجاربي') : context.tr('تجاربه'),
                      linked: self
                          ? context.tr('من اقتراحاتي')
                          : context.tr('من اقتراحاته'),
                      note: self
                          ? context.tr('ناس جرّبت اقتراحك وحكت اللي حصل.')
                          : context.tr('ناس جرّبت اقتراحه وحكت اللي حصل.'),
                      emptyNote: context.tr('مفيش تجارب متاحة دلوقتي.'),
                      onSelect: (value) => setState(() {
                        selected = _ProfileView.practice;
                        practiceFromOthers = value;
                      }),
                    ),
                  if (view == _ProfileView.outcomes)
                    _relatedScopes(
                      group: 'updates',
                      byLink: byLink,
                      hasOther: byLink ? own.isNotEmpty : linked.isNotEmpty,
                      empty: updates.isEmpty,
                      own: self
                          ? context.tr('تحديثات مواقفي')
                          : context.tr('تحديثات مواقفه'),
                      linked: self
                          ? context.tr('بعد ردّي')
                          : context.tr('بعد ردّه'),
                      note: self
                          ? context.tr('صاحب كل موقف ربط التحديث بردّك.')
                          : context.tr(
                              'صاحب كل موقف ربط التحديث بردّ الشخص ده.',
                            ),
                      emptyNote: context.tr('مفيش تحديثات متاحة دلوقتي.'),
                      onSelect: (value) =>
                          setState(() => linkedUpdates = value),
                    ),
                  if (view == _ProfileView.bridges)
                    _relatedScopes(
                      group: 'bridges',
                      byLink: byOthers,
                      hasOther: byOthers
                          ? ownStories.isNotEmpty
                          : otherStories.isNotEmpty,
                      empty: related.isEmpty,
                      own: self
                          ? context.tr('مواقف حكيتها')
                          : context.tr('مواقف حكاها'),
                      linked: self
                          ? context.tr('من وحي كلامي')
                          : context.tr('من وحي كلامه'),
                      note: self
                          ? context.tr('ناس ربطت مواقفها بمنشور أو ردّ ليك.')
                          : context.tr(
                              'ناس ربطت مواقفها بمنشور أو ردّ للشخص ده.',
                            ),
                      emptyNote: context.tr('مفيش مواقف مرتبطة متاحة دلوقتي.'),
                      onSelect: (value) =>
                          setState(() => inspiredByMember = value),
                    ),
                  if (view == _ProfileView.shared)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        shared.isEmpty
                            ? context.tr('مفيش ردود متاحة بينكم دلوقتي.')
                            : context.tr('آخر ردّ بينكم في كل نقاش عام.'),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  if (examples.length > 1)
                    Row(
                      children: [
                        IconButton(
                          key: const ValueKey('live-profile-previous'),
                          tooltip: context.tr('الموقف السابق'),
                          icon: const Icon(Icons.arrow_back_rounded),
                          onPressed: position == 0
                              ? null
                              : () => select(
                                  view,
                                  root: examples[position - 1].root.id,
                                ),
                        ),
                        Expanded(
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              context.tr('موقف {0} من {1}', [
                                position + 1,
                                examples.length,
                              ]),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('live-profile-next'),
                          tooltip: context.tr('الموقف التالي'),
                          icon: const Icon(Icons.arrow_forward_rounded),
                          onPressed: position + 1 >= examples.length
                              ? null
                              : () => select(
                                  view,
                                  root: examples[position + 1].root.id,
                                ),
                        ),
                      ],
                    ),
                  if (view == _ProfileView.moves && moves.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        context.tr('مفيش اختيارات متاحة دلوقتي.'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (rows == 0 &&
                      (view == _ProfileView.after ||
                          view == _ProfileView.dialogue))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        context.tr('مفيش حوار كامل متاح دلوقتي.'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (rows == 0 && view == _ProfileView.care)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        context.tr('مفيش ردود متاحة دلوقتي.'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (rows == 0 && view == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        self
                            ? context.tr(
                                'منشوراتك وردودك في النقاشات المتاحة هتظهر هنا.',
                              )
                            : !revealed
                            ? context.tr(
                                'مفيش مشاركات ظاهرة دلوقتي. المتابعة متاحة بعد إظهار اللقب.',
                              )
                            : context.tr('مفيش مشاركات متاحة هنا دلوقتي.'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (rows == 0 && view == null && !self && revealed && !mutual)
                    Text(
                      context.tr('الرسائل متاحة لما تتابعوا بعض.'),
                      textAlign: TextAlign.center,
                    ),
                  if (self && rows == 0 && view == null)
                    FilledButton(
                      onPressed: () {
                        if (active) _composeLive(context);
                      },
                      child: Text(context.tr('اكتب منشور')),
                    ),
                  const SizedBox(height: 8),
                ],
              );
            }
            final i = index - 1;
            if (view == _ProfileView.care) {
              final turn = care[i];
              if (turn.ground case final ground?) {
                return Column(
                  key: ValueKey('ground-profile-row-${ground.split.id}'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                      child: Text(
                        turn.own.ground == Ground.split
                            ? context.tr(
                                'قال إيه اللي متفق عليه وإيه اللي هيعمله بشكل تاني',
                              )
                            : context.tr('ردّ على وجهة نظر مختلفة'),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    _GroundCard(turn: ground, hidden: masked),
                  ],
                );
              }
              final row = turn.care!;
              final ask = row.question.authorId == person;
              return Column(
                key: ValueKey('care-profile-row-${row.question.id}'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                    child: Text(
                      ask
                          ? context.tr('رجع يسأل على حد')
                          : context.tr('رجع يحكي اللي حصل'),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  _CareCard(turn: row, hidden: masked),
                ],
              );
            }
            if (view == _ProfileView.effects) {
              final item = effects[i];
              return Padding(
                key: ValueKey('live-profile-effect-${item.reply.id}'),
                padding: const EdgeInsets.only(bottom: 12),
                child: Paper(
                  padding: const EdgeInsets.all(12),
                  child: _EffectCard(
                    item: item,
                    hidden: masked,
                    actions: false,
                    onOpen: (entry) {
                      if (!active) return;
                      final current = ref.read(liveProvider).board;
                      if (current == null ||
                          current.entries[entry.id] != entry) {
                        return;
                      }
                      final fresh = _effectIndex(
                        current,
                      ).byReply[item.reply.id];
                      if (fresh?.target.id != item.target.id) return;
                      // A profile reveal never reveals either side in the thread.
                      _thread(context, entry.id);
                    },
                  ),
                ),
              );
            }
            if (view == _ProfileView.practice) {
              final item = practices[i];
              // Revealing this profile is not consent to reveal another
              // participant when reading their result or its source.
              return _PracticeCard(
                key: ValueKey('live-profile-practice-story-${item.story.id}'),
                item: item,
                hidden: masked,
                showAuthor: bySuggestion,
              );
            }
            if (view == _ProfileView.moves) {
              final row = moves[i];
              return _ProfileMoveCard(
                key: ValueKey('live-profile-move-${row.choice.answer.id}'),
                row: row,
                onOpen: (entry) {
                  if (!active) return;
                  final current = ref.read(liveProvider).board;
                  if (current?.entries[entry.id] != entry) return;
                  // Reveal belongs to this profile, never to the other speaker.
                  _thread(context, entry.id);
                },
              );
            }
            if (view == _ProfileView.dialogue) {
              final contribution = conversations[i];
              final exchange = echoes[contribution];
              // The controls act on this person's contribution even when a
              // peer has since confirmed what this person understood.
              return Padding(
                key: ValueKey(
                  exchange == null
                      ? 'live-profile-dialogue-${contribution.id}'
                      : 'live-profile-understanding-${exchange.check.id}',
                ),
                padding: const EdgeInsets.only(bottom: 12),
                child: Paper(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (exchange == null)
                        _DialogueCard(
                          dialogue: dialogues[contribution.id]!,
                          compact: true,
                          hidden: masked,
                        )
                      else ...[
                        if (dialogueFilter == null)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 4,
                              bottom: 8,
                            ),
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              spacing: 8,
                              children: [
                                Text(
                                  contributions[contribution]!.label(
                                    context,
                                    self,
                                  ),
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  _age(context, contribution.created),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        _UnderstandingCard(
                          item: exchange,
                          hidden: masked,
                          actions: false,
                          onOpen: (entry) {
                            if (!active) return;
                            final current = ref.read(liveProvider).board;
                            if (current?.entries[entry.id] != entry) return;
                            _thread(context, entry.id);
                          },
                        ),
                      ],
                      const Divider(height: 10),
                      _EntryActions(
                        entryId: contribution.id,
                        inThread: true,
                        hidden: masked,
                      ),
                    ],
                  ),
                ),
              );
            }
            if (view == _ProfileView.bridges) {
              final bridge = related[i];
              // Revealing a profile never reveals the other participant.
              return _BridgeCard(
                key: ValueKey('live-profile-bridge-${bridge.story.id}'),
                bridge: bridge,
                hidden: masked,
                showAuthor: byOthers,
              );
            }
            if (view == _ProfileView.outcomes) {
              final story = updates[i];
              return _OutcomeCard(
                key: ValueKey('live-profile-outcome-${story.update.id}'),
                story: story,
                hidden: masked,
                showAuthor: byLink,
              );
            }
            if (view == _ProfileView.shared) {
              final turn = shared[i];
              return Padding(
                key: ValueKey('live-shared-${turn.root.id}'),
                padding: const EdgeInsets.only(bottom: 12),
                child: Paper(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                  child: _PublicDialogue(
                    turn: turn,
                    person: person,
                    hidden: masked,
                    shared: true,
                  ),
                ),
              );
            }
            final entry =
                sample?.first ??
                (view == _ProfileView.posts ? posts[i] : replies[i]);
            final prompt = sample != null
                ? sample.prompt
                : entry.replyTargetUnavailable
                ? null
                : board.entries[entry.replyTo ?? entry.parent];
            final extra = sample?.context == null
                ? null
                : _surroundingTurns(board, sample!.context!);
            final last = view == _ProfileView.after ? sample?.next : null;
            return _ProfileScene(
              key: ValueKey(('live-profile-entry', entry.id)),
              entry: entry,
              validUpdates: validUpdates,
              hasEcho: understanding.contains,
              hasEffect: effectIndex.byReply.containsKey,
              prompt: prompt,
              feedback: sample?.feedback,
              next: sample?.next,
              returning: last != null,
              earlier: expandedReply == entry.id
                  ? extra?.before ?? const []
                  : const [],
              later: expandedReply == entry.id
                  ? extra?.after ?? const []
                  : const [],
              toggle: extra == null
                  ? null
                  : () {
                      if (!active) return;
                      setState(
                        () => expandedReply = expandedReply == entry.id
                            ? null
                            : entry.id,
                      );
                    },
              self: self,
              hidden: masked,
              read: () => open(last?.id ?? entry.id),
            );
          },
        ),
      ),
    );
  }

  Widget _scopeButton({
    required String id,
    required String label,
    required bool selected,
    required VoidCallback onSelect,
  }) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: TextButton(
        key: ValueKey('live-profile-$id'),
        style: TextButton.styleFrom(
          backgroundColor: selected ? c.primaryContainer : null,
          foregroundColor: selected ? c.onPrimaryContainer : c.primary,
        ),
        onPressed: () {
          if (active && !selected) onSelect();
        },
        child: Text(label),
      ),
    );
  }

  Widget _dialogueScopes(Set<_ProfileDialogueScope> styles) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final style in [null, ..._ProfileDialogueScope.values])
            if (style == null ||
                styles.contains(style) ||
                dialogueFilter == style)
              _scopeButton(
                id: 'scope-${style?.name ?? 'all'}',
                label: style?.label(context, self) ?? context.tr('الكل'),
                selected: dialogueFilter == style,
                onSelect: () => setState(() => dialogueFilter = style),
              ),
        ],
      ),
    );
  }

  Widget _relatedScopes({
    required String group,
    required bool byLink,
    required bool hasOther,
    required bool empty,
    required String own,
    required String linked,
    required String note,
    required String emptyNote,
    required ValueChanged<bool> onSelect,
  }) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    Widget scope(bool isLinked) => _scopeButton(
      id: '$group-${isLinked ? "linked" : "own"}',
      label: isLinked ? linked : own,
      selected: byLink == isLinked,
      onSelect: () => onSelect(isLinked),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasOther)
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [scope(false), scope(true)],
            )
          else if (!empty && !byLink)
            Text(own, style: theme.textTheme.titleSmall),
          if (empty || byLink)
            Semantics(
              liveRegion: true,
              child: Text(
                empty ? emptyNote : note,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: c.onSurfaceVariant,
                  height: 1.6,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _identity(
    Member member,
    bool mutual,
    bool hasMoments, {
    required _ProfileView? view,
    required bool includesEchoes,
  }) {
    final c = Theme.of(context).colorScheme;
    final communityBoard = !_community72(ref) || self
        ? null
        : ref.watch(liveProvider.select((s) => s.board));
    final anchor = communityBoard == null
        ? null
        : _circleIndex(communityBoard).examples(person).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (revealed || self)
                    PersonaAvatar(index: member.avatar, size: 60)
                  else
                    const SizedBox(
                      width: 83,
                      height: 60,
                      child: CharacterScene.listen(),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: revealed
                        ? Text(
                            member.name,
                            key: const ValueKey('live-profile-name'),
                            style: TextStyle(
                              color: c.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                              height: 1.55,
                            ),
                          )
                        : Text(
                            self && _community72(ref)
                                ? context.tr('لقبك ثابت حتى لو غيّرت الرسمة.')
                                : self
                                ? context.tr(
                                    'لقبك المرقّم ورسمتك ثابتين. ردودك بتحكي عنك.',
                                  )
                                : view == _ProfileView.practice
                                ? context.tr('كل تجربة هنا صاحبها حكاها بنفسه.')
                                : view == _ProfileView.care
                                ? context.tr(
                                    'شوف كلامه وقت الاختلاف، وإزاي بيرجع يسأل على الناس.',
                                  )
                                : view == _ProfileView.effects
                                ? context.tr(
                                    'هنا كل واحد بيحكي بنفسه إيه اللي فرّق معاه. الألقاب مخفية.',
                                  )
                                : view == _ProfileView.moves
                                ? context.tr(
                                    'لو كان مكانهم، كان هيبدأ بإيه وليه؟',
                                  )
                                : view == _ProfileView.dialogue
                                ? includesEchoes
                                      ? context.tr(
                                          'شوف إزاي بيفهم غيره وبيوضّح قصده. الألقاب مخفية.',
                                        )
                                      : context.tr(
                                          'شوف ردّه لما حد سأله أو اختلف معاه. الألقاب مخفية.',
                                        )
                                : view == _ProfileView.bridges
                                ? context.tr(
                                    'شوف كل واحد اتصرّف إزاي في موقف شبه التاني. الألقاب مخفية.',
                                  )
                                : view == _ProfileView.outcomes
                                ? context.tr(
                                    'شوف الموقف واللي حصل بعده. اللقب مخفي لحد ما تختار تشوفه.',
                                  )
                                : hasMoments
                                ? context.tr(
                                    'كل الردود هنا لنفس الشخص، واللقب مخفي لحد ما تختار تشوفه.',
                                  )
                                : context.tr(
                                    'هنا بنعرف بعض من مواقفنا، من غير اسم حقيقي أو صورة أو سؤال عن النوع.',
                                  ),
                            style: TextStyle(
                              color: c.onPrimaryContainer,
                              fontSize: 16,
                              height: 1.6,
                            ),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (self && _community72(ref))
                    FilledButton.icon(
                      key: const ValueKey('live-profile-design'),
                      onPressed: () {
                        if (active && self) _openDesign86(context);
                      },
                      icon: const Icon(Icons.brush_outlined, size: 19),
                      label: Text(context.tr('صمّم شخصيتك')),
                    ),
                  if (self)
                    FilledButton.tonal(
                      key: const ValueKey('live-profile-invite'),
                      onPressed: () {
                        if (active && self) _shareMember(context, person);
                      },
                      child: Text(context.tr('شارك رابط شخصيتي')),
                    ),
                  if (anchor != null)
                    _PortraitFollow69(anchor, hidden: !revealed)
                  else if (revealed && !self)
                    _Follow(memberId: person),
                  if (revealed && !self && mutual)
                    FilledButton(
                      key: const ValueKey('live-profile-chat'),
                      onPressed: message,
                      child: Text(context.tr('افتح المحادثة')),
                    ),
                  TextButton(
                    key: const ValueKey('live-profile-reveal'),
                    style: TextButton.styleFrom(
                      foregroundColor: c.onPrimaryContainer,
                      backgroundColor: c.surface,
                    ),
                    onPressed: () {
                      if (active) setState(() => revealed = !revealed);
                    },
                    child: Text(
                      revealed
                          ? context.tr('إخفاء اللقب')
                          : context.tr('إظهار اللقب'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ownImpact(List<ImpactKind> values) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        title: Text(context.tr('أثرك في الناس')),
        expandedAlignment: AlignmentDirectional.centerStart.resolve(
          Directionality.of(context),
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (final value in values.toSet())
            Text(
              value.summary,
              style: const TextStyle(fontSize: 16, height: 1.7),
            ),
        ],
      ),
    );
  }
}

/// A portrait can start mid-conversation. Restore only uninterrupted turns
/// between these two speakers. A third voice starts a separate exchange.
({List<Entry> before, List<Entry> after})? _surroundingTurns(
  Community board,
  Encounter row,
) {
  final before = <Entry>[];
  var current = row.prompt;
  while (current.parent != null && !current.replyTargetUnavailable) {
    final prev = board.entries[current.replyTo ?? row.root.id];
    final expected = current.authorId == row.response.authorId
        ? row.prompt.authorId
        : row.response.authorId;
    if (prev == null ||
        prev.authorId != expected ||
        prev.replyTargetUnavailable ||
        (prev.parent ?? prev.id) != row.root.id ||
        prev.topic != row.root.topic ||
        !current.created.isAfter(prev.created)) {
      break;
    }
    before.add(prev);
    current = prev;
  }
  // The first item in the tail is already the featured return.
  final after = conversationTail(
    board,
    row,
  ).takeWhile((item) => !item.replyTargetUnavailable).skip(1).toList();
  if (before.isEmpty && after.isEmpty) return null;
  return (before: before.reversed.toList(), after: after);
}

/// Read the proposal and its reason in the writer's words. Each part opens
/// its own exact turn, and only the current proposal gets inline actions.
class _ProfileMoveCard extends StatelessWidget {
  const _ProfileMoveCard({
    required super.key,
    required this.row,
    required this.onOpen,
  });

  final _ProfileMove row;
  final ValueChanged<Entry> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final answer = row.choice.answer;
    final target = row.target;
    final radius = BorderRadius.circular(14);
    Widget passage(Entry entry, String label, {bool current = false}) {
      final isSource = entry.id == target.id;
      return Material(
        color: isSource ? c.surfaceContainerLow : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          key: ValueKey('live-profile-move-open-${entry.id}'),
          onTap: () => onOpen(entry),
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    Text(
                      isSource ? label : '$label · ${entry.move!.label}',
                      style: TextStyle(
                        color: current ? c.primary : c.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        height: 1.55,
                      ),
                    ),
                    if (isSource)
                      Icon(
                        Icons.format_quote_rounded,
                        color: c.onSurfaceVariant,
                        size: 19,
                      )
                    else
                      Text(
                        _age(context, entry.created),
                        style: TextStyle(
                          fontSize: 13,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                _EntryWords(
                  entry,
                  child: Text(
                    entry.body,
                    maxLines: current ? 6 : 3,
                    overflow: TextOverflow.ellipsis,
                    textDirection: contentDirection(entry.body, null),
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.65,
                      color: isSource || current
                          ? c.onSurface
                          : c.onSurfaceVariant,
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
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            passage(
              target,
              target.invitesMoves
                  ? context.tr('لو مكاني؟')
                  : target.parent == null
                  ? context.tr('المنشور الأصلي')
                  : context.tr('التعليق الأصلي'),
            ),
            if (row.choice.previous case final previous?) ...[
              passage(previous, context.tr('اختيار سابق')),
              const Divider(height: 2, indent: 12, endIndent: 12),
            ],
            passage(answer, context.tr('أول خطوة مقترحة'), current: true),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: ValueKey('live-profile-move-context-${answer.id}'),
                onPressed: () => onOpen(answer),
                icon: const Icon(Icons.forum_outlined, size: 19),
                label: Text(context.tr('اقرأ النقاش كامل')),
              ),
            ),
            const Divider(height: 2),
            _EntryActions(
              entryId: answer.id,
              inThread: true,
              hidden: _nameless91(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// The selected speaker always has the same bubble colour and alignment.
/// Only actual linked responses can supply the next two turns.
class _ProfileScene extends StatelessWidget {
  const _ProfileScene({
    required super.key,
    required this.entry,
    required this.validUpdates,
    required this.hasEcho,
    required this.hasEffect,
    required this.prompt,
    required this.feedback,
    required this.next,
    required this.returning,
    required this.earlier,
    required this.later,
    required this.toggle,
    required this.self,
    required this.hidden,
    required this.read,
  });

  final Entry entry;
  final Set<String> validUpdates;
  final bool Function(String id) hasEcho;
  final bool Function(String id) hasEffect;
  final Entry? prompt, feedback, next;
  final List<Entry> earlier, later;
  final VoidCallback? toggle;
  final bool self, hidden, returning;
  final VoidCallback read;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[entry.topic]!;
    final post = entry.parent == null;
    final title = post && !returning
        ? entry.kind == 'story'
              ? context.tr('حكاية في {0}', [topic.label])
              : topic.label
        : context.tr('مقتطف من نقاش عن {0}', [topic.label]);
    final intent = (post ? entry : prompt)?.intent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: c.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.5,
                      fontWeight: FontWeight.bold,
                      color: c.primary,
                    ),
                  ),
                  Text(
                    _age(context, returning ? next!.created : entry.created),
                    style: TextStyle(fontSize: 14, color: c.onSurfaceVariant),
                  ),
                ],
              ),
              if (intent != null)
                Text(intent.label, style: TextStyle(color: c.onSurfaceVariant))
              else if (post && !returning && entry.invitesMoves)
                Text(
                  context.tr('لو مكاني؟'),
                  style: TextStyle(color: c.primary),
                ),
              if (toggle != null)
                TextButton(
                  key: const ValueKey('live-profile-more'),
                  onPressed: toggle,
                  child: Text(
                    earlier.isEmpty && later.isEmpty
                        ? context.tr('شوف باقي الحوار')
                        : context.tr('عرض المقتطف'),
                  ),
                ),
              for (final item in earlier) _additional(context, item),
              if (prompt case final source?)
                _turn(
                  context,
                  source,
                  source.authorId == entry.authorId
                      ? context.tr('نفس الشخص')
                      : _other91(context, source),
                  focus: source.authorId == entry.authorId,
                ),
              if (entry.replyTargetUnavailable)
                Text(context.tr('المشاركة دي مبقتش متاحة.')),
              if (returning)
                InkWell(
                  key: ValueKey('live-profile-return-${next!.id}'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: read,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _sequence(context, c, post),
                  ),
                )
              else
                ..._sequence(context, c, post),
              for (final item in later) _additional(context, item),
              TextButton(
                key: ValueKey('live-profile-read-${entry.id}'),
                onPressed: read,
                child: Text(
                  post
                      ? context.tr('افتح النقاش')
                      : context.tr('اقرأ الموقف كامل'),
                ),
              ),
              const Divider(),
              // Respond to the last visible words of this person.
              _EntryActions(
                entryId:
                    later
                        .where((item) => item.authorId == entry.authorId)
                        .lastOrNull
                        ?.id ??
                    next?.id ??
                    entry.id,
                inThread: true,
                hidden: hidden,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _sequence(BuildContext context, ColorScheme c, bool post) => [
    if (post && !returning)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: _words(entry, c.onSurface, post: true),
      )
    else
      _turn(
        context,
        entry,
        returning
            ? self
                  ? context.tr('كلامك في البداية')
                  : context.tr('كلامه في البداية')
            : self
            ? context.tr('ردّك')
            : context.tr('ردّ نفس الشخص'),
        focus: true,
      ),
    if (feedback case final back?)
      _turn(context, back, context.tr('تعقيب من الطرف التاني')),
    if (next case final response?)
      _turn(
        context,
        response,
        self ? context.tr('ردّك بعدها') : context.tr('ردّ نفس الشخص بعدها'),
        focus: true,
      ),
  ];

  Widget _additional(BuildContext context, Entry item) {
    final focus = item.authorId == entry.authorId;
    return _turn(
      context,
      item,
      focus
          ? self
                ? context.tr('أنت')
                : context.tr('نفس الشخص')
          : _other91(context, item),
      focus: focus,
    );
  }

  Widget _turn(
    BuildContext context,
    Entry item,
    String label, {
    bool focus = false,
  }) {
    final c = Theme.of(context).colorScheme;
    final color = focus ? c.onPrimaryContainer : c.onSurface;
    return Container(
      margin: EdgeInsetsDirectional.only(
        top: 9,
        start: focus ? 16 : 0,
        end: focus ? 0 : 16,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: focus ? c.primaryContainer : c.surfaceContainerLow,
        borderRadius: BorderRadiusDirectional.only(
          topStart: Radius.circular(focus ? 16 : 4),
          topEnd: Radius.circular(focus ? 4 : 16),
          bottomStart: const Radius.circular(16),
          bottomEnd: const Radius.circular(16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 2,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: focus ? color : c.onSurfaceVariant,
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (item.invitesMoves)
                Text(context.tr('لو مكاني؟'), style: TextStyle(color: color))
              else if (item.move case final move?)
                _MoveLabel(move)
              else if (item.outcome case final outcome?
                  when validUpdates.contains(item.id))
                Text(
                  outcome.label,
                  key: ValueKey('live-profile-update-${item.id}'),
                  style: TextStyle(color: color, fontSize: 14, height: 1.5),
                )
              else if (item.understanding case final echo?
                  when hasEcho(item.id))
                Text(
                  echo.label,
                  key: ValueKey('live-profile-understanding-label-${item.id}'),
                  style: TextStyle(color: color, fontSize: 14, height: 1.5),
                )
              else if (item.publicEffect case final effect?
                  when hasEffect(item.id))
                Text(
                  effect.label,
                  key: ValueKey('live-profile-effect-label-${item.id}'),
                  style: TextStyle(color: color, fontSize: 14, height: 1.5),
                )
              else if (item.replyStyle case final style?)
                Text(
                  style.label,
                  key: ValueKey('live-profile-style-${item.id}'),
                  style: TextStyle(color: color, fontSize: 14, height: 1.5),
                ),
            ],
          ),
          const SizedBox(height: 3),
          _words(item, color),
        ],
      ),
    );
  }

  Widget _words(Entry item, Color color, {bool post = false}) {
    final key = ValueKey('live-profile-line-${item.id}');
    if (item.practice case final practice?) {
      return _EntryWords(
        item,
        child: KeyedSubtree(
          key: key,
          child: _PracticeBody(practice, compact: true),
        ),
      );
    }
    return _EntryWords(
      item,
      child: Text(
        item.body,
        key: key,
        textDirection: contentDirection(item.body, null),
        maxLines: post ? 9 : 6,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: post ? 17 : 16, height: 1.65, color: color),
      ),
    );
  }
}
