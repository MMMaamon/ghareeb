part of 'network.dart';

final _roles68Cache = Expando<List<RolePair>>();
List<RolePair> _roles68(Community board) =>
    _roles68Cache[board] ??= rolePairs(board, _circleIndex(board));

class _RoleLink68 extends ConsumerWidget {
  const _RoleLink68({this.person, required this.hidden, this.rail = false});
  final String? person;
  final bool hidden, rail;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    if (!_community72(ref) ||
        board?.me == null ||
        !_roles68(
          board!,
        ).any((pair) => person == null || pair.includes(person!))) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      key: ValueKey(
        rail
            ? 'roles68-rail'
            : person == null
            ? 'roles68-discover'
            : 'roles68-profile',
      ),
      onPressed: () {
        if (!canOpenPage(context) ||
            ref.read(liveProvider).me?.id != board.me!.id) {
          return;
        }
        pushPage<void>(
          context,
          (_) => _Roles68(person: person, hidden: hidden, viewer: board.me!.id),
          private: true,
        );
      },
      icon: const SizedBox(
        width: 36,
        height: 32,
        child: CharacterScene.repair(),
      ),
      label: Text(
        context.tr('لما الأدوار تتبدّل'),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _Roles68 extends ConsumerStatefulWidget {
  const _Roles68({required this.viewer, required this.hidden, this.person});
  final bool hidden;
  final String? person;
  final String viewer;
  @override
  ConsumerState<_Roles68> createState() => _Roles68State();
}

class _Roles68State extends ConsumerState<_Roles68> {
  (String, String)? current;
  bool mine = false;
  bool flip = false;
  late bool hidden = widget.hidden;
  @override
  Widget build(BuildContext context) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    if (board == null || board.me?.id != widget.viewer || !_community72(ref)) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final c = Theme.of(context).colorScheme;
    final person = mine ? widget.viewer : widget.person;
    final pairs = _roles68(
      board,
    ).where((p) => person == null || p.includes(person)).toList();
    final chosen = current == null
        ? pairs.firstOrNull
        : pairs.where((p) => p.id == current).firstOrNull;
    final pair = chosen == null
        ? null
        : person == null
        ? chosen
        : chosen.focus(person);
    final index = pair == null ? -1 : pairs.indexWhere((p) => p.id == pair.id);
    void advance() {
      setState(() {
        current = pairs[(index + 1) % pairs.length].id;
        flip = false;
      });
    }

    Widget content(RolePair pair) {
      final shown = flip ? pair.focus(pair.second) : pair;
      final speaker = shown.first;
      String label(String id) {
        if (id == widget.viewer) return context.tr('أنت');
        if (!hidden) return board.members[id]!.name;
        return id == speaker
            ? context.tr('صاحب الموقف الأول')
            : context.tr('صاحب الموقف التاني');
      }

      final dark = c.brightness == Brightness.dark;
      final secondary = dark
          ? const Color(0xff89e0cb)
          : const Color(0xff116a5a);
      Color tone(String id) => id == speaker ? c.primary : secondary;
      Widget words(Entry e, {bool reply = false}) {
        final color = tone(e.authorId);
        final leading = e.authorId == speaker;
        return Container(
          key: ValueKey('roles68-words-${e.id}'),
          margin: EdgeInsetsDirectional.only(
            start: leading ? 0 : 12,
            end: leading ? 12 : 0,
            bottom: 7,
          ),
          child: Material(
            color: Color.alphaBlend(
              color.withValues(alpha: dark ? .13 : .065),
              c.surface,
            ),
            borderRadius: BorderRadiusDirectional.only(
              topStart: Radius.circular(leading ? 4 : 16),
              topEnd: Radius.circular(leading ? 16 : 4),
              bottomStart: const Radius.circular(16),
              bottomEnd: const Radius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 5, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      key: ValueKey('roles68-speaker-${e.id}'),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 40),
                        foregroundColor: color,
                      ),
                      onPressed: () => _profile(
                        context,
                        e.authorId,
                        fromEntry: e,
                        revealed: !hidden || e.authorId == widget.viewer,
                      ),
                      child: Text(
                        label(e.authorId),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    key: ValueKey('roles68-open-${e.id}'),
                    onTap: () => _thread(context, e.id, hidden: hidden),
                    child: _CircleWords(e, compact: true),
                  ),
                  if (reply) ...[
                    const SizedBox(height: 4),
                    _EntryActions(
                      entryId: e.id,
                      inThread: true,
                      hidden: hidden,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }

      Widget moment(Encounter row, bool first) {
        final topic = topics[row.root.topic];
        final ink = tone(row.root.authorId);
        return Paper(
          padding: const EdgeInsets.fromLTRB(11, 12, 11, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CharacterPose(index: first ? 2 : 4, size: 39, fallback: ''),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      first ? context.tr('مرّة حكى') : context.tr('ومرّة ردّ'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                  ),
                  if (topic != null)
                    Flexible(
                      fit: FlexFit.loose,
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(
                          topic.label,
                          style: TextStyle(
                            color: topicInk(context, topic),
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 9),
              words(row.root),
              words(row.response, reply: true),
              if (row.followUp case final update?) words(update),
              TextButton.icon(
                key: ValueKey('roles68-path-${row.response.id}'),
                onPressed: () =>
                    _openBranch68(context, row.response.id, hidden: hidden),
                icon: const Icon(Icons.forum_outlined, size: 18),
                label: Text(context.tr('الحوار خطوة بخطوة')),
              ),
            ],
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 2,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: const ValueKey('roles68-swap'),
                icon: const Icon(Icons.swap_horiz_rounded),
                onPressed: () => setState(() => flip = !flip),
                label: Text(context.tr('ابدأ بالتاني')),
              ),
              if (pairs.length > 1)
                FilledButton.tonal(
                  key: const ValueKey('roles68-next'),
                  onPressed: advance,
                  child: Text(context.tr('موقفين تانيين')),
                ),
            ],
          ),
          const SizedBox(height: 5),
          LayoutBuilder(
            builder: (context, constraints) {
              final a = moment(shown.started, true);
              final b = moment(shown.answered, false);
              if (constraints.maxWidth >= 830 &&
                  MediaQuery.textScalerOf(context).scale(16) <= 20) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: a),
                    const SizedBox(width: 14),
                    Expanded(child: b),
                  ],
                );
              }
              return Column(children: [a, const SizedBox(height: 12), b]);
            },
          ),
        ],
      );
    }

    return Scaffold(
      key: const ValueKey('roles68'),
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(context.tr('لما الأدوار تتبدّل')),
        ),
        actions: [
          if (widget.hidden)
            IconButton(
              key: const ValueKey('roles68-mask'),
              icon: Icon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              tooltip: hidden
                  ? context.tr('إظهار الألقاب')
                  : context.tr('إخفاء الألقاب'),
              onPressed: () => setState(() => hidden = !hidden),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1060),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 44),
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 68,
                      height: 51,
                      child: CharacterScene.repair(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr(
                          'نفس الاتنين في موقفين. كل واحد فيهم حكى مرّة وردّ على التاني مرّة.',
                        ),
                        style: TextStyle(
                          color: c.onSurface,
                          fontWeight: FontWeight.w600,
                          height: 1.6,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.person == null)
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final selected in [false, true])
                        ChoiceChip(
                          key: ValueKey('roles68-filter-$selected'),
                          showCheckmark: false,
                          label: Text(
                            selected
                                ? context.tr('أنا معاهم')
                                : context.tr('الكل'),
                          ),
                          selected: mine == selected,
                          onSelected: (_) => setState(() {
                            mine = selected;
                            current = null;
                            flip = false;
                          }),
                        ),
                    ],
                  ),
                if (pair == null) ...[
                  const SizedBox(height: 22),
                  Text(
                    context.tr(
                      'هنا هتشوف حوارين لما كل واحد يردّ على منشور للتاني.',
                    ),
                  ),
                  if (pairs.isNotEmpty)
                    TextButton(
                      onPressed: advance,
                      child: Text(context.tr('موقفين تانيين')),
                    ),
                ] else
                  content(pair),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
