part of 'network.dart';

// One place for the person who runs the site: what needs a decision, how the
// community is doing, who helps, and the few settings that affect everyone.
// The server refuses every request here that isn't the owner's.

Future<void> _openOwner83(BuildContext context) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final state = scope.read(liveProvider);
  if (scope.read(_playground) != null || !_owner83(state)) return;
  await pushPage<void>(
    context,
    (_) => _OwnerPanel83(state.me!.id),
    private: true,
  );
}

bool _owner83(LiveState state) =>
    state.me != null && state.safety67['operator75'] == true;

/// Cases this owner can decide now. Used for the marks on the way here.
int _ownerQueue83(LiveState state) =>
    (state.safety67['queue'] as List? ?? const []).length +
    (state.safety67['help84'] as int? ?? 0);

enum _OwnerTab83 { overview, review, people, settings }

class _OwnerPanel83 extends ConsumerStatefulWidget {
  const _OwnerPanel83(this.owner);
  final String owner;
  @override
  ConsumerState<_OwnerPanel83> createState() => _OwnerState83();
}

class _OwnerState83 extends ConsumerState<_OwnerPanel83> {
  _OwnerTab83 tab = _OwnerTab83.overview;
  final notice = TextEditingController(), link = TextEditingController();
  final _healthCard = GlobalKey();
  Json? data;
  bool busy = false;
  String? error;
  int days = 7, noticeDays = 3;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(run('view'));
    });
  }

  @override
  void dispose() {
    notice.dispose();
    link.dispose();
    super.dispose();
  }

  bool get allowed {
    if (!mounted || !canOpenPage(context)) return false;
    final state = ref.read(liveProvider);
    return state.me?.id == widget.owner && !state.offline && _owner83(state);
  }

  Future<bool> run(String action, [Json fields = const {}]) async {
    if (!allowed || busy) return false;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final reply = await ref.read(liveProvider.notifier)._requestJson({
        'op': 'safety67',
        'choice': 'owner83',
        'viewer': widget.owner,
        'action': action,
        'offset': DateTime.now().timeZoneOffset.inMinutes,
        ...fields,
        action == 'view' ? 'days' : 'days83': days,
      });
      if (!allowed) return false;
      if (reply['ok'] != true) throw const CommunityError('gh_network');
      setState(() => data = reply);
      // The same change shows on the home page and in the review queue.
      if (action != 'view') await ref.read(liveProvider.notifier).refresh();
      return true;
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is CommunityError && e.code == 'gh_missing'
              ? context.tr('مفيش عضو بالرابط ده.')
              : _liveError(e is CommunityError ? e.code : null),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void open(_OwnerTab83 next) => setState(() {
    tab = next;
    error = null;
  });

  String number(int value) =>
      MaterialLocalizations.of(context).formatDecimal(value);

  String title(_OwnerTab83 value) => switch (value) {
    _OwnerTab83.overview => context.tr('نظرة عامة'),
    _OwnerTab83.review => context.tr('المراجعة'),
    _OwnerTab83.people => context.tr('الناس'),
    _OwnerTab83.settings => context.tr('الإعدادات'),
  };

  IconData icon(_OwnerTab83 value) => switch (value) {
    _OwnerTab83.overview => Icons.space_dashboard_outlined,
    _OwnerTab83.review => Icons.fact_check_outlined,
    _OwnerTab83.people => Icons.group_outlined,
    _OwnerTab83.settings => Icons.tune_rounded,
  };

  int pending(_OwnerTab83 value) {
    final a = data?['attention'] as Json?;
    if (value != _OwnerTab83.review || a == null) return 0;
    return (a['reports'] as int) +
        (a['appeals'] as int) +
        (a['support'] as int) +
        (a['private'] as int? ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    if (state.me?.id != widget.owner ||
        ref.watch(_playground) != null ||
        !_owner83(state)) {
      return Scaffold(appBar: AppBar());
    }
    final c = Theme.of(context).colorScheme;
    final enabled = !busy && !state.offline;
    return Scaffold(
      key: const ValueKey('owner83'),
      appBar: AppBar(
        title: Text(context.tr('لوحة المالك')),
        actions: [
          IconButton(
            key: const ValueKey('owner83-refresh'),
            tooltip: context.tr('تحديث'),
            onPressed: enabled
                ? () async {
                    await ref.read(liveProvider.notifier).refresh();
                    await run('view');
                  }
                : null,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 900;
            final body = ListView(
              key: ValueKey(('owner83', tab)),
              padding: EdgeInsets.fromLTRB(
                wide ? 24 : 14,
                wide ? 20 : 12,
                wide ? 24 : 14,
                48,
              ),
              children: [
                if (busy) const LinearProgressIndicator(minHeight: 2),
                if (error != null || state.offline)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error ??
                            context.tr(
                              'الاتصال ما اكتملش. اتأكد من الإنترنت وجرّب تاني.',
                            ),
                        key: const ValueKey('owner83-error'),
                        style: TextStyle(color: c.error, height: 1.6),
                      ),
                    ),
                  ),
                if (data case final view?)
                  ...switch (tab) {
                    _OwnerTab83.overview => overview(view, wide, enabled),
                    _OwnerTab83.review => review(view, enabled),
                    _OwnerTab83.people => people(view, enabled),
                    _OwnerTab83.settings => settings(view, enabled),
                  }
                else if (error == null && !state.offline)
                  const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            );
            if (!wide) {
              return Column(
                children: [
                  _OwnerTabs83(
                    selected: tab,
                    label: title,
                    pending: pending,
                    choose: open,
                  ),
                  Expanded(child: body),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 216,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
                    children: [
                      for (final value in _OwnerTab83.values)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: ListTile(
                            key: ValueKey('owner83-${value.name}'),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            selected: tab == value,
                            selectedTileColor: c.primaryContainer,
                            leading: Icon(icon(value)),
                            title: Text(
                              title(value),
                              style: TextStyle(
                                fontWeight: tab == value
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            trailing: pending(value) == 0
                                ? null
                                : _Count83(pending(value)),
                            onTap: () => open(value),
                          ),
                        ),
                    ],
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: tab == _OwnerTab83.overview ? 1080 : 760,
                      ),
                      child: body,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> copyNow() async {
    final done = await showPageDialog<bool>(
      context: context,
      builder: (_) => _Backup86(widget.owner),
    );
    if (done == true && mounted) await run('view');
  }

  // Overview

  List<Widget> overview(Json view, bool wide, bool enabled) {
    final figures = view['figures'] as Json;
    final start = steps(view, enabled);
    final totals = figures['totals'] as Json;
    // An empty chart and an empty list tell a new owner nothing.
    final spoken = totals['posts'] != 0 || totals['replies'] != 0;
    final open = waiting(view['waiting'] as Json);
    final left = [
      _Card83(title: context.tr('محتاج منك'), child: attention(view)),
      if (start != null) start,
      if (spoken) open,
    ];
    final right = [
      _Card83(
        title: context.tr('المجتمع'),
        trailing: SegmentedButton<int>(
          key: const ValueKey('owner83-days'),
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          segments: [
            for (final n in [7, 30])
              ButtonSegment(
                value: n,
                label: Text(_length83(context, n * 1440)),
              ),
          ],
          selected: {days},
          onSelectionChanged: enabled
              ? (value) {
                  days = value.single;
                  unawaited(run('view'));
                }
              : null,
        ),
        child: _Figures83(figures),
      ),
      if (view['health'] case final Json health)
        _Health86(health, key: _healthCard, backup: enabled ? copyNow : null),
      if (spoken)
        _Card83(
          title: context.tr('مشاركات وردود كل يوم'),
          child: _Days83(
            (figures['daily'] as List).cast<Json>(),
            key: ValueKey(('owner83-chart', figures['days'])),
          ),
        ),
    ];
    Widget column(List<Widget> items) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items);
    return [
      if (wide)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: column(left)),
            const SizedBox(width: 16),
            Expanded(flex: 6, child: column(right)),
          ],
        )
      else ...[
        ...left.take(start == null ? 1 : 2),
        ...right,
        if (spoken) open,
      ],
      Text(
        context.tr(
          'الأرقام من المحتوى العام بس. أسماء الدخول ومين فتح إيه مش بيظهروا لحد. والرسايل الخاصة بتفضل مقفولة، إلا الكلام اللي عضو يشاركه في بلاغ.',
        ),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.6),
      ),
    ];
  }

  Widget attention(Json view) {
    final a = view['attention'] as Json;
    final c = Theme.of(context).colorScheme;
    final overdue = a['overdue'] as int;
    final since = DateTime.tryParse('${a['supportSince']}');
    final privateSince = DateTime.tryParse('${a['privateSince']}');
    final rows = [
      // Easy to forget, and it stops everybody.
      if ((view['site'] as Json)['paused'] == true)
        (
          'paused',
          context.tr('النشر العام متوقف'),
          context.tr('ترجّعه من الإعدادات.'),
          0,
          () => open(_OwnerTab83.settings),
        ),
      if (view['health'] case final Json health) ...[
        if ((health['faults'] as Json)['today'] != 0)
          (
            'faults',
            context.tr('الموقع فيه أعطال'),
            context.tr('التفاصيل في «حالة الموقع».'),
            (health['faults'] as Json)['today'] as int,
            () {
              final card = _healthCard.currentContext;
              if (card == null) return;
              Scrollable.ensureVisible(
                card,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
              );
            },
          ),
        // Before anybody has joined there is little to lose.
        if (((view['figures'] as Json)['totals'] as Json)['members'] as int >
                1 &&
            _copyDue86(health))
          (
            'copy',
            context.tr('نزّل نسخة احتياطية'),
            context.tr('عدّى أكتر من أسبوع على آخر نسخة عندك.'),
            0,
            () => unawaited(copyNow()),
          ),
      ],
      if (a['reports'] != 0)
        (
          'reports',
          context.tr('بلاغات مستنية قرارك'),
          overdue == 0
              ? null
              : context.tr('{0} مرّ عليها 24 ساعة', [number(overdue)]),
          a['reports'] as int,
          () => open(_OwnerTab83.review),
        ),
      if (a['appeals'] != 0)
        (
          'appeals',
          context.tr('اعتراضات مستنية قرارك'),
          null,
          a['appeals'] as int,
          () => open(_OwnerTab83.review),
        ),
      if ((a['private'] as int? ?? 0) != 0)
        (
          'private',
          context.tr('بلاغات رسايل خاصة'),
          privateSince == null
              ? null
              : context.tr('أقدم بلاغ {0}', [_date83(context, privateSince)]),
          a['private'] as int,
          () => support('private'),
        ),
      if (a['others'] != 0)
        (
          'others',
          context.tr('حالات محتاجة مشرف غيرك'),
          context.tr('القرار الأول كان منك، أو البلاغ يخصّك.'),
          a['others'] as int,
          () => open(_OwnerTab83.people),
        ),
      if (a['support'] != 0)
        (
          'support',
          context.tr('طلبات دعم مفتوحة'),
          since == null
              ? null
              : context.tr('أقدم طلب {0}', [_date83(context, since)]),
          a['support'] as int,
          () => support('support'),
        ),
    ];
    if (rows.isEmpty) {
      return Row(
        key: const ValueKey('owner83-clear'),
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            color: c.brightness == Brightness.dark
                ? const Color(0xff6fd3a4)
                : const Color(0xff18794e),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(context.tr('مفيش حاجة مستنية قرارك دلوقتي.'))),
        ],
      );
    }
    return Column(
      children: [
        for (final (i, (id, name, detail, count, tap)) in rows.indexed) ...[
          if (i > 0) const Divider(height: 1),
          ListTile(
            key: ValueKey('owner83-need-$id'),
            contentPadding: EdgeInsets.zero,
            title: Text(name),
            subtitle: detail == null
                ? null
                : Text(
                    detail,
                    style: id == 'reports' ? TextStyle(color: c.error) : null,
                  ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (count > 0) _Count83(count),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
            onTap: tap,
          ),
        ],
      ],
    );
  }

  /// Three things that decide whether the first visitors stay. Each one closes
  /// itself, and the card leaves once they are done.
  Widget? steps(Json view, bool enabled) {
    final start = view['start'] as Json;
    final posts = start['posts'] as int, members = start['members'] as int;
    final staff = (view['staff'] as List).length;
    final items = [
      (
        'write',
        context.tr('اكتب 3 مواقف حقيقية بنفسك'),
        posts,
        3,
        () => _createPost67(context),
      ),
      (
        'invite',
        context.tr('ادعي أول 5 أشخاص تعرفهم'),
        members,
        5,
        () => open(_OwnerTab83.people),
      ),
      (
        'staff',
        context.tr('عيّن مشرف تاني عشان الاعتراضات'),
        staff,
        1,
        () => open(_OwnerTab83.people),
      ),
    ];
    if (members >= 25 || items.every((i) => i.$3 >= i.$4)) return null;
    final c = Theme.of(context).colorScheme;
    return _Card83(
      key: const ValueKey('owner83-start'),
      title: context.tr('أول خطواتك'),
      child: Column(
        children: [
          for (final (i, (id, name, done, goal, tap)) in items.indexed) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              key: ValueKey('owner83-step-$id'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                done >= goal
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
                color: done >= goal ? c.primary : c.outline,
              ),
              title: Text(
                name,
                style: done >= goal
                    ? TextStyle(color: c.onSurfaceVariant)
                    : null,
              ),
              trailing: Text(
                context.tr('{0} من {1}', [
                  number(math.min(done, goal)),
                  number(goal),
                ]),
                style: TextStyle(color: c.onSurfaceVariant),
              ),
              onTap: done >= goal || !enabled ? null : tap,
            ),
          ],
        ],
      ),
    );
  }

  Widget waiting(Json value) {
    final items = (value['items'] as List).cast<Json>();
    final count = value['count'] as int;
    return _Card83(
      title: context.tr('مواقف مستنية أول ردّ'),
      trailing: count == 0 ? null : _Count83(count),
      child: items.isEmpty
          ? Text(context.tr('مفيش مواقف من الأعضاء مستنية ردّ.'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr('ردّك على حد جديد بيزوّد فرصة إنه يكتب تاني.'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 4),
                for (final (i, row) in items.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    key: ValueKey('owner83-post-${row['id']}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      row['text'] as String,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textDirection: contentDirection(
                        row['text'] as String,
                        null,
                      ),
                    ),
                    subtitle: Text(
                      [
                        if (topics[row['topic']] case final topic?)
                          context.tr(topic.label),
                        _date83(context, DateTime.parse(row['at'] as String)),
                      ].join(' · '),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      await _thread(context, row['id'] as String);
                      if (mounted) await run('view');
                    },
                  ),
                ],
              ],
            ),
    );
  }

  // Review

  Future<void> support(String part) async {
    if (!allowed) return;
    await pushPage<void>(
      context,
      (_) => _Help75(owner: widget.owner, queue: true, part: part),
      private: true,
    );
    if (mounted) await run('view');
  }

  List<Widget> review(Json view, bool enabled) {
    final a = view['attention'] as Json;
    Widget inbox(String part, IconData icon, String name, String none) {
      final open = a[part] as int? ?? 0;
      return ListTile(
        key: ValueKey('owner83-$part'),
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(name),
        subtitle: Text(
          open == 0 ? none : context.tr('{0} مفتوح', [number(open)]),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (open > 0) _Count83(open),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
        onTap: enabled ? () => support(part) : null,
      );
    }

    return [
      _Card83(
        child: Column(
          children: [
            inbox(
              'private',
              Icons.forum_outlined,
              context.tr('بلاغات الرسايل والمجموعات'),
              context.tr('مفيش بلاغات مفتوحة'),
            ),
            const Divider(height: 1),
            inbox(
              'support',
              Icons.support_agent_rounded,
              context.tr('طلبات الدعم'),
              context.tr('مفيش طلبات مفتوحة'),
            ),
          ],
        ),
      ),
      _Manage72(widget.owner, panel: true),
    ];
  }

  // People

  String? memberIn(String value) {
    final text = value.trim();
    if (_uuid.hasMatch(text)) return text.toLowerCase();
    final uri = Uri.tryParse(text);
    return uri == null ? null : liveFocus(uri)['person'];
  }

  Future<void> appoint(String member, bool enabled, {String? name}) async {
    final yes = await _confirmAction(
      context,
      enabled ? context.tr('تعيين مشرف') : context.tr('إزالة مشرف'),
      enabled
          ? context.tr(
              'هيقدر يراجع البلاغات والاعتراضات وطلبات الدعم، ومعاها الكلام اللي الأعضاء يشاركوه من رسايلهم الخاصة. مش هيشوف لوحة المالك أو يغيّر الإعدادات.',
            )
          : context.tr('هيرجع عضو عادي على طول. قراراته القديمة بتفضل.'),
      context.tr('تأكيد'),
    );
    if (!yes || !mounted) return;
    if (await run('staff', {'member': member, 'enabled': enabled}) &&
        mounted &&
        enabled) {
      link.clear();
      setState(() {});
    }
  }

  List<Widget> people(Json view, bool enabled) {
    final totals = (view['figures'] as Json)['totals'] as Json;
    final staff = (view['staff'] as List).cast<Json>();
    final c = Theme.of(context).colorScheme;
    final member = memberIn(link.text);
    final retention = ref.watch(liveProvider).safety67['retention74'] as Json?;
    return [
      _Card83(
        title: context.tr('المشرفين'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr(
                'المشرف بيراجع البلاغات وطلبات الدعم بس. أي اعتراض محتاج مشرف غير اللي أخد القرار الأول، فعيّن واحد على الأقل.',
              ),
              style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
            ),
            for (final person in staff)
              ListTile(
                key: ValueKey('owner83-staff-${person['id']}'),
                contentPadding: EdgeInsets.zero,
                leading: PersonaAvatar(
                  index: person['avatar'] as int,
                  size: 38,
                ),
                title: Text(person['name'] as String),
                subtitle: Text(
                  context.tr('مشرف من {0}', [
                    _date83(context, DateTime.parse(person['since'] as String)),
                  ]),
                ),
                trailing: TextButton(
                  onPressed: enabled
                      ? () => appoint(person['id'] as String, false)
                      : null,
                  child: Text(context.tr('إزالة')),
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('owner83-link'),
              controller: link,
              enabled: enabled,
              textDirection: TextDirection.ltr,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: context.tr('رابط شخصية العضو'),
                helperText: context.tr(
                  'العضو بيلاقيه في إعدادات الحساب: «شارك رابط شخصيتي».',
                ),
                helperMaxLines: 3,
                errorText: link.text.trim().isEmpty || member != null
                    ? null
                    : context.tr('ده مش رابط شخصية من غريب.'),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            FilledButton(
              key: const ValueKey('owner83-appoint'),
              onPressed: enabled && member != null
                  ? () => appoint(member, true)
                  : null,
              child: Text(context.tr('تعيين مشرف')),
            ),
          ],
        ),
      ),
      if (view['suspended'] case final List<dynamic> rows when rows.isNotEmpty)
        _SuspendedList86(
          rows.cast<Json>(),
          enabled ? (row) => run('lift', {'id': row['id']}) : null,
        ),
      if (view['groups'] case final Json groups
          when (groups['count'] as int) > 0)
        _GroupPanel87(
          groups,
          read: (row) async {
            await _openWatch87(
              context,
              row['id'] as String,
              row['name'] as String,
            );
            if (mounted) await run('view');
          },
          change: enabled
              ? (row) => run('group', {
                  'group': row['id'],
                  'stopped': row['stopped'] != true,
                })
              : null,
        ),
      _Launch75(widget.owner, retention: retention),
      Text(
        context.tr('الإجمالي: أعضاء {0}، مواقف {1}، ردود {2}', [
          number(totals['members'] as int),
          number(totals['posts'] as int),
          number(totals['replies'] as int),
        ]),
        style: TextStyle(color: c.onSurfaceVariant),
      ),
      if (view['meetings92'] case final Json m)
        Text(
          context.tr(
            'لقاءات بدأت {0} · اكتملت {1} · رسالة تعارف {2} · ردّ متبادل {3}',
            [
              number(m['starts'] as int),
              number(m['completed'] as int),
              number(m['sent'] as int),
              number(m['answered'] as int),
            ],
          ),
          key: const ValueKey('owner92-meetings'),
          style: TextStyle(color: c.onSurfaceVariant),
        ),
      if (view['strangers'] case final Json strangers)
        Text(
          view['meetings92'] != null
              ? context.tr('كروت مفتوحة {0}', [
                  number(strangers['open'] as int),
                ])
              : context.tr('غريب النهارده: كروت مفتوحة {0}، مقابلات {1}', [
                  number(strangers['open'] as int),
                  number(strangers['met'] as int),
                ]),
          key: const ValueKey('owner89-strangers'),
          style: TextStyle(color: c.onSurfaceVariant),
        ),
    ];
  }

  // Settings

  List<Widget> settings(Json view, bool enabled) {
    final site = view['site'] as Json;
    final live = site['notice'] as Json?;
    final c = Theme.of(context).colorScheme;
    final quiet = TextStyle(color: c.onSurfaceVariant, height: 1.6);
    return [
      _Card83(
        title: context.tr('إعلان للأعضاء'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (live != null) ...[
              Text(
                live['text'] as String,
                key: const ValueKey('owner83-notice-live'),
                textDirection: contentDirection(live['text'] as String, null),
                style: const TextStyle(height: 1.6, fontSize: 16),
              ),
              Text(
                context.tr('ظاهر لحد {0}', [
                  _latin83(
                    MaterialLocalizations.of(context).formatMediumDate(
                      DateTime.parse(live['until'] as String).toLocal(),
                    ),
                  ),
                ]),
                style: quiet,
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  key: const ValueKey('owner83-notice-off'),
                  onPressed: enabled
                      ? () => run('notice', {'text': null})
                      : null,
                  child: Text(context.tr('شيل الإعلان')),
                ),
              ),
            ] else ...[
              Text(context.tr('بيظهر فوق الرئيسية لكل الأعضاء.'), style: quiet),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('owner83-notice'),
                controller: notice,
                enabled: enabled,
                maxLength: 280,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: context.tr('اكتب الإعلان هنا'),
                  alignLabelWithHint: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final n in [1, 3, 7, 30])
                    ChoiceChip(
                      key: ValueKey('owner83-notice-$n'),
                      label: Text(_length83(context, n * 1440)),
                      showCheckmark: false,
                      selected: noticeDays == n,
                      onSelected: (_) => setState(() => noticeDays = n),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton(
                key: const ValueKey('owner83-notice-send'),
                onPressed: enabled && notice.text.trim().isNotEmpty
                    ? () async {
                        if (await run('notice', {
                              'text': notice.text.trim(),
                              'days': noticeDays,
                            }) &&
                            mounted) {
                          notice.clear();
                          setState(() {});
                        }
                      }
                    : null,
                child: Text(context.tr('انشر الإعلان')),
              ),
            ],
          ],
        ),
      ),
      _Card83(
        child: SwitchListTile(
          key: const ValueKey('owner83-pause'),
          contentPadding: EdgeInsets.zero,
          title: Text(context.tr('وقف النشر العام مؤقتًا')),
          subtitle: Text(
            context.tr(
              'للطوارئ. الأعضاء مش هيقدروا ينشروا أو يردّوا. القراءة والرسائل الخاصة والإبلاغ هيفضلوا شغّالين.',
            ),
          ),
          value: site['paused'] == true,
          onChanged: !enabled
              ? null
              : (on) async {
                  if (on &&
                      !await _confirmAction(
                        context,
                        context.tr('وقف النشر العام مؤقتًا'),
                        context.tr(
                          'كل الأعضاء هيشوفوا إن النشر متوقف لحد ما ترجّعه بنفسك.',
                        ),
                        context.tr('وقّف النشر'),
                      )) {
                    return;
                  }
                  if (mounted) await run('pause', {'enabled': on});
                },
        ),
      ),
      _Card83(
        title: context.tr('الإخفاء بعد البلاغات'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr(
                'المشاركة بتختفي لحد ما تتراجع لما العدد ده من الحسابات المختلفة يبلّغ عنها. الحساب اللي عمره أقل من يوم مش بيتحسب.',
              ),
              style: quiet,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final n in [2, 3, 4, 5, 8])
                  ChoiceChip(
                    key: ValueKey('owner83-hold-$n'),
                    label: Text(number(n)),
                    selected: site['hold'] == n,
                    showCheckmark: false,
                    onSelected: enabled
                        ? (_) {
                            if (site['hold'] != n) run('hold', {'count': n});
                          }
                        : null,
                  ),
              ],
            ),
          ],
        ),
      ),
      _Card83(
        title: context.tr('سجل القرارات'),
        child: history((view['log'] as List).cast<Json>()),
      ),
    ];
  }

  String deed(Json row) => switch (row['what']) {
    'noticeOn' => context.tr('نشر إعلان'),
    'noticeOff' => context.tr('إزالة الإعلان'),
    'closed' => context.tr('وقف النشر العام'),
    'opened' => context.tr('رجوع النشر العام'),
    'hold' => context.tr('حدّ الإخفاء بقى {0}', [number(row['count'] as int)]),
    'staffOn' => context.tr('تعيين مشرف'),
    'staffOff' => context.tr('إزالة مشرف'),
    'restore' => context.tr('قبول الاعتراض'),
    'keep' => context.tr('تثبيت القرار'),
    'close' => context.tr('إغلاق البلاغ'),
    'pause' => context.tr('إخفاء وإيقاف مؤقت'),
    'suspend' => context.tr('إيقاف حساب بعد بلاغ'),
    'groupStop' => context.tr('إيقاف مجموعة'),
    'groupOpen' => context.tr('رجوع مجموعة'),
    'lift' => context.tr('رجوع حساب موقوف'),
    _ => context.tr('إخفاء للجميع'),
  };

  Widget history(List<Json> log) {
    if (log.isEmpty) {
      return Text(context.tr('أي قرار منك أو من المشرفين هيتسجّل هنا.'));
    }
    final quiet = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Column(
      children: [
        for (final (i, row) in log.indexed) ...[
          if (i > 0) const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      deed(row),
                      if (row['name'] is String) row['name'],
                    ].join(' · '),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  [
                    row.containsKey('by')
                        ? row['by'] ?? context.tr('مشرف سابق')
                        : context.tr('إنت'),
                    _date83(context, DateTime.parse(row['at'] as String)),
                  ].join(' · '),
                  style: quiet,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Dates come with Arabic digits and counts with Latin ones. Side by side on
/// one page they read as a mistake, so this page keeps to the second.
String _latin83(String text) => text.replaceAllMapped(
  RegExp('[٠-٩]'),
  (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0660 + 0x30),
);

String _date83(BuildContext context, DateTime date) =>
    _latin83(_age(context, date));

/// A length of time in words, with the Arabic forms for one, two and a few.
String _length83(BuildContext context, num minutes) {
  final (n, one, two, few, many) = switch (minutes) {
    < 59.5 => (
      math.max(1, minutes.round()),
      'دقيقة واحدة',
      'دقيقتين',
      '{0} دقايق',
      '{0} دقيقة',
    ),
    < 1410 => (
      (minutes / 60).round(),
      'ساعة واحدة',
      'ساعتين',
      '{0} ساعات',
      '{0} ساعة',
    ),
    _ => ((minutes / 1440).round(), 'يوم واحد', 'يومين', '{0} أيام', '{0} يوم'),
  };
  return switch (n) {
    1 => context.tr(one),
    2 => context.tr(two),
    _ => context.tr(n <= 10 ? few : many, [
      MaterialLocalizations.of(context).formatDecimal(n),
    ]),
  };
}

/// Four equal places that scroll sideways when large words don't fit.
class _OwnerTabs83 extends StatelessWidget {
  const _OwnerTabs83({
    required this.selected,
    required this.label,
    required this.pending,
    required this.choose,
  });
  final _OwnerTab83 selected;
  final String Function(_OwnerTab83) label;
  final int Function(_OwnerTab83) pending;
  final void Function(_OwnerTab83) choose;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.outlineVariant)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: MediaQuery.sizeOf(context).width,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final value in _OwnerTab83.values)
                  Semantics(
                    selected: selected == value,
                    child: InkWell(
                      key: ValueKey('owner83-${value.name}'),
                      onTap: () => choose(value),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 50),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              width: 2.5,
                              color: selected == value
                                  ? c.primary
                                  : Colors.transparent,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              label(value),
                              style: TextStyle(
                                color: selected == value
                                    ? c.primary
                                    : c.onSurfaceVariant,
                                fontWeight: selected == value
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            if (pending(value) > 0) ...[
                              const SizedBox(width: 6),
                              _Count83(pending(value)),
                            ],
                          ],
                        ),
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

class _Count83 extends StatelessWidget {
  const _Count83(this.value);
  final int value;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 24),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        MaterialLocalizations.of(context).formatDecimal(value),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: c.onPrimaryContainer,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _Card83 extends StatelessWidget {
  const _Card83({super.key, this.title, this.trailing, required this.child});
  final String? title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Paper(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title!,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (trailing case final extra?) extra,
              ],
            ),
            const SizedBox(height: 10),
          ],
          child,
        ],
      ),
    ),
  );
}

/// Four numbers, each beside the same length of time before it.
class _Figures83 extends StatelessWidget {
  const _Figures83(this.figures);
  final Json figures;

  @override
  Widget build(BuildContext context) {
    final now = figures['current'] as Json;
    final before = figures['previous'] as Json?;
    final m = MaterialLocalizations.of(context);
    int spoken(Json p) => (p['posts'] as int) + (p['replies'] as int);
    int? rate(Json? p) => p == null || p['due'] == 0
        ? null
        : (100 * (p['prompt'] as int) / (p['due'] as int)).round();
    String change(int? current, int? past, {bool points = false}) {
      if (current == null) return context.tr('لسه مفيش مواقف كفاية');
      if (past == null) return context.tr('أول فترة نقيسها');
      final gap = current - past;
      if (gap == 0) return context.tr('زي الفترة اللي قبلها');
      final amount = '${m.formatDecimal(gap.abs())}${points ? '٪' : ''}';
      return gap > 0
          ? context.tr('أكتر بـ{0} من اللي قبلها', [amount])
          : context.tr('أقل بـ{0} من اللي قبلها', [amount]);
    }

    final prompt = rate(now);
    final median = now['wait'] as num?;
    final tiles = [
      (
        'people',
        context.tr('ناس شاركت'),
        m.formatDecimal(now['people'] as int),
        change(now['people'] as int, before?['people'] as int?),
      ),
      (
        'words',
        context.tr('مشاركات وردود'),
        m.formatDecimal(spoken(now)),
        change(spoken(now), before == null ? null : spoken(before)),
      ),
      (
        'members',
        context.tr('أعضاء جداد'),
        m.formatDecimal(now['members'] as int),
        change(now['members'] as int, before?['members'] as int?),
      ),
      (
        'prompt',
        context.tr('ردّ خلال 24 ساعة'),
        prompt == null ? '—' : '${m.formatDecimal(prompt)}٪',
        median == null
            ? change(prompt, rate(before), points: true)
            : context.tr('أول ردّ بييجي بعد {0}', [_length83(context, median)]),
      ),
    ];
    final c = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final columns = box.maxWidth >= 260 * scale ? 2 : 1;
        final width = (box.maxWidth - 12 * (columns - 1)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 16,
          children: [
            for (final (id, name, value, note) in tiles)
              SizedBox(
                key: ValueKey('owner83-figure-$id'),
                width: width.floorToDouble(),
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: TextStyle(color: c.onSurfaceVariant)),
                      Text(
                        value,
                        style: TextStyle(
                          color: c.onSurface,
                          fontSize: 30,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        note,
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One column a day. Tapping or pointing at a day reads its numbers, and the
/// same numbers are available as rows.
class _Days83 extends StatefulWidget {
  const _Days83(this.days, {super.key});
  final List<Json> days;
  @override
  State<_Days83> createState() => _DaysState83();
}

class _DaysState83 extends State<_Days83> {
  late int picked = widget.days.length - 1;
  bool rows = false;

  int total(Json day) => (day['posts'] as int) + (day['replies'] as int);

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final m = MaterialLocalizations.of(context);
    final days = widget.days;
    final top = days.map(total).fold(0, math.max);
    // Clean steps: 2, 4, 10, 20, 40, 100…
    var ceiling = 2;
    for (var unit = 1; ceiling < top; unit *= 10) {
      for (final step in [2, 4, 10]) {
        if (ceiling < top) ceiling = step * unit;
      }
    }
    String date(Json day) =>
        _latin83(m.formatShortMonthDay(DateTime.parse(day['day'] as String)));
    String words(Json day) =>
        context.tr('{0}: مشاركات {1}، ردود {2}، أعضاء جداد {3}', [
          date(day),
          m.formatDecimal(day['posts'] as int),
          m.formatDecimal(day['replies'] as int),
          m.formatDecimal(day['members'] as int),
        ]);
    final quiet = TextStyle(color: c.onSurfaceVariant, fontSize: 12);
    const height = 132.0;
    final chart = SizedBox(
      height: height + 24,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: height,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final value in [ceiling, ceiling ~/ 2, 0])
                  Text(
                    m.formatDecimal(value),
                    textScaler: TextScaler.noScaling,
                    style: quiet.copyWith(height: 1),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final slot = box.maxWidth / days.length;
                final every = (44 / slot).ceil().clamp(1, days.length);
                return Stack(
                  children: [
                    for (final share in [0.0, .5, 1.0])
                      PositionedDirectional(
                        top: 5 + (height - 10) * share,
                        start: 0,
                        end: 0,
                        child: Container(height: 1, color: c.outlineVariant),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (i, day) in days.indexed)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: picked == i,
                              label: words(day),
                              excludeSemantics: true,
                              onTap: () => setState(() => picked = i),
                              child: MouseRegion(
                                onEnter: (_) => setState(() => picked = i),
                                child: GestureDetector(
                                  key: ValueKey('owner83-day-$i'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() => picked = i),
                                  child: Column(
                                    children: [
                                      Container(
                                        height: height - 5,
                                        padding: const EdgeInsets.only(top: 5),
                                        alignment: Alignment.bottomCenter,
                                        child: Container(
                                          width: math.min(24, slot * .62),
                                          height:
                                              (height - 10) *
                                              total(day) /
                                              ceiling,
                                          decoration: BoxDecoration(
                                            color: picked == i
                                                ? c.primary
                                                : c.primary.withValues(
                                                    alpha: .55,
                                                  ),
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                  top: Radius.circular(4),
                                                ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 9),
                                      SizedBox(
                                        height: 16,
                                        child:
                                            (days.length - 1 - i) % every == 0
                                            ? OverflowBox(
                                                maxWidth: 60,
                                                child: Text(
                                                  m.formatDecimal(
                                                    DateTime.parse(
                                                      day['day'] as String,
                                                    ).day,
                                                  ),
                                                  textScaler:
                                                      TextScaler.noScaling,
                                                  style: quiet,
                                                ),
                                              )
                                            : null,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!rows) ...[
          chart,
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Text(
              words(days[picked]),
              key: const ValueKey('owner83-day'),
              style: TextStyle(color: c.onSurface, height: 1.5),
            ),
          ),
        ] else
          for (final day in days.reversed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(words(day), style: const TextStyle(height: 1.5)),
            ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            key: const ValueKey('owner83-rows'),
            onPressed: () => setState(() => rows = !rows),
            child: Text(
              rows ? context.tr('عرض الرسم') : context.tr('عرض الأرقام'),
            ),
          ),
        ),
      ],
    );
  }
}

/// The owner's notice, and the state of public writing, on every member's home.
class _SiteNotice83 extends ConsumerStatefulWidget {
  const _SiteNotice83(this.site);
  final Json site;
  @override
  ConsumerState<_SiteNotice83> createState() => _SiteNoticeState83();
}

class _SiteNoticeState83 extends ConsumerState<_SiteNotice83> {
  static const _stored = 'ghareeb.notice83';

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final store = ref.watch(localStoreProvider);
    final notice = widget.site['notice'] as Json?;
    final closed = store.getInt(_stored) == notice?['at'];
    Widget row(IconData icon, String? title, String text, {Widget? action}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Paper(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 6, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: c.primary, size: 22),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null)
                        Text(
                          title,
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      Text(
                        text,
                        textDirection: contentDirection(text, null),
                        style: TextStyle(color: c.onSurface, height: 1.6),
                      ),
                    ],
                  ),
                ),
                action ?? const SizedBox(width: 8),
              ],
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.site['paused'] == true)
          KeyedSubtree(
            key: const ValueKey('site83-paused'),
            child: row(
              Icons.pause_circle_outline_rounded,
              null,
              context.tr(
                'النشر العام متوقف مؤقتًا من إدارة غريب. القراءة والرسائل الخاصة شغّالين.',
              ),
            ),
          ),
        if (notice != null && !closed)
          KeyedSubtree(
            key: const ValueKey('site83-notice'),
            child: row(
              Icons.campaign_outlined,
              context.tr('من إدارة غريب'),
              notice['text'] as String,
              action: IconButton(
                key: const ValueKey('site83-close'),
                tooltip: context.tr('إخفاء الإعلان'),
                onPressed: () async {
                  await store.setInt(_stored, notice['at'] as int);
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ),
          ),
      ],
    );
  }
}
