part of 'network.dart';

Future<void> _openPeople69(BuildContext context) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final viewer = scope.read(liveProvider).me?.id;
  if (viewer == null || !_scopeCommunity72(scope)) return;
  await pushPage<void>(context, (_) => _People69(viewer), private: true);
}

String _reason69(MeetingKind kind) => switch (kind) {
  MeetingKind.common => tr('نفس الخطوة'),
  MeetingKind.another => tr('طريق تاني'),
  MeetingKind.recurring => tr('اتكلمتوا قبل كده'),
  MeetingKind.difference => tr('اختلف معاك'),
};

class _People69 extends ConsumerStatefulWidget {
  const _People69(this.viewer);
  final String viewer;
  @override
  ConsumerState<_People69> createState() => _PeopleState69();
}

class _PeopleState69 extends ConsumerState<_People69> {
  MeetingKind? filter;
  late bool hidden = ref.read(_names91) == Names91.hidden;
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final board = s.board;
    if (board == null || s.me?.id != widget.viewer || !_community72(ref)) {
      return const Scaffold();
    }
    final c = Theme.of(context).colorScheme;
    final skipped = ref.watch(_discoveryDismissals67);
    final rows = meetings(
      board,
      _circleIndex(board),
    ).where((row) => !skipped.contains(row.person));
    final choices = <MeetingKind?>{null, ...rows.map((e) => e.kind)};

    final comparisons = <(String, Json, Json)>[];
    final rounds = s.place69['rounds'];
    final custom = {
      for (final q in _prompts70(s)) q['id'] as String: q['prompt'] as String,
    };
    // Free-form actions are not equivalent just because both people used
    // the catch-all choice. Their own words should supply the comparison.
    MeetingKind? explicitStep(String id, Json mine, Json other) {
      final free = custom.containsKey(id) ? 2 : 3;
      if (mine['vote'] == free || other['vote'] == free) return null;
      return mine['vote'] == other['vote']
          ? MeetingKind.common
          : MeetingKind.another;
    }

    if (rounds is Json) {
      for (final id in [...custom.keys, ...placeRounds69.keys]) {
        final answers = (rounds[id] as List? ?? const []).whereType<Json>();
        final mine = answers
            .where((a) => a['member'] == widget.viewer)
            .firstOrNull;
        if (mine == null) continue;
        for (final answer in answers) {
          if (answer == mine ||
              skipped.contains(answer['member']) ||
              !board.members.containsKey(answer['member'])) {
            continue;
          }
          choices.add(explicitStep(id, mine, answer));
          comparisons.add((id, mine, answer));
        }
      }
    }
    final kind = choices.contains(filter) ? filter : null;
    if (kind != null) {
      comparisons.removeWhere((pair) {
        return kind != explicitStep(pair.$1, pair.$2, pair.$3);
      });
    }
    final seen = <String>{};
    final selected = rows
        .where((r) => (kind == null || r.kind == kind) && seen.add(r.person))
        .toList();
    Widget textRow(String label, String body, Color color) => Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              height: 1.65,
            ),
          ),
          Text(
            body,
            textDirection: contentDirection(body, null),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 16, height: 1.65, color: c.onSurface),
          ),
        ],
      ),
    );
    final second = c.brightness == Brightness.light
        ? const Color(0xff146859)
        : const Color(0xff83e4c9);
    Widget sample(Entry e, String label, Color color) => InkWell(
      key: ValueKey('people69-open-${e.id}-${e.authorId}'),
      onTap: () => _thread(context, e.id, hidden: hidden),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      height: 1.6,
                    ),
                  ),
                ),
                Icon(Icons.open_in_new, size: 16, color: color),
              ],
            ),
            _CircleWords(e, compact: true),
          ],
        ),
      ),
    );
    Widget story(Meeting m) {
      final title = hidden
          ? context.tr('بكلامه')
          : board.members[m.person]!.name;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Paper(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _reason69(m.kind),
                style: TextStyle(
                  fontSize: 18,
                  color: c.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (m.earlier == null)
                sample(
                  m.prompt,
                  m.prompt.authorId == widget.viewer
                      ? context.tr('كلامك')
                      : context.tr('الموقف'),
                  c.onSurfaceVariant,
                ),
              if (m.mine case final mine?)
                sample(mine, context.tr('ردّك'), c.primary),
              if (m.earlier case final earlier?)
                sample(earlier, context.tr('في نقاش سابق'), c.onSurfaceVariant),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: second.withValues(alpha: .07),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: sample(m.theirs, title, second),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    key: ValueKey('people69-profile-${m.person}'),
                    onPressed: () =>
                        _profile(context, m.person, revealed: !hidden),
                    icon: const SizedBox(
                      width: 38,
                      height: 28,
                      child: CharacterScene.listen(),
                    ),
                    label: Text(context.tr('شوف مواقفه')),
                  ),
                  _CircleFollow(
                    entry: m.theirs,
                    hidden: hidden,
                    placement: 'people69',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    Widget decision((String, Json, Json) turn) {
      final (id, mine, other) = turn;
      final step = explicitStep(id, mine, other);
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Paper(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                step == null
                    ? context.tr('نفس الموقف من ناحيتين')
                    : _reason69(step),
                style: TextStyle(
                  color: c.primary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                custom[id] ?? context.tr(placeRounds69[id]!.prompt),
                style: TextStyle(
                  fontSize: 15,
                  height: 1.6,
                  color: c.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              textRow(context.tr('ردّك'), mine['action'] as String, c.primary),
              textRow(
                hidden
                    ? context.tr('بكلامه')
                    : board.members[other['member']]!.name,
                other['action'] as String,
                second,
              ),
              Wrap(
                spacing: 6,
                children: [
                  FilledButton.tonal(
                    key: ValueKey("people71-$id-${other['member']}"),
                    onPressed: () => _compare71(
                      context,
                      scenario: id,
                      person: other['member'] as String,
                    ),
                    child: Text(context.tr('قارن الأسباب')),
                  ),
                  TextButton(
                    onPressed: () => _profile(
                      context,
                      other['member'] as String,
                      revealed: !hidden,
                    ),
                    child: Text(context.tr('شوف مواقفه')),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final widgets = <Widget>[
      if (comparisons.isNotEmpty) decision(comparisons.first),
      ...selected.map(story),
      ...comparisons.skip(1).map(decision),
    ];
    return Scaffold(
      key: const ValueKey('people69'),
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(context.tr('اكتشف ناس من مواقفهم')),
        ),
        actions: [
          if (ref.watch(_names91) == Names91.hidden)
            IconButton(
              key: const ValueKey('people69-toggle'),
              tooltip: hidden
                  ? context.tr('إظهار الألقاب')
                  : context.tr('إخفاء الألقاب'),
              onPressed: () => setState(() => hidden = !hidden),
              icon: Icon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 50),
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _EvidenceDeck74(viewer: widget.viewer, hidden: hidden),
                    if (widgets.isNotEmpty) ...[
                      Row(
                        children: [
                          const SizedBox(
                            width: 70,
                            height: 54,
                            child: CharacterScene.invite(),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              context.tr(
                                'شوف إيه اللي جمعكم، وارجع للكلام في مكانه.',
                              ),
                              style: TextStyle(
                                color: c.onSurface,
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                                height: 1.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (choices.length > 1)
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final k in choices)
                              ChoiceChip(
                                showCheckmark: false,
                                label: Text(
                                  k == null ? tr('الكل') : _reason69(k),
                                ),
                                selected: k == kind,
                                onSelected: (_) => setState(() => filter = k),
                              ),
                          ],
                        ),
                      const SizedBox(height: 8),
                      widgets.first,
                    ],
                  ],
                ),
                ...widgets.skip(1),
                FilledButton.tonal(
                  onPressed: () => _openPlace69(context),
                  child: Text(context.tr('لو كنت مكاني')),
                ),
                TextButton(
                  onPressed: () => _openCircle(context, hidden),
                  child: Text(context.tr('ناس من المواقف')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
