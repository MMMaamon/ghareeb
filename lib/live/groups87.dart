part of 'network.dart';

// Open groups. Any member can make one, find one and join it. The private,
// sealed groups between friends stay as they are and are listed beside them.

/// Drawn marks instead of pictures, for the same reason members have none.
const _markIcons87 = <IconData>[
  Icons.forum_outlined,
  Icons.menu_book_outlined,
  Icons.work_outline_rounded,
  Icons.school_outlined,
  Icons.sports_esports_outlined,
  Icons.music_note_outlined,
  Icons.movie_outlined,
  Icons.local_cafe_outlined,
  Icons.directions_bike_outlined,
  Icons.lightbulb_outline_rounded,
  Icons.flight_takeoff_outlined,
  Icons.account_balance_wallet_outlined,
];

List<String> _markNames87(BuildContext context) => [
  context.tr('كلام'),
  context.tr('كتب'),
  context.tr('شغل'),
  context.tr('مذاكرة'),
  context.tr('ألعاب'),
  context.tr('مزيكا'),
  context.tr('أفلام'),
  context.tr('قهوة'),
  context.tr('رياضة'),
  context.tr('أفكار'),
  context.tr('سفر'),
  context.tr('فلوس'),
];

class _Group87 {
  const _Group87(this.raw);
  final Json raw;
  String get id => raw['id'] as String;
  String get name => raw['name'] as String;
  String get about => raw['about'] as String;
  String? get rules => raw['rules'] as String?;
  String get topic => raw['topic'] as String;
  int get mark => raw['mark'] as int;
  int get people => raw['people'] as int;
  int get asked => raw['asked'] as int? ?? 0;
  String? get role => raw['role'] as String?;
  Json? get owner => raw['owner'] as Json?;
  DateTime get at => DateTime.parse(raw['at'] as String);
  bool get open => raw['entry'] == 'open';
  bool get full => people >= (raw['most'] as int);
  bool get stopped => raw['stopped'] == true;
  bool get fresh => raw['fresh'] == true;
  bool get muted => raw['muted'] == true;
  bool get silent => raw['quiet'] == true;
  bool get newcomer => raw['newcomer'] == true;
  bool get runs => role == 'owner' || role == 'helper';
  bool get inside => runs || role == 'member';
}

/// The local trial has no other people to meet, so it keeps the older page.
bool _groupsOn87(WidgetRef ref) =>
    ref.watch(_playground) == null &&
    ref.watch(liveProvider.select((s) => s.extended72));

int _groupNews87(LiveState s) =>
    (s.rooms87['fresh'] as int? ?? 0) + (s.rooms87['asked'] as int? ?? 0);

Future<void> _openGroups87(BuildContext context) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final me = scope.read(liveProvider).me;
  if (me == null || !_scopeCommunity72(scope)) return;
  if (scope.read(_playground) != null) {
    return _openTies67(context, rooms: true);
  }
  await pushPage<void>(context, (_) => _Groups87(me.id), private: true);
}

String _peopleWords87(BuildContext context, int count) {
  final number = [MaterialLocalizations.of(context).formatDecimal(count)];
  return switch (count) {
    1 => context.tr('عضو واحد'),
    2 => context.tr('عضوين'),
    // Arabic counts three to ten with the plural, and the rest without it.
    _ when count % 100 >= 3 && count % 100 <= 10 => context.tr(
      '{0} أعضاء',
      number,
    ),
    _ => context.tr('{0} عضو', number),
  };
}

String _talkWords87(BuildContext context, _Group87 group) => group.silent
    ? context.tr('لسه محدش كتب')
    : context.tr('آخر كلام {0}', [_age(context, group.at)]);

class _Mark87 extends StatelessWidget {
  const _Mark87(this.mark, {this.size = 48});
  final int mark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icons = _markIcons87.length;
    final (light, dark) =
        Look.colors[(mark ~/ icons).clamp(0, Look.colors.length - 1)];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .3),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [light, dark],
          ),
        ),
        child: Icon(
          _markIcons87[mark % icons],
          size: size * .52,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// The way in from messages and from Explore, with what waits there.
class _GroupsDoor87 extends ConsumerWidget {
  const _GroupsDoor87({this.back});
  final Future<void> Function()? back;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final news = ref.watch(liveProvider.select(_groupNews87)) > 0;
    final asked =
        ref.watch(liveProvider.select((s) => s.rooms87['asked'] as int?)) ?? 0;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const ValueKey('groups87-door'),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 6, 10, 6),
        leading: Badge(
          isLabelVisible: news,
          smallSize: 10,
          child: const _Mark87(0, size: 44),
        ),
        title: Text(
          context.tr('المجموعات'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          asked > 0
              ? context.tr('طلبات دخول مستنياك: {0}', [
                  MaterialLocalizations.of(context).formatDecimal(asked),
                ])
              : news
              ? context.tr('فيه كلام جديد في مجموعاتك')
              : context.tr('ادخل مجموعة، أو اعمل مجموعتك'),
          style: news ? TextStyle(color: c.primary) : null,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          await _openGroups87(context);
          await back?.call();
        },
      ),
    );
  }
}

class _Groups87 extends ConsumerStatefulWidget {
  const _Groups87(this.viewer);
  final String viewer;
  @override
  ConsumerState<_Groups87> createState() => _GroupsState87();
}

class _GroupsState87 extends ConsumerState<_Groups87> {
  final words = TextEditingController();
  List<_Group87>? mine;
  List<_Group87> found = const [];
  int? next;
  String? topic, error;
  bool busy = false;
  int epoch = 0;
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  void dispose() {
    _typing?.cancel();
    words.dispose();
    super.dispose();
  }

  bool get active => mounted && ref.read(liveProvider).me?.id == widget.viewer;

  List<_Group87> _cards(Object? rows) => [
    for (final row in _tieItems(rows)) _Group87(row),
  ];

  /// Reads both lists, or only the ones to join when a filter changes.
  Future<void> load({bool more = false, bool filter = false}) async {
    if (!active || (more && next == null)) return;
    final run = ++epoch;
    final text = words.text.trim();
    final plain = topic == null && text.isEmpty;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final control = ref.read(liveProvider.notifier);
      final home = more || filter && mine != null
          ? null
          : await control.groups({'op': 'home'});
      final data = home != null && plain
          ? home
          : await control.groups({
              'op': 'find',
              if (topic case final chosen?) 'topic': chosen,
              if (text.isNotEmpty) 'text': text,
              if (more) 'before': next,
            });
      if (!active || run != epoch) return;
      setState(() {
        if (home != null) mine = _cards(home['mine']);
        found = [if (more) ...found, ..._cards(data['found'])];
        next = data['next'] as int?;
      });
    } on Object catch (e) {
      if (active && run == epoch) {
        setState(() => error = _liveError(e is CommunityError ? e.code : null));
      }
    } finally {
      if (mounted && run == epoch) setState(() => busy = false);
    }
  }

  void search(String _) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 350), () {
      if (active) unawaited(load(filter: true));
    });
  }

  Future<void> make() async {
    final made = await pushPage<Json>(
      context,
      (_) => _GroupForm87(widget.viewer),
      private: true,
    );
    if (!mounted) return;
    if (made != null) await _openRoom87(context, _Group87(made));
    if (mounted) await load();
  }

  Future<void> open(_Group87 group) async {
    if (group.inside) {
      await _openRoom87(context, group);
    } else {
      await _openGroupCard87(context, ref, group);
    }
    if (mounted) await load();
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    ),
  );

  Widget _mine(_Group87 group) {
    final c = Theme.of(context).colorScheme;
    final waits = group.role == 'asked';
    return _GroupTile87(
      id: 'group87-mine-${group.id}',
      leading: Badge(
        isLabelVisible: group.asked > 0 || group.fresh && !group.muted,
        smallSize: 10,
        child: _Mark87(group.mark),
      ),
      title: group.name,
      trailing: group.muted
          ? Icon(
              Icons.notifications_off_outlined,
              size: 20,
              color: c.onSurfaceVariant,
              semanticLabel: context.tr('مكتومة'),
            )
          : null,
      subtitle: group.stopped
          ? context.tr('متوقفة من إدارة غريب')
          : waits
          ? context.tr('طلبك مستني الموافقة')
          : group.asked > 0
          ? context.tr('طلبات دخول مستنياك: {0}', [
              MaterialLocalizations.of(context).formatDecimal(group.asked),
            ])
          : group.fresh && !group.muted
          ? context.tr('كلام جديد · {0}', [_age(context, group.at)])
          : '${_peopleWords87(context, group.people)} · '
                '${_talkWords87(context, group)}',
      strong: !waits && (group.asked > 0 || group.fresh && !group.muted),
      open: () => open(group),
    );
  }

  Widget _sealed(Json room) {
    final invited = room['invited'] == true;
    return _GroupTile87(
      id: 'group87-private-${room['id']}',
      leading: Badge(
        isLabelVisible: invited,
        smallSize: 10,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(14.4),
          ),
          child: const Icon(Icons.lock_outline_rounded),
        ),
      ),
      title: room['text'] as String,
      subtitle: invited
          ? context.tr('دعوة من أصحابك')
          : context.tr('خاصة ومشفّرة'),
      strong: invited,
      open: () => invited
          ? _openTies67(context, rooms: true)
          : pushPage<void>(
              context,
              (_) => _TieChat(widget.viewer, room['id'] as String),
              private: true,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    if (s.me?.id != widget.viewer || !_groupsOn87(ref)) {
      return const Scaffold();
    }
    final c = Theme.of(context).colorScheme;
    final sealed = _tieItems(
      s.ties67['rooms'],
    ).where((r) => r['mode'] == 'group').toList();
    final filtered = topic != null || words.text.trim().isNotEmpty;
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return Scaffold(
      key: const ValueKey('groups87'),
      appBar: AppBar(title: Text(context.tr('المجموعات'))),
      // A wide page keeps the button beside the lists it adds to.
      floatingActionButton: wide
          ? null
          : FloatingActionButton.extended(
              key: const ValueKey('groups87-new'),
              onPressed: s.offline ? null : make,
              icon: const Icon(Icons.add_rounded),
              label: Text(context.tr('اعمل مجموعة')),
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: RefreshIndicator(
              onRefresh: load,
              child: ListView(
                key: const PageStorageKey('groups87-list'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                children: [
                  if (wide)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: FilledButton.icon(
                          key: const ValueKey('groups87-new'),
                          onPressed: s.offline ? null : make,
                          icon: const Icon(Icons.add_rounded),
                          label: Text(context.tr('اعمل مجموعة')),
                        ),
                      ),
                    ),
                  if (mine == null && error == null)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              error!,
                              style: TextStyle(color: c.error),
                            ),
                          ),
                          TextButton(
                            onPressed: busy ? null : load,
                            child: Text(context.tr('إعادة المحاولة')),
                          ),
                        ],
                      ),
                    ),
                  if (mine case final rows?) ...[
                    if (rows.isNotEmpty || sealed.isNotEmpty) ...[
                      _title(context.tr('مجموعاتك')),
                      for (final group in rows) _mine(group),
                      for (final room in sealed) _sealed(room),
                    ],
                    _title(context.tr('اكتشف مجموعات')),
                    TextField(
                      key: const ValueKey('groups87-search'),
                      controller: words,
                      maxLength: 60,
                      onChanged: search,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        counterText: '',
                        prefixIcon: const Icon(Icons.search_rounded),
                        hintText: context.tr('دوّر على مجموعة'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final id in <String?>[null, ...topics.keys])
                          ChoiceChip(
                            key: ValueKey('groups87-topic-${id ?? 'all'}'),
                            showCheckmark: false,
                            selected: topic == id,
                            label: Text(
                              id == null
                                  ? context.tr('الكل')
                                  : topics[id]!.label,
                            ),
                            onSelected: (_) {
                              setState(() => topic = id);
                              unawaited(load(filter: true));
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (busy) const LinearProgressIndicator(minHeight: 2),
                    if (found.isEmpty && !busy)
                      _Nothing87(filtered: filtered, make: make),
                    for (final group in found)
                      _GroupCard87(group: group, open: () => open(group)),
                    if (next != null)
                      TextButton(
                        key: const ValueKey('groups87-more'),
                        onPressed: busy ? null : () => load(more: true),
                        child: Text(context.tr('عرض المزيد')),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Nothing87 extends StatelessWidget {
  const _Nothing87({required this.filtered, required this.make});
  final bool filtered;
  final VoidCallback make;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Column(
      children: [
        if (!filtered)
          const SizedBox(height: 104, child: CharacterScene.invite()),
        const SizedBox(height: 10),
        Text(
          filtered
              ? context.tr('مفيش مجموعة بالاختيار ده.')
              : context.tr('مفيش مجموعات تانية تدخلها دلوقتي.'),
          textAlign: TextAlign.center,
          style: const TextStyle(height: 1.6),
        ),
        TextButton(
          key: const ValueKey('groups87-first'),
          onPressed: make,
          child: Text(context.tr('اعمل واحدة وادعي الناس')),
        ),
      ],
    ),
  );
}

class _GroupTile87 extends StatelessWidget {
  const _GroupTile87({
    required this.id,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.open,
    this.trailing,
    this.strong = false,
  });
  final String id, title, subtitle;
  final Widget leading;
  final Widget? trailing;
  final bool strong;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: ValueKey(id),
          contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 4),
          leading: leading,
          title: Text(
            title,
            textDirection: contentDirection(title, null),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            subtitle,
            style: strong
                ? TextStyle(color: c.primary, fontWeight: FontWeight.w700)
                : null,
          ),
          trailing: trailing,
          onTap: open,
        ),
      ),
    );
  }
}

/// A group to join: what it is about before how big it is.
class _GroupCard87 extends StatelessWidget {
  const _GroupCard87({required this.group, required this.open});
  final _Group87 group;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[group.topic]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('group87-${group.id}'),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Mark87(group.mark),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        textDirection: contentDirection(group.name, null),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        group.about,
                        textDirection: contentDirection(group.about, null),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(height: 1.6, color: c.onSurface),
                      ),
                      const SizedBox(height: 6),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: topic.label,
                              style: TextStyle(
                                color: topicInk(context, topic),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(
                              text:
                                  ' · ${_peopleWords87(context, group.people)}'
                                  ' · ${_talkWords87(context, group)}',
                            ),
                            if (!group.open)
                              TextSpan(text: ' · ${context.tr('بموافقة')}'),
                          ],
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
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

/// The rules every open group shares. They are read before joining and stand
/// above the first message, where they are known to help newcomers most.
List<String> _groupRules87(BuildContext context, String? own) => [
  context.tr('اختلف مع الفكرة، مش مع الشخص.'),
  context.tr('من غير أسماء حقيقية أو أرقام أو حسابات.'),
  context.tr('اللي يتقال هنا يفضل هنا.'),
  if (own != null) own,
];

class _Rules87 extends StatelessWidget {
  const _Rules87(this.own);
  final String? own;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('rules87'),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: c.secondaryContainer.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('قواعد المجموعة'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          for (final rule in _groupRules87(context, own))
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 3, end: 8),
                    child: Icon(
                      Icons.check_rounded,
                      size: 17,
                      color: c.primary,
                    ),
                  ),
                  Expanded(
                    child: Text(rule, style: const TextStyle(height: 1.5)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The same rules in a few lines above the first message.
class _RulesLine87 extends StatelessWidget {
  const _RulesLine87(this.own, {required this.close});
  final String? own;
  final VoidCallback close;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('rules-line87'),
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 2, 10),
      decoration: BoxDecoration(
        color: c.secondaryContainer.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${context.tr('قبل أول رسالة')}: ',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(text: _groupRules87(context, own).join(' ')),
                  ],
                ),
                style: const TextStyle(fontSize: 13.5, height: 1.6),
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: context.tr('إغلاق'),
            onPressed: close,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

const _reportReasons87 = ['abuse', 'privacy', 'spam', 'minor'];

/// Asks why, says what the reviewers will see, and sends it.
Future<bool> _reportGroup87(
  BuildContext context,
  WidgetRef ref,
  String room, {
  String? line,
}) async {
  final reason = await showPageDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(
        line == null
            ? dialog.tr('إبلاغ عن المجموعة')
            : dialog.tr('إبلاغ عن الرسالة'),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            line == null
                ? dialog.tr(
                    'هيوصل للإدارة اسم المجموعة ووصفها. مش هنقول مين بلّغ.',
                  )
                : dialog.tr(
                    'هيوصل للإدارة الرسالة ولحد ٥ رسايل قبلها، ومالك غريب يقدر يقرا باقي الكلام. الرسالة هتختفي من عندك، ومش هنقول مين بلّغ.',
                  ),
            style: const TextStyle(height: 1.6),
          ),
          const SizedBox(height: 6),
          for (final code in _reportReasons87)
            ListTile(
              key: ValueKey('report87-$code'),
              contentPadding: EdgeInsets.zero,
              title: Text(_helpReason75(dialog, code)),
              onTap: () => closePage(dialog, code),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => closePage<String>(dialog),
          child: Text(dialog.tr('إلغاء')),
        ),
      ],
    ),
  );
  if (reason == null || !context.mounted) return false;
  return _groupAct87(
    context,
    ref,
    {
      'op': 'report',
      'room': room,
      'id': _newId(),
      if (line != null) 'line': line,
      'reason': reason,
    },
    success: context.tr('اتسجّل البلاغ للمراجعة.'),
    lift: line == null ? 0 : _composerRoom87,
  ).then((reply) => reply != null);
}

/// Keeps a short notice above the field for writing, never over it.
const _composerRoom87 = 74.0;

/// One request, and its reason in plain words when it is refused.
Future<Json?> _groupAct87(
  BuildContext context,
  WidgetRef ref,
  Json fields, {
  String? success,
  double lift = 0,
}) async {
  final margin = lift == 0 ? null : EdgeInsets.fromLTRB(15, 5, 15, lift);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final reply = await ref.read(liveProvider.notifier).groups(fields);
    if (context.mounted && success != null) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(success),
            margin: margin,
            duration: const Duration(seconds: 3),
          ),
        );
    }
    return reply;
  } on Object catch (e) {
    if (context.mounted) {
      final reason = _liveError(e is CommunityError ? e.code : null);
      if (ModalRoute.of(context) is PopupRoute) {
        _notice81(context, reason);
      } else {
        messenger
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(reason), margin: margin));
      }
    }
    return null;
  }
}

/// What a group is, who runs it and its rules, before anyone joins.
Future<void> _openGroupCard87(
  BuildContext context,
  WidgetRef ref,
  _Group87 group,
) async {
  final joined = await showPageSheet<Json>(
    context: context,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _GroupSheet87(group),
  );
  if (joined != null && context.mounted) {
    await _openRoom87(context, _Group87(joined));
  }
}

/// A link to one group opens it, or the page where it can be joined.
Future<void> _followGroup87(
  BuildContext context,
  WidgetRef ref,
  String id,
) async {
  final reply = await _groupAct87(context, ref, {'op': 'card', 'room': id});
  if (reply == null || !context.mounted) return;
  final group = _Group87(reply['group'] as Json);
  group.inside
      ? await _openRoom87(context, group)
      : await _openGroupCard87(context, ref, group);
}

class _GroupSheet87 extends ConsumerStatefulWidget {
  const _GroupSheet87(this.group);
  final _Group87 group;
  @override
  ConsumerState<_GroupSheet87> createState() => _GroupSheetState87();
}

class _GroupSheetState87 extends ConsumerState<_GroupSheet87> {
  late _Group87 group = widget.group;
  bool busy = false;

  Future<void> act(String op) async {
    if (busy) return;
    setState(() => busy = true);
    final reply = await _groupAct87(context, ref, {'op': op, 'room': group.id});
    if (!mounted) return;
    setState(() => busy = false);
    if (reply == null) return;
    if (op == 'leave') return closePage<Json>(context);
    final next = _Group87(reply['group'] as Json);
    if (next.inside) return closePage(context, next.raw);
    setState(() => group = next);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final waits = group.role == 'asked';
    final owner = group.owner;
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('group-card87'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Mark87(group.mark, size: 60),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        textDirection: contentDirection(group.name, null),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${topics[group.topic]!.label} · '
                        '${_peopleWords87(context, group.people)}',
                        style: TextStyle(color: c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              group.about,
              textDirection: contentDirection(group.about, null),
              style: const TextStyle(fontSize: 16, height: 1.7),
            ),
            const SizedBox(height: 14),
            _Rules87(group.rules),
            if (owner != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Row(
                  children: [
                    PersonaAvatar(index: owner['avatar'] as int, size: 32),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('بيديرها {0}', [owner['name']]),
                        style: TextStyle(color: c.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            Text(
              context.tr(
                'لقبك وشخصيتك هيظهروا للأعضاء. الكلام هنا مش مشفّر زي رسايلك الخاصة: أي عضو يدخل يقدر يقرا اللي اتكتب قبله، ومالك غريب يقدر يقراه كله.',
              ),
              style: TextStyle(
                fontSize: 13.5,
                height: 1.6,
                color: c.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            if (group.stopped)
              Text(
                context.tr('المجموعة دي متوقفة من إدارة غريب.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: c.error),
              )
            else if (waits) ...[
              Text(
                context.tr(
                  'طلبك وصل. هتلاقي المجموعة في «مجموعاتك» لما يتقبل.',
                ),
                key: const ValueKey('group-waits87'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                ),
              ),
              TextButton(
                key: const ValueKey('group-cancel87'),
                onPressed: busy ? null : () => act('leave'),
                child: Text(context.tr('سحب الطلب')),
              ),
            ] else
              FilledButton(
                key: const ValueKey('group-join87'),
                onPressed: busy || group.full ? null : () => act('join'),
                child: Text(
                  group.full
                      ? context.tr('المجموعة كملت')
                      : group.open
                      ? context.tr('ادخل المجموعة')
                      : context.tr('اطلب الدخول'),
                ),
              ),
            TextButton(
              key: const ValueKey('group-report87'),
              onPressed: busy
                  ? null
                  : () async {
                      if (await _reportGroup87(context, ref, group.id) &&
                          context.mounted) {
                        closePage<Json>(context);
                      }
                    },
              child: Text(
                context.tr('إبلاغ عن المجموعة'),
                style: TextStyle(color: c.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _Idea87 = ({String name, String about, String topic, int mark});

/// An empty form is the hardest page. These are starting points to change.
List<_Idea87> _ideas87(BuildContext context) => [
  (
    name: context.tr('أول شهر في شغل جديد'),
    about: context.tr(
      'نحكي عن الأيام الأولى في الشغل: الارتباك والأسئلة واللي اتعلمناه.',
    ),
    topic: 'work',
    mark: 2 + 12 * 7,
  ),
  (
    name: context.tr('نقول «لأ» من غير ذنب'),
    about: context.tr(
      'مواقف رفضنا فيها طلب، وإزاي قلناها، وحسّينا بإيه بعدها.',
    ),
    topic: 'mind',
    mark: 9 + 12 * 4,
  ),
  (
    name: context.tr('كتاب أو فيلم'),
    about: context.tr('ترشيحات وكلام عن اللي عجبنا واللي ما عجبناش، وليه.'),
    topic: 'life',
    mark: 1 + 12 * 1,
  ),
  (
    name: context.tr('مصاريف الشهر'),
    about: context.tr('أفكار بسيطة للتوفير، ومواقف حصلت بسبب الفلوس.'),
    topic: 'money',
    mark: 11 + 12 * 8,
  ),
  (
    name: context.tr('بنذاكر سوا'),
    about: context.tr(
      'كل واحد يقول هيذاكر إيه النهارده، ونرجع نحكي عملنا إيه.',
    ),
    topic: 'life',
    mark: 3 + 12 * 5,
  ),
];

enum _Door87 { open, ask, friends }

class _GroupForm87 extends ConsumerStatefulWidget {
  const _GroupForm87(this.viewer, {this.group});
  final String viewer;

  /// Set when the owner changes a group that already exists.
  final _Group87? group;
  @override
  ConsumerState<_GroupForm87> createState() => _GroupFormState87();
}

class _GroupFormState87 extends ConsumerState<_GroupForm87> {
  late final name = TextEditingController(text: widget.group?.name);
  late final about = TextEditingController(text: widget.group?.about);
  late final rules = TextEditingController(text: widget.group?.rules);
  late final String id = widget.group?.id ?? _newId();
  late String topic = widget.group?.topic ?? 'life';
  late int mark = widget.group?.mark ?? 0;
  late _Door87 door = widget.group?.open == false ? _Door87.ask : _Door87.open;
  bool busy = false, tried = false;
  String? error;

  bool get editing => widget.group != null;
  int get icon => mark % _markIcons87.length;
  int get color => mark ~/ _markIcons87.length;

  @override
  void dispose() {
    name.dispose();
    about.dispose();
    rules.dispose();
    super.dispose();
  }

  String? get _nameIssue => name.text.trim().runes.length < 3
      ? context.tr('اكتب اسم من ٣ حروف أو أكتر.')
      : null;
  String? get _aboutIssue => about.text.trim().runes.length < 10
      ? context.tr('اكتب جملة تقول المجموعة عن إيه.')
      : null;

  void use(_Idea87 idea) => setState(() {
    name.text = idea.name;
    about.text = idea.about;
    topic = idea.topic;
    mark = idea.mark;
  });

  Future<void> friends() async {
    final made = await pushPage<String>(
      context,
      (_) => _TieComposer(widget.viewer, true),
      private: true,
    );
    if (made == null || !mounted) return;
    await pushPage<void>(
      context,
      (_) => _TieChat(widget.viewer, made),
      private: true,
    );
    if (mounted) closePage<Json>(context);
  }

  Future<void> save() async {
    if (busy) return;
    setState(() {
      tried = true;
      error = null;
    });
    if (_nameIssue != null || _aboutIssue != null) return;
    setState(() => busy = true);
    try {
      final reply = await ref.read(liveProvider.notifier).groups({
        'op': editing ? 'edit' : 'create',
        'room': id,
        'name': screenDemoText(name.text),
        'about': screenDemoText(about.text),
        if (rules.text.trim().isNotEmpty) 'rules': screenDemoText(rules.text),
        'topic': topic,
        'mark': mark,
        'entry': door == _Door87.ask ? 'ask' : 'open',
      });
      if (mounted) finishPage(context, reply['group'] as Json);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = _liveError(e is CommunityError ? e.code : null);
        });
      }
    }
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    ),
  );

  Widget _entry(_Door87 value, IconData art, String title, String words) {
    final c = Theme.of(context).colorScheme;
    final chosen = door == value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: chosen ? c.primaryContainer : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: chosen ? c.primary : c.outlineVariant,
            width: chosen ? 1.6 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          inMutuallyExclusiveGroup: true,
          checked: chosen,
          child: ListTile(
            key: ValueKey('form87-${value.name}'),
            leading: Icon(art, color: chosen ? c.primary : null),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(words, style: const TextStyle(height: 1.5)),
            onTap: busy ? null : () => setState(() => door = value),
          ),
        ),
      ),
    );
  }

  Widget _picker(
    int count,
    int chosen,
    Widget Function(int) art,
    String Function(int) label,
    ValueChanged<int> pick,
  ) {
    final c = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (var i = 0; i < count; i++)
          Semantics(
            button: true,
            selected: chosen == i,
            label: label(i),
            excludeSemantics: true,
            onTap: () => pick(i),
            child: InkWell(
              borderRadius: BorderRadius.circular(17),
              onTap: busy ? null : () => pick(i),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(
                    width: 2.2,
                    color: chosen == i ? c.primary : Colors.transparent,
                  ),
                ),
                child: art(i),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    if (s.me?.id != widget.viewer || !_groupsOn87(ref)) {
      return const Scaffold();
    }
    final c = Theme.of(context).colorScheme;
    final names = _markNames87(context);
    final private = door == _Door87.friends;
    return Scaffold(
      key: const ValueKey('form87'),
      appBar: AppBar(
        title: Text(
          editing ? context.tr('تعديل المجموعة') : context.tr('اعمل مجموعة'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
              children: [
                _heading(context.tr('مين يدخل؟')),
                _entry(
                  _Door87.open,
                  Icons.public_rounded,
                  context.tr('أي عضو'),
                  context.tr('يلاقيها في «اكتشف مجموعات» ويدخل على طول.'),
                ),
                _entry(
                  _Door87.ask,
                  Icons.how_to_reg_outlined,
                  context.tr('بموافقتك'),
                  context.tr('أي عضو يلاقيها ويطلب، وإنت توافق.'),
                ),
                if (!editing)
                  _entry(
                    _Door87.friends,
                    Icons.lock_outline_rounded,
                    context.tr('أصحابك بس'),
                    context.tr('مش بتظهر لحد، والكلام فيها مشفّر.'),
                  ),
                if (private) ...[
                  const SizedBox(height: 8),
                  FilledButton(
                    key: const ValueKey('form87-friends-next'),
                    onPressed: friends,
                    child: Text(context.tr('كمّل واختار أصحابك')),
                  ),
                ] else ...[
                  _heading(context.tr('المجموعة عن إيه؟')),
                  if (!editing) ...[
                    Text(
                      context.tr('ابدأ بفكرة وغيّرها زي ما تحب:'),
                      style: TextStyle(color: c.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final (i, idea) in _ideas87(context).indexed)
                          ActionChip(
                            key: ValueKey('form87-idea-$i'),
                            label: Text(idea.name),
                            onPressed: busy ? null : () => use(idea),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextField(
                    key: const ValueKey('form87-name'),
                    controller: name,
                    enabled: !busy,
                    maxLength: 40,
                    onChanged: (_) => setState(() => error = null),
                    decoration: InputDecoration(
                      labelText: context.tr('اسم المجموعة'),
                      errorText: tried ? _nameIssue : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('form87-about'),
                    controller: about,
                    enabled: !busy,
                    maxLength: 240,
                    minLines: 2,
                    maxLines: 4,
                    onChanged: (_) => setState(() => error = null),
                    decoration: InputDecoration(
                      labelText: context.tr('بتتكلموا في إيه؟'),
                      errorText: tried ? _aboutIssue : null,
                    ),
                  ),
                  _heading(context.tr('الموضوع')),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final e in topics.entries)
                        ChoiceChip(
                          key: ValueKey('form87-topic-${e.key}'),
                          showCheckmark: false,
                          selected: topic == e.key,
                          label: Text(e.value.label),
                          onSelected: busy
                              ? null
                              : (_) => setState(() => topic = e.key),
                        ),
                    ],
                  ),
                  _heading(context.tr('العلامة')),
                  _picker(
                    _markIcons87.length,
                    icon,
                    (i) => _Mark87(i + 12 * color, size: 42),
                    (i) => names[i],
                    (i) => setState(() => mark = i + 12 * color),
                  ),
                  const SizedBox(height: 8),
                  _picker(
                    Look.colors.length,
                    color,
                    (i) => ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox.square(
                        dimension: 30,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Look.colors[i].$1, Look.colors[i].$2],
                            ),
                          ),
                        ),
                      ),
                    ),
                    (i) => context.tr(Look.skyNames[i]),
                    (i) => setState(() => mark = icon + 12 * i),
                  ),
                  _heading(context.tr('قاعدة خاصة بالمجموعة (اختياري)')),
                  TextField(
                    key: const ValueKey('form87-rules'),
                    controller: rules,
                    enabled: !busy,
                    maxLength: 200,
                    minLines: 1,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: context.tr('مثلًا: احكي موقف حصل فعلًا.'),
                    ),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(error!, style: TextStyle(color: c.error)),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const ValueKey('form87-save'),
                    onPressed: busy || s.offline ? null : save,
                    child: Text(
                      editing
                          ? context.tr('احفظ التعديل')
                          : context.tr('اعمل المجموعة'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.tr(
                      'الاسم والوصف بيظهروا لكل الأعضاء. الكلام جوه بيشوفه أعضاء المجموعة ومالك غريب، ومش مشفّر عشان نقدر نراجع البلاغات.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.6,
                      color: c.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The owner's list of open groups: read one, or stop one without a report.
class _GroupPanel87 extends StatefulWidget {
  const _GroupPanel87(this.groups, {required this.read, required this.change});
  final Json groups;
  final ValueChanged<Json> read;
  final ValueChanged<Json>? change;
  @override
  State<_GroupPanel87> createState() => _GroupPanelState87();
}

class _GroupPanelState87 extends State<_GroupPanel87> {
  int shown = 8;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    String number(Object? value) =>
        MaterialLocalizations.of(context).formatDecimal(value as int);
    final rows = _tieItems(widget.groups['items']);
    return _Card83(
      title: context.tr('المجموعات المفتوحة: {0}', [
        number(widget.groups['count']),
      ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('افتح أي مجموعة تقرا كلامها كله.'),
            style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
          ),
          for (final row in rows.take(shown))
            ListTile(
              key: ValueKey('panel87-${row['id']}'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                row['name'] as String,
                textDirection: contentDirection(row['name'] as String, null),
                style: TextStyle(fontWeight: FontWeight.w600, color: c.primary),
              ),
              subtitle: Text(
                row['stopped'] == true
                    ? context.tr('متوقفة')
                    : context.tr('أعضاء {0} · رسايل {1}', [
                        number(row['people']),
                        number(row['lines']),
                      ]),
                style: row['stopped'] == true
                    ? TextStyle(color: c.error)
                    : null,
              ),
              onTap: () => widget.read(row),
              trailing: TextButton(
                onPressed: widget.change == null
                    ? null
                    : () => widget.change!(row),
                child: Text(
                  row['stopped'] == true
                      ? context.tr('رجّعها')
                      : context.tr('وقّفها'),
                ),
              ),
            ),
          if (rows.length > shown)
            TextButton(
              key: const ValueKey('panel87-more'),
              onPressed: () => setState(() => shown += 20),
              child: Text(context.tr('عرض المزيد')),
            ),
        ],
      ),
    );
  }
}
