part of 'network.dart';

// A community is read by who is talking in it. Nicknames and drawings are
// invented here to begin with, so they stand beside the words from the start.
// Reading without them is still possible, for anyone who prefers it.

enum Names91 { shown, hidden }

const _namesKey91 = 'ghareeb.names91';

/// Kept on this device, like the colours. Nobody else is told.
final _names91 = NotifierProvider<_NamesChoice91, Names91>(_NamesChoice91.new);

class _NamesChoice91 extends DeviceAppearance<Names91> {
  _NamesChoice91() : super('names91', Names91.values, Names91.shown);
}

/// For a page about to open. A page on the screen watches the choice itself.
bool _nameless91(BuildContext context) =>
    ProviderScope.containerOf(context, listen: false).read(_names91) ==
    Names91.hidden;

Future<void> _setNameless91(BuildContext context, WidgetRef ref, bool on) =>
    tryAction(
      context,
      () => ref
          .read(_names91.notifier)
          .change(on ? Names91.hidden : Names91.shown),
    );

class _NamesSwitch91 extends ConsumerWidget {
  const _NamesSwitch91();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchListTile(
    key: const ValueKey('names91'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    title: Text(context.tr('اقرا من غير ألقاب')),
    subtitle: Text(
      context.tr('تعرف الناس من كلامهم الأول. اختيارك على الجهاز ده بس.'),
    ),
    value: ref.watch(_names91) == Names91.hidden,
    onChanged: (on) => _setNameless91(context, ref, on),
  );
}

String _listed91(BuildContext context, Iterable<String> items) =>
    items.join(switch (Localizations.localeOf(context).languageCode) {
      'ar' => '، ',
      'zh' => '、',
      _ => ', ',
    });

/// The other side of a quoted exchange: a nickname, unless the reader chose
/// to read without them.
String _other91(BuildContext context, Entry entry) {
  final board = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(liveProvider).board;
  if (entry.authorId == board?.me?.id) return context.tr('أنت');
  return (_nameless91(context) ? null : board?.members[entry.authorId]?.name) ??
      context.tr('الطرف التاني');
}

/// Who said the words below, small enough to stand inside another card.
class _Who91 extends ConsumerWidget {
  const _Who91(this.entry, {this.ink});
  final Entry entry;
  final Color? ink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(
      liveProvider.select((s) => s.board?.members[entry.authorId]),
    );
    if (member == null) return const SizedBox.shrink();
    final mine = ref.watch(
      liveProvider.select((s) => s.me?.id == entry.authorId),
    );
    final c = Theme.of(context).colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        container: true,
        button: true,
        child: InkWell(
          key: ValueKey('who91-${entry.id}'),
          borderRadius: BorderRadius.circular(12),
          onTap: () =>
              _profile(context, member.id, revealed: true, fromEntry: entry),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(0, 4, 8, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: PersonaAvatar(index: member.avatar, size: 28),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    mine ? context.tr('أنت') : member.name,
                    style: TextStyle(
                      color: ink ?? c.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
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

/// Nobody has written here yet. The page asks for words, never for a choice.
class _FirstPost91 extends StatelessWidget {
  const _FirstPost91();

  static const _starts = [
    _StoryStart.today,
    _StoryStart.vent,
    _StoryStart.opinion,
  ];

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Paper(
      key: const ValueKey('first91'),
      padding: const EdgeInsetsDirectional.fromSTEB(6, 12, 6, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 4),
            child: Row(
              children: [
                const SizedBox(
                  width: 62,
                  height: 52,
                  child: CharacterScene.invite(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          context.tr('ابدأ إنت الكلام'),
                          style: const TextStyle(
                            fontSize: 18,
                            height: 1.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        context.tr(
                          'لسه محدش كتب هنا. أول موقف ممكن يبقى بتاعك.',
                        ),
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final start in _starts)
            ListTile(
              key: ValueKey('first91-${start.name}'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: PersonaAvatar(index: start.pose, size: 38),
              title: Text(
                start.label(context),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(start.question(context)),
              trailing: Icon(Icons.edit_outlined, size: 20, color: c.primary),
              onTap: () => _composeLive(context, storyStart: start),
            ),
        ],
      ),
    );
  }
}

/// A plain way in for a friend. The link holds nothing about who sent it.
Future<void> _sendSite91(BuildContext context) async {
  final text = [
    context.tr('بجرّب غريب، مكان بنحكي فيه مواقف ونتناقش من غير أسماء حقيقية.'),
    _site75,
  ].join('\n');
  if (canSend82 && await send82(text)) return;
  if (context.mounted) await _copy75(context, text);
}

class _Invite91 extends StatelessWidget {
  const _Invite91();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.primaryContainer.withValues(alpha: .38),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 13, 14, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('اعزم حد تحب تتكلم معاه'),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                height: 1.5,
              ),
            ),
            Text(
              context.tr('هيدخل بلقب ورسمة زيك، واللينك مش بيقول مين بعته.'),
              style: TextStyle(color: c.onSurfaceVariant, height: 1.55),
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              key: const ValueKey('invite91'),
              onPressed: () => _sendSite91(context),
              icon: Icon(
                canSend82 ? Icons.ios_share_rounded : Icons.copy_rounded,
                size: 19,
              ),
              label: Text(
                canSend82
                    ? context.tr('ابعت الدعوة')
                    : context.tr('انسخ الدعوة'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One small way to every question and game, after the people.
class _Questions91 extends ConsumerWidget {
  const _Questions91({this.waiting});
  final Widget? waiting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    if (s.board?.me == null) return const Scaffold();
    final real = _meetOn88(ref);
    return ListView(
      key: const ValueKey('questions91'),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 40),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                if (real) const _Stranger88() else const _DrawnDoor94(),
                if (real && ref.watch(_meetProvider88) != null)
                  const _MetDoor88(),
                // The same first three questions, said to a newcomer.
                if (!ref.watch(_introSkipped75) && _newHere75(s))
                  _Invitation75(
                    state: s,
                    skip: ref.read(_introSkipped75.notifier).skip,
                  )
                else
                  _PlaceFeature70(s),
                if (real) const _DayRow90() else _DailyQuestion(),
                ?waiting,
                Center(
                  child: TextButton(
                    key: const ValueKey('discover69-welcome'),
                    onPressed: () => _openWelcome69(context),
                    child: Text(context.tr('بدايتك في غريب')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A member as the others meet them: the character, the nickname, and what
/// they wrote. What their answers say about them is one step further.
class _Person91 extends ConsumerStatefulWidget {
  const _Person91({
    super.key,
    required this.author,
    required this.board,
    required this.onMessage,
    required this.onMore,
    this.origin,
  });
  final Member author;
  final Community board;
  final VoidCallback onMessage, onMore;
  final String? origin;

  @override
  ConsumerState<_Person91> createState() => _PersonState91();
}

class _PersonState91 extends ConsumerState<_Person91> {
  String? section;
  String get person => widget.author.id;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final state = ref.watch(liveProvider);
    final self = state.me?.id == person;
    final index = _circleIndex(widget.board);
    final own =
        widget.board.entries.values
            .where((e) => e.authorId == person && index.visible(e.id))
            .toList()
          ..sort(_byNewest);
    final archive = state.history92?['person:$person'] as Json?;
    List<Entry> part(String field, List<Entry> fallback) {
      final ids = (archive?[field] as Json?)?['ids'] as List?;
      if (ids == null) return fallback;
      return [
        for (final id in ids)
          if (widget.board.entries[id] case final entry?) entry,
      ];
    }

    final posts = part('posts', own.where((e) => e.parent == null).toList());
    final answers = part(
      'answers',
      own.where((e) => e.parent != null).toList(),
    );
    final nameless = ref.watch(_names91) == Names91.hidden;
    final groups = _lenses93(widget.board, person);
    final interactions = {...groups}..remove(_Lens93.together);
    final shared = groups[_Lens93.together];
    final initial = interactions.isNotEmpty
        ? 'people94'
        : shared != null
        ? 'together94'
        : posts.isEmpty && answers.isNotEmpty
        ? 'person91-replies'
        : 'person91-posts';
    final choice = section ?? initial;
    final second = choice == 'person91-replies';
    final dialogue = choice == 'people94' || choice == 'together94';
    final rows = dialogue
        ? const <Entry>[]
        : second
        ? answers
        : posts;
    final lenses = choice == 'together94'
        ? <_Lens93, List<_Moment92>>{
            if (shared != null) _Lens93.together: shared,
          }
        : interactions;
    final counts = <String, int>{};
    for (final e in own) {
      if (topics.containsKey(e.topic)) {
        counts[e.topic] = (counts[e.topic] ?? 0) + 1;
      }
    }
    final favourite = _listed91(
      context,
      ((archive?['topics'] as List?)?.whereType<String>().where(
                topics.containsKey,
              ) ??
              (counts.keys.toList()
                ..sort((a, b) => counts[b]!.compareTo(counts[a]!))))
          .take(3)
          .map((t) => topics[t]!.label),
    );

    String named(String label, int n) => n == 0
        ? label
        : '$label · ${MaterialLocalizations.of(context).formatDecimal(n)}';
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView.builder(
          key: PageStorageKey((
            'person91',
            person,
            choice,
            dialogue
                ? null
                : (archive?[second ? 'answers' : 'posts'] as Json?)?['after'],
          )),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
          itemCount: rows.length + (archive != null && rows.length > 5 ? 2 : 1),
          itemBuilder: (context, i) {
            if (i > rows.length) {
              return _Pager92(second ? 'answers' : 'posts', footer: true);
            }
            if (i > 0) {
              return _CirclePost(
                key: ValueKey('person91-row-${rows[i - 1].id}'),
                entry: rows[i - 1],
                board: widget.board,
                hidden: false,
                others: nameless,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _face(context, state, self, favourite),
                const SizedBox(height: 10),
                _Sections94(
                  {
                    'people94': context.tr('مع الناس'),
                    'person91-posts': named(
                      self ? context.tr('مواقفي') : context.tr('مواقفه'),
                      archive?['postCount'] as int? ?? posts.length,
                    ),
                    'person91-replies': named(
                      self ? context.tr('ردودي') : context.tr('ردوده'),
                      archive?['replyCount'] as int? ?? answers.length,
                    ),
                    if (!self) 'together94': context.tr('بينكم'),
                  },
                  choice,
                  (tab) => setState(() => section = tab),
                ),
                const SizedBox(height: 10),
                if (dialogue) ...[
                  if (lenses.isNotEmpty)
                    _Conversations92(
                      key: ValueKey(choice),
                      board: widget.board,
                      person: person,
                      hidden: nameless,
                      groups: lenses,
                      origin: widget.origin,
                    )
                  else
                    Paper(
                      child: Column(
                        children: [
                          const SizedBox(
                            height: 64,
                            child: CharacterScene.listen(),
                          ),
                          Text(
                            choice == 'together94'
                                ? context.tr('لسه مفيش حوار بينكم.')
                                : context.tr(
                                    'هنا هتظهر المواقف اللي فيها ردّ وأخذ وعطا.',
                                  ),
                            textAlign: TextAlign.center,
                          ),
                          TextButton(
                            onPressed: () => setState(
                              () =>
                                  section = posts.isEmpty && answers.isNotEmpty
                                  ? 'person91-replies'
                                  : 'person91-posts',
                            ),
                            child: Text(context.tr('كل المشاركات')),
                          ),
                        ],
                      ),
                    ),
                ],
                if (_community72(ref) && choice != 'person91-replies')
                  _ProfilePlace70(person: person),
                if (!dialogue && archive != null)
                  _Pager92(second ? 'answers' : 'posts'),
                if (!dialogue && rows.isEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      self
                          ? context.tr('اللي هتكتبه هيظهر هنا.')
                          : context.tr('لسه مفيش كلام هنا.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
                    ),
                  ),
                  if (self && !second)
                    Center(
                      child: FilledButton.icon(
                        key: const ValueKey('person91-write'),
                        onPressed: () => _composeLive(context),
                        icon: const Icon(Icons.edit_outlined, size: 19),
                        label: Text(context.tr('اكتب أول منشور')),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _face(
    BuildContext context,
    LiveState state,
    bool self,
    String favourite,
  ) {
    final c = Theme.of(context).colorScheme;
    final talks = state.talksTo(person);
    final following = state.following.contains(person);
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    final short = MediaQuery.sizeOf(context).height < 520;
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
          ExcludeSemantics(
            child: SizedBox(
              height: short ? 82 : 112,
              child: FogScene(
                key: const ValueKey('person91-scene'),
                glimpse: Glimpse(look: widget.author.avatar),
                ghost: short ? 72 : 102,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              children: [
                Text(
                  widget.author.name,
                  key: const ValueKey('live-profile-name'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.4,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (favourite.isNotEmpty)
                  Text(
                    context.tr('أكتر الكلام عن: {0}', [favourite]),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: large ? 8 : 6,
                  children: [
                    if (self) ...[
                      FilledButton.icon(
                        key: const ValueKey('profile-design86'),
                        onPressed: () => _openDesign86(context),
                        icon: const Icon(Icons.brush_outlined, size: 19),
                        label: Text(context.tr('صمّم شخصيتك')),
                      ),
                      FilledButton.tonal(
                        key: const ValueKey('portrait-friendship'),
                        onPressed: () => _openTies67(context),
                        child: Text(context.tr('أصحابي')),
                      ),
                    ] else ...[
                      _Follow(memberId: person),
                      if (_community72(ref)) _BookmarkPerson93(person),
                      if (talks)
                        FilledButton.tonalIcon(
                          key: const ValueKey('live-profile-chat'),
                          onPressed: widget.onMessage,
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 19,
                          ),
                          label: Text(context.tr('رسالة')),
                        ),
                    ],
                    TextButton.icon(
                      icon: const Icon(Icons.auto_stories_outlined, size: 18),
                      key: const ValueKey('person91-more'),
                      onPressed: widget.onMore,
                      label: Text(context.tr('بصمة الشخصية')),
                    ),
                  ],
                ),
                if (!self && following && !talks)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      context.tr('الرسائل هتتفتح لما يتابعك هو كمان.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: c.onSurfaceVariant,
                        height: 1.6,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
