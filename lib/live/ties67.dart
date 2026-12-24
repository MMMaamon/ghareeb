part of 'network.dart';

/// Bind the relationship page to its viewer and the current server capabilities.
Future<void> _openTies67(
  BuildContext context, {
  String? member,
  bool rooms = false,
}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final s = scope.read(liveProvider);
  final id = s.me?.id;
  if (id == null ||
      !_scopeCommunity72(scope) ||
      (member != null && !s.board!.members.containsKey(member))) {
    return;
  }
  await pushPage<void>(
    context,
    (_) => _TiesPage(id, member, rooms),
    private: true,
  );
}

List<Json> _tieItems(Object? rows) =>
    rows is List ? rows.whereType<Json>().toList() : [];
bool _tiesAvailable(WidgetRef ref, LiveState s, String viewer) =>
    _community72(ref) && s.me?.id == viewer && s.board != null;

Future<bool> _writeTie(
  BuildContext context,
  WidgetRef ref,
  String viewer,
  Json action, {
  String? success,
}) async {
  if (!canOpenPage(context) || !_readCommunity72(ref)) return false;
  final s = ref.read(liveProvider);
  if (s.me?.id != viewer || s.busy || s.offline) return false;
  return _act(context, ref, 'ties67', action, success: success);
}

class _TiesPage extends ConsumerStatefulWidget {
  const _TiesPage(this.viewer, this.person, this.rooms);
  final String viewer;
  final String? person;
  final bool rooms;
  @override
  ConsumerState<_TiesPage> createState() => _TiesPageState();
}

class _TiesPageState extends ConsumerState<_TiesPage> {
  late int tab = widget.rooms ? 1 : 0;
  String get me => widget.viewer;

  Future<void> _peer(Json row, String verb) async {
    final old = row['state'];
    if (verb == 'remove' && old == 'friend') {
      if (!await _confirmAction(
            context,
            context.tr('إنهاء الصداقة'),
            context.tr(
              'هتختفي المشاركات الخاصة بينكم. المتابعة هتفضل زي ما هي.',
            ),
            context.tr('إنهاء الصداقة'),
          ) ||
          !mounted) {
        return;
      }
    }
    await _writeTie(
      context,
      ref,
      me,
      {
        'action': verb,
        'member': row['member'],
        if (row['link'] != null) 'link': row['link'],
        if (verb == 'close') 'enabled': row['close'] != true,
      },
      success: verb == 'request' ? context.tr('طلب الصداقة اتبعت') : null,
    );
  }

  Future<void> _create(bool group) async {
    final id = await pushPage<String>(
      context,
      (_) => _TieComposer(me, group),
      private: true,
    );
    if (mounted && group && id != null) await _conversation(id);
  }

  Future<void> _conversation(String id) =>
      pushPage<void>(context, (_) => _TieChat(me, id), private: true);

  Widget _person(Json row, Member person, bool ready) {
    final state = row['state'];
    final close = row['close'] == true;
    final c = Theme.of(context).colorScheme;
    final subtitle = switch (state) {
      'friend' => close ? context.tr('من المقرّبين') : context.tr('أصدقاء'),
      'received' => context.tr('طلب صداقتك'),
      'sent' => context.tr('مستني الموافقة'),
      _ => context.tr('بتتابعوا بعض'),
    };
    return _TiePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => _profile(context, person.id, revealed: true),
            child: Row(
              children: [
                PersonaAvatar(index: person.avatar),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(color: c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (state == 'friend')
                  PopupMenuButton<String>(
                    enabled: ready,
                    onSelected: (action) => _peer(row, action),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'remove',
                        child: Text(context.tr('إنهاء الصداقة')),
                      ),
                    ],
                  )
                else
                  const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (state == 'none')
                FilledButton(
                  key: ValueKey('ties-request-${person.id}'),
                  onPressed: ready ? () => _peer(row, 'request') : null,
                  child: Text(context.tr('طلب صداقة')),
                ),
              if (state == 'received')
                FilledButton(
                  key: ValueKey('ties-accept-${person.id}'),
                  onPressed: ready ? () => _peer(row, 'accept') : null,
                  child: Text(context.tr('قبول')),
                ),
              if (state == 'received' || state == 'sent')
                TextButton(
                  onPressed: ready ? () => _peer(row, 'remove') : null,
                  child: Text(
                    state == 'sent'
                        ? context.tr('سحب الطلب')
                        : context.tr('رفض'),
                  ),
                ),
              if (state == 'friend') ...[
                FilterChip(
                  key: ValueKey('ties-close-${person.id}'),
                  label: Text(context.tr('المقرّبين')),
                  selected: close,
                  onSelected: ready ? (_) => _peer(row, 'close') : null,
                ),
                TextButton(
                  onPressed: () => _chat(context, person.id),
                  child: Text(context.tr('الرسائل')),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _room(Json room, Member owner, bool ready) {
    final id = room['id'] as String;
    final mine = owner.id == me;
    final group = room['mode'] == 'group';
    final invited = room['invited'] == true;
    final text = room['text'] as String;
    final c = Theme.of(context).colorScheme;
    return _TiePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PersonaAvatar(index: owner.avatar, size: 36),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  owner.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                _age(context, DateTime.parse(room['at'] as String)),
                style: TextStyle(color: c.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (group)
            Text(
              text,
              textDirection: contentDirection(text, null),
              style: const TextStyle(
                fontSize: 17,
                height: 1.6,
                fontWeight: FontWeight.bold,
              ),
            )
          else
            _MessageWords(
              id: 'friends-$id',
              body: text,
              locked: false,
              style: const TextStyle(height: 1.6, fontSize: 17),
            ),
          if (group && invited)
            Text(
              ref.watch(_playground) == null
                  ? context.tr(
                      'لو انضمّيت هتشوف الرسايل الجديدة بس، ولقبك هيظهر للأعضاء.',
                    )
                  : context.tr(
                      'لو انضمّيت هتشوف المحادثة وهيظهر لقبك للأعضاء.',
                    ),
              style: TextStyle(color: c.onSurfaceVariant),
            ),
          if (!group)
            Text(
              room['mode'] == 'close'
                  ? context.tr('للمقرّبين بس')
                  : context.tr('للأصدقاء بس'),
              style: TextStyle(color: c.primary),
            ),
          if (group && !invited) ...[
            const SizedBox(height: 4),
            Text(
              ((room['members'] as List)
                      .whereType<String>()
                      .map(
                        (id) => ref.read(liveProvider).board?.members[id]?.name,
                      )
                      .whereType<String>())
                  .join(' · '),
              style: TextStyle(color: c.onSurfaceVariant),
            ),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (invited)
                FilledButton(
                  key: ValueKey('ties-join-$id'),
                  onPressed: ready
                      ? () async {
                          final ok = await _writeTie(context, ref, me, {
                            'action': 'join',
                            'room': id,
                          });
                          if (mounted && ok) await _conversation(id);
                        }
                      : null,
                  child: Text(context.tr('انضمام')),
                ),
              if (group && !invited)
                FilledButton.tonal(
                  key: ValueKey('ties-open-$id'),
                  onPressed: () => _conversation(id),
                  child: Text(context.tr('افتح المحادثة')),
                ),
              if (invited || !group)
                TextButton(
                  onPressed: ready
                      ? () async {
                          if (mine &&
                              !await _confirmAction(
                                context,
                                context.tr('سحب المنشور'),
                                context.tr('هيختفي من عند كل اللي شافوه.'),
                                context.tr('سحب'),
                              )) {
                            return;
                          }
                          if (mounted) {
                            await _writeTie(context, ref, me, {
                              'action': 'leave',
                              'room': id,
                            });
                          }
                        }
                      : null,
                  child: Text(
                    invited
                        ? context.tr('رفض')
                        : mine
                        ? context.tr('سحب المنشور')
                        : context.tr('إخفاء'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    if (!_tiesAvailable(ref, s, me)) return const Scaffold();
    final b = s.board!;
    final ready = !s.busy && !s.offline;
    final peers = _tieItems(s.ties67['peers']);
    final rooms = _tieItems(s.ties67['rooms']);
    int order(Json r) => r['member'] == widget.person
        ? -1
        : const [
            'received',
            'friend',
            'sent',
            'none',
          ].indexOf(r['state'] as String);
    peers.sort((a, b) => order(a).compareTo(order(b)));
    final selected = rooms.where((r) => (r['mode'] == 'group') == (tab == 1));
    final c = Theme.of(context).colorScheme;
    final canStart = peers.any((r) => r['state'] == 'friend');
    final help = switch (tab) {
      0 => context.tr(
        'الصداقة بموافقة الطرفين. إنت بس اللي بتشوف قائمة المقرّبين.',
      ),
      1 => context.tr('اختار أصحاب تدعيهم. المحادثة بتظهر للي وافقوا بس.'),
      _ => context.tr('المشاركة بتظهر للي اخترتهم هنا وبس.'),
    };
    Widget choice(int i, String title, {bool news = false}) => ChoiceChip(
      key: ValueKey('ties-tab-$i'),
      label: Badge(isLabelVisible: news, child: Text(title)),
      selected: tab == i,
      showCheckmark: false,
      onSelected: (_) => setState(() => tab = i),
    );
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('أصحابي'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              key: PageStorageKey('ties-tab-page-$tab'),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 40),
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    choice(
                      0,
                      context.tr('الأصدقاء'),
                      news: peers.any((p) => p['state'] == 'received'),
                    ),
                    choice(
                      1,
                      context.tr('المجموعات'),
                      news: rooms.any((r) => r['invited'] == true),
                    ),
                    choice(2, context.tr('مشاركات خاصة')),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 52,
                        height: 52,
                        child: CharacterScene.invite(),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          help,
                          style: TextStyle(
                            height: 1.5,
                            color: c.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (tab == 0) ...[
                  if (peers.isEmpty ||
                      (widget.person != null &&
                          widget.person != me &&
                          !s.mutual.contains(widget.person)))
                    _TiePanel(
                      child: Text(
                        context.tr('لما تتابعوا بعض تقدروا تبعتوا طلب صداقة.'),
                      ),
                    ),
                  for (final row in peers)
                    if (b.members[row['member']] case final person?)
                      _person(row, person, ready),
                ] else ...[
                  if (!canStart)
                    _TiePanel(
                      child: Text(context.tr('ابدأ بصداقة من تبويب الأصدقاء.')),
                    )
                  else
                    FilledButton(
                      key: const ValueKey('ties-create'),
                      onPressed: ready ? () => _create(tab == 1) : null,
                      child: Text(
                        tab == 1
                            ? context.tr('مجموعة جديدة')
                            : context.tr('مشاركة جديدة'),
                      ),
                    ),
                  const SizedBox(height: 16),
                  for (final room in selected)
                    if (b.members[room['owner']] case final owner?)
                      _room(room, owner, ready),
                ],
                Text(
                  ref.watch(_playground) == null
                      ? context.tr(
                          'رسائل المجموعة الجديدة مشفّرة من طرف لطرف. اسم المجموعة وقائمة الأعضاء والمشاركات المحددة مش مشفّرين.',
                        )
                      : context.tr(
                          'تجربة محلية. أي حد يقدر يبدّل الشخصية على نفس التبويب ويشوف كلامها.',
                        ),
                  style: TextStyle(
                    color: c.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.6,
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

class _TiePanel extends StatelessWidget {
  const _TiePanel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(padding: const EdgeInsets.all(14), child: child),
  );
}

class _TieComposer extends ConsumerStatefulWidget {
  const _TieComposer(this.viewer, this.group);
  final String viewer;
  final bool group;
  @override
  ConsumerState<_TieComposer> createState() => _TieComposerState();
}

class _TieComposerState extends ConsumerState<_TieComposer> {
  final editor = TextEditingController();
  final id = _newId();
  final selected = <String>{};
  bool close = false;
  bool sending = false;
  @override
  void dispose() {
    editor.dispose();
    super.dispose();
  }

  Future<void> _submit(List<Json> audience) async {
    if (sending || audience.isEmpty || editor.text.trim().isEmpty) return;
    setState(() => sending = true);
    final saved = await _writeTie(context, ref, widget.viewer, {
      'action': 'create',
      'id': id,
      'mode': widget.group
          ? 'group'
          : close
          ? 'close'
          : 'friends',
      'text': editor.text.trim(),
      'audience': [
        for (final row in audience)
          {'member': row['member'], 'link': row['link']},
      ],
    });
    if (!mounted) return;
    if (saved) {
      finishPage(context, id);
    } else {
      setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    if (!_tiesAvailable(ref, s, widget.viewer)) return const Scaffold();
    final group = widget.group;
    final limitGuests = group && ref.watch(_playground) == null;
    final contacts = _tieItems(s.ties67['peers'])
        .where(
          (r) =>
              r['state'] == 'friend' &&
              (!close || r['close'] == true) &&
              s.board!.members.containsKey(r['member']),
        )
        .toList();
    final recipients = contacts
        .where((row) => selected.contains(row['link']))
        .toList();
    final ready =
        !sending &&
        !s.busy &&
        !s.offline &&
        editor.text.trim().isNotEmpty &&
        (!limitGuests || recipients.length <= 15) &&
        recipients.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          group ? context.tr('مجموعة جديدة') : context.tr('مشاركة جديدة'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  key: const ValueKey('ties-text'),
                  controller: editor,
                  minLines: group ? 1 : 4,
                  maxLines: group ? 1 : 8,
                  maxLength: group ? 48 : 600,
                  onChanged: (_) => setState(() {}),
                  enabled: !sending,
                  decoration: InputDecoration(
                    labelText: group
                        ? context.tr('اسم المجموعة')
                        : context.tr('احكي موقف عشته'),
                  ),
                ),
                if (!group)
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final only in [false, true])
                        ChoiceChip(
                          label: Text(
                            only
                                ? context.tr('للمقرّبين بس')
                                : context.tr('للأصدقاء بس'),
                          ),
                          selected: close == only,
                          onSelected: (_) => setState(() {
                            close = only;
                            selected.clear();
                          }),
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                Text(
                  group
                      ? context.tr('مين تحب تدعيه؟')
                      : context.tr('مين هيشوف المشاركة؟'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                if (limitGuests) Text(context.tr('تقدر تدعي لحد ١٥ صديق.')),
                if (contacts.isEmpty)
                  Text(context.tr('اختار المقرّبين من تبويب الأصدقاء.')),
                for (final row in contacts)
                  if (s.board!.members[row['member']] case final person?)
                    CheckboxListTile(
                      key: ValueKey('ties-pick-${person.id}'),
                      contentPadding: EdgeInsets.zero,
                      secondary: PersonaAvatar(index: person.avatar, size: 38),
                      title: Text(person.name),
                      value: selected.contains(row['link']),
                      onChanged:
                          sending ||
                              (limitGuests &&
                                  recipients.length >= 15 &&
                                  !selected.contains(row['link']))
                          ? null
                          : (value) => setState(() {
                              if (value == true) {
                                selected.add(row['link'] as String);
                              } else {
                                selected.remove(row['link']);
                              }
                            }),
                    ),
                const SizedBox(height: 16),
                Text(
                  ref.watch(_playground) == null
                      ? context.tr(
                          'رسائل المجموعة الجديدة مشفّرة من طرف لطرف. اسم المجموعة وقائمة الأعضاء والمشاركات المحددة مش مشفّرين.',
                        )
                      : context.tr(
                          'تجربة محلية. أي حد يقدر يبدّل الشخصية على نفس التبويب ويشوف كلامها.',
                        ),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  key: const ValueKey('ties-submit'),
                  onPressed: ready ? () => _submit(recipients) : null,
                  child: Text(
                    group ? context.tr('ابعت الدعوة') : context.tr('نشر'),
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

class _TieChat extends ConsumerStatefulWidget {
  const _TieChat(this.viewer, this.id);
  final String viewer, id;
  @override
  ConsumerState<_TieChat> createState() => _TieChatState();
}

class _TieChatState extends ConsumerState<_TieChat>
    with WidgetsBindingObserver {
  final editor = TextEditingController();
  final scroll = ScrollController();
  final _window = _GroupWindow73();
  String? reply, _draftEpoch;
  bool sending = false;
  String nextId = _newId();
  String get me => widget.viewer;
  Json? _sealed;
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _hidden = state != null && state != AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final hidden = state != AppLifecycleState.resumed;
    if (_hidden == hidden) return;
    setState(() {
      _hidden = hidden;
      if (hidden) _window.clear();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _window.clear();
    _sealed = null;
    editor.dispose();
    scroll.dispose();
    super.dispose();
  }

  Json? _joined(LiveState s) => s.me?.id != me
      ? null
      : _tieItems(s.ties67['rooms'])
            .where(
              (r) =>
                  r['id'] == widget.id &&
                  r['mode'] == 'group' &&
                  r['invited'] == false,
            )
            .firstOrNull;

  // Network retries reuse the exact same boxes and id. Editing the text or
  // changing the quoted message starts a fresh authenticated message.
  void _edit(String? epoch) {
    if (_sealed != null) {
      _sealed = null;
      nextId = _newId();
    }
    if (editor.text.trim().isEmpty && reply == null) {
      _draftEpoch = null;
    } else {
      _draftEpoch ??= epoch;
    }
  }

  Future<void> _send() async {
    if (sending || editor.text.trim().isEmpty || !canOpenPage(context)) return;
    final room = _joined(ref.read(liveProvider));
    if (room == null) return;
    final live = ref.read(_playground) == null;
    final controller = ref.read(liveProvider.notifier);
    setState(() => sending = true);
    try {
      final Json action;
      if (live) {
        final keys = _GroupKeys73.read(controller, room, me);
        if (keys == null || _hidden) throw const CommunityError('gh_vault');
        if (_draftEpoch != keys.epoch) {
          _edit(keys.epoch);
          _draftEpoch = keys.epoch;
          notice(
            context,
            context.tr('أعضاء المجموعة اتغيّروا. راجعهم قبل ما تبعت تاني.'),
          );
          return;
        }
        final body = screenDemoText(editor.text);
        if (body.runes.length > 600) throw const CommunityError('gh_invalid');
        action = _sealed ?? await keys.seal(controller, nextId, body, reply);
        if (!mounted || _hidden || !canOpenPage(context)) return;
        final current = _joined(ref.read(liveProvider));
        if (current == null ||
            !keys.same(_GroupKeys73.read(controller, current, me))) {
          notice(
            context,
            context.tr('أعضاء المجموعة اتغيّروا. راجعهم قبل ما تبعت تاني.'),
          );
          return;
        }
        if (reply != null &&
            !_tieItems(
              current['lines'],
            ).any((r) => r['id'] == reply && r['canReply'] == true)) {
          notice(context, context.tr('الرسالة دي مبقتش متاحة.'));
          return;
        }
        _sealed = action;
      } else {
        // The isolated local simulator has no server or cross-device keyring.
        action = {
          'action': 'send',
          'room': widget.id,
          'id': nextId,
          'body': editor.text.trim(),
          if (reply != null) 'reply': reply,
        };
      }
      if (!mounted || live != (ref.read(_playground) == null)) return;
      final saved = await _writeTie(context, ref, me, action);
      if (!mounted || !saved) return;
      nextId = _newId();
      _draftEpoch = null;
      _sealed = null;
      editor.clear();
      reply = null;
      if (scroll.hasClients) scroll.jumpTo(0);
    } on CommunityError catch (e) {
      if (mounted) {
        notice(
          context,
          e.code == 'gh_vault'
              ? context.tr('تعذّر تأمين المحادثة. سجّل الدخول من جديد.')
              : _liveError(e.code),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _leave(bool owner) async {
    final label = owner
        ? context.tr('إنهاء المجموعة')
        : context.tr('مغادرة المجموعة');
    if (!await _confirmAction(
          context,
          label,
          owner
              ? context.tr('المجموعة ومحادثاتها هتختفي من عند الكل.')
              : context.tr('رسايلك والردود عليها هتختفي من المجموعة.'),
          label,
        ) ||
        !mounted) {
      return;
    }
    final done = await _writeTie(context, ref, me, {
      'action': 'leave',
      'room': widget.id,
    });
    if (done && mounted) finishPage<void>(context);
  }

  Future<void> _withdraw(String id) async {
    if (!await _confirmAction(
          context,
          context.tr('سحب الرسالة'),
          context.tr('الرسالة والردود عليها هتختفي من عند الكل.'),
          context.tr('سحب'),
        ) ||
        !mounted) {
      return;
    }
    await _writeTie(context, ref, me, {
      'action': 'withdraw',
      'room': widget.id,
      'id': id,
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final live = ref.watch(_playground) == null;
    if (!_tiesAvailable(ref, s, me) || (live && _hidden)) {
      _window.clear();
      return const Scaffold();
    }
    final room = _joined(s);
    if (room == null) {
      _window.clear();
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.tr('المشاركة لم تعد متاحة.'))),
      );
    }
    final own = room['owner'] == me;
    final c = Theme.of(context).colorScheme;
    final controller = ref.read(liveProvider.notifier);
    final keys = live ? _GroupKeys73.read(controller, room, me) : null;
    final raw = _tieItems(room['lines']);
    final lines = live
        ? _window.project(controller, keys, raw, () {
            if (mounted) setState(() {});
          })
        : raw;
    final index = {for (final l in lines) l['id'] as String: l};
    final ready = !s.busy && !s.offline && !sending;
    final canSend = !live || keys != null;
    bool canQuote(Json? line) =>
        line != null &&
        (!live || (line['canReply'] == true && line['locked'] != true));
    final members = s.board!.members;
    Widget quote(Json line) => Container(
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        line['body'] as String,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: c.onSurfaceVariant),
        textDirection: contentDirection(line['body'] as String, null),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          room['text'] as String,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (live)
            IconButton(
              key: const ValueKey('room-privacy72'),
              tooltip: context.tr('خصوصية'),
              icon: Icon(
                keys == null
                    ? Icons.lock_open_rounded
                    : Icons.lock_outline_rounded,
              ),
              onPressed: () => _groupPrivacy73(context, ref, keys, members),
            ),
          PopupMenuButton<String>(
            onSelected: (_) => _leave(own),
            enabled: ready,
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'leave',
                child: Text(
                  own
                      ? context.tr('إنهاء المجموعة')
                      : context.tr('مغادرة المجموعة'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              children: [
                SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    children: [
                      for (final id
                          in (room['members'] as List).whereType<String>())
                        if (members[id] case final person?)
                          TextButton.icon(
                            onPressed: () =>
                                _profile(context, id, revealed: true),
                            icon: PersonaAvatar(index: person.avatar, size: 27),
                            label: Text(person.name),
                          ),
                    ],
                  ),
                ),
                if (!canSend)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    child: Text(
                      context.tr(
                        'مفتاح عضو ناقص أو اتغيّر. أوقفنا الإرسال. اتأكّدوا من الهوية وسجّلوا الدخول من جديد.',
                      ),
                      style: TextStyle(color: c.error),
                    ),
                  ),
                Expanded(
                  child: lines.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(
                              context.tr('ابدأ بموقف تحب تحكيه لأصحابك.'),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scroll,
                          reverse: true,
                          itemCount: lines.length,
                          padding: const EdgeInsets.all(14),
                          itemBuilder: (context, i) {
                            final line = lines[lines.length - 1 - i];
                            final mine = line['actor'] == me;
                            final id = line['id'] as String;
                            final body = line['body'] as String;
                            final member = members[line['actor']];
                            if (member == null) return const SizedBox.shrink();
                            return Container(
                              margin: EdgeInsetsDirectional.only(
                                bottom: 10,
                                start: mine ? 0 : 22,
                                end: mine ? 22 : 0,
                              ),
                              decoration: BoxDecoration(
                                color: mine ? c.primaryContainer : c.surface,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    member.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: mine
                                          ? c.onPrimaryContainer
                                          : c.primary,
                                    ),
                                  ),
                                  if (live && line['legacy'] == true)
                                    Text(
                                      context.tr('رسالة قديمة غير مشفّرة'),
                                      style: TextStyle(
                                        color: c.error,
                                        fontSize: 12,
                                      ),
                                    ),
                                  if (index[line['reply']] case final source?)
                                    quote(source),
                                  _MessageWords(
                                    id: 'group-$id',
                                    body: body,
                                    locked: line['locked'] == true,
                                    style: TextStyle(
                                      height: 1.6,
                                      fontSize: 16,
                                      color: mine
                                          ? c.onPrimaryContainer
                                          : c.onSurface,
                                    ),
                                  ),
                                  Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 6,
                                    children: [
                                      Text(
                                        _age(
                                          context,
                                          DateTime.parse(line['at'] as String),
                                        ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: mine
                                              ? c.onPrimaryContainer
                                              : c.onSurfaceVariant,
                                        ),
                                      ),
                                      if (canQuote(line))
                                        TextButton(
                                          key: ValueKey('ties-reply-$id'),
                                          onPressed: ready && canSend
                                              ? () => setState(() {
                                                  reply = id;
                                                  _edit(keys?.epoch);
                                                })
                                              : null,
                                          child: Text(context.tr('ردّ')),
                                        ),
                                      if (!mine && live)
                                        IconButton(
                                          key: ValueKey('ties-report-$id'),
                                          onPressed: ready
                                              ? () => _reportPrivate75(
                                                  context,
                                                  ref,
                                                  line,
                                                  member.id,
                                                  room: widget.id,
                                                  before: _reportable84(
                                                    lines,
                                                    line,
                                                    me,
                                                    members,
                                                  ),
                                                  reveal: (item) => controller.crypt({
                                                    'op': 'revealGroup',
                                                    'peer': keys
                                                        ?.keys[index[item]?['actor']],
                                                    'room': widget.id,
                                                    'epoch':
                                                        index[item]?['epoch'],
                                                    'id': item,
                                                    'sender':
                                                        index[item]?['actor'],
                                                    'recipient': me,
                                                    'reply':
                                                        index[item]?['reply'],
                                                  }),
                                                )
                                              : null,
                                          tooltip: context.tr(
                                            'إبلاغ عن الرسالة',
                                          ),
                                          icon: const Icon(
                                            Icons.flag_outlined,
                                            size: 18,
                                          ),
                                        ),
                                      if (mine)
                                        IconButton(
                                          onPressed: ready
                                              ? () => _withdraw(id)
                                              : null,
                                          tooltip: context.tr('سحب الرسالة'),
                                          icon: const Icon(
                                            Icons.undo_rounded,
                                            size: 18,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                if (reply != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: !canQuote(index[reply])
                              ? Text(context.tr('المشاركة لم تعد متاحة.'))
                              : quote(index[reply]!),
                        ),
                        IconButton(
                          onPressed: sending
                              ? null
                              : () => setState(() {
                                  reply = null;
                                  _edit(keys?.epoch);
                                }),
                          tooltip: context.tr('إلغاء'),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: editor,
                          key: const ValueKey('ties-message'),
                          enabled: !sending && canSend,
                          minLines: 1,
                          maxLines: 3,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(600),
                          ],
                          onChanged: (_) => setState(() => _edit(keys?.epoch)),
                          enableSuggestions: false,
                          autocorrect: false,
                          decoration: InputDecoration(
                            hintText: context.tr('اكتب رسالة'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        key: const ValueKey('ties-send'),
                        onPressed:
                            ready &&
                                editor.text.trim().isNotEmpty &&
                                canSend &&
                                (reply == null || canQuote(index[reply]))
                            ? _send
                            : null,
                        tooltip: context.tr('إرسال'),
                        icon: const Icon(Icons.send_rounded),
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
