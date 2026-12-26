part of 'network.dart';

/// Account safety is separate from the fictional reviewer in the playground.
/// The server only provides the current viewer's reports and permissions.
class _Manage72 extends ConsumerStatefulWidget {
  const _Manage72(this.owner, {this.panel = false});
  final String owner;

  /// Only the review queue, inside the owner's panel.
  final bool panel;

  @override
  ConsumerState<_Manage72> createState() => _ManageState72();
}

class _ManageState72 extends ConsumerState<_Manage72> {
  late bool review = widget.panel;
  bool retention = false;
  Timer? _previewTimer;

  @override
  void dispose() {
    _previewTimer?.cancel();
    super.dispose();
  }

  String number(int value) =>
      MaterialLocalizations.of(context).formatDecimal(value);

  String age(int hours) => hours == 0
      ? context.tr('من أقل من ساعة')
      : context.tr('من {0} ساعة', [number(hours)]);

  String reason(Object? key) => switch (key) {
    'privacy' => context.tr('خصوصية'),
    'abuse' => context.tr('إساءة'),
    _ => context.tr('إزعاج'),
  };

  String span(int hours) => context.tr('{0} ساعة', [number(hours)]);

  Future<void> changeFilter(String filter, int page) async {
    if (!active || ref.read(liveProvider).safety67['admin'] != true) return;
    await _act(context, ref, 'safety67', {
      'choice': 'reviewFilter',
      'filter': filter,
      'page': page,
    });
  }

  bool get active {
    if (!mounted || !canOpenPage(context) || ref.read(_playground) != null) {
      return false;
    }
    final state = ref.read(liveProvider);
    return state.me?.id == widget.owner &&
        !state.busy &&
        !state.offline &&
        state.safety67.isNotEmpty;
  }

  bool stillListed(Json row, bool reviewer) {
    if (!active) return false;
    final data = ref.read(liveProvider).safety67;
    if (reviewer && data['admin'] != true) return false;
    return (data[reviewer ? 'queue' : 'cases'] as List? ?? const [])
        .whereType<Json>()
        .any(
          (item) =>
              item['post'] == row['post'] &&
              item['status'] == row['status'] &&
              item['version'] == row['version'] &&
              item['body'] == row['body'],
        );
  }

  Future<void> decide(Json row, String op, String title) async {
    if (!stillListed(row, op != 'appeal')) return;
    int? hours;
    if (op == 'pause') {
      hours = await showPageDialog<int>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(ctx.tr('مدة الإيقاف')),
          children: [
            for (final n in [1, 24, 72])
              SimpleDialogOption(
                key: ValueKey('manage73-hours-$n'),
                onPressed: () => closePage(ctx, n),
                child: Text(span(n)),
              ),
            SimpleDialogOption(
              onPressed: () => closePage(ctx),
              child: Text(ctx.tr('إلغاء')),
            ),
          ],
        ),
      );
      if (hours == null || !mounted || !stillListed(row, true)) return;
    }
    if (!mounted) return;
    if (op != 'inspect') {
      final yes = await _confirmAction(context, title, switch (op) {
        'pause' => context.tr(
          'هتختفي المشاركة، والنشر والتواصل هيتوقفوا لمدة {0}.',
          [span(hours!)],
        ),
        'hide' => context.tr(
          'هتختفي من النقاش لكل الشخصيات. صاحبها يقدر يعترض من مركز الأمان.',
        ),
        'restore' => context.tr(
          'لو رفعت الإخفاء هتظهر المشاركة تاني، ما عدا للي بلّغ عنها.',
        ),
        'keep' => context.tr('اترفض الاعتراض والمشاركة فضلت مخفية'),
        'close' => context.tr('المشاركة هتفضل متاحة لغير اللي بلّغوا عنها.'),
        _ => context.tr('الاعتراض هيفضل مفتوح لحد ما يراجعه مشرف مختلف.'),
      }, context.tr('تأكيد'));
      if (!yes || !stillListed(row, op != 'appeal')) return;
    }
    if (!mounted) return;
    await _act(
      context,
      ref,
      'safety67',
      {
        'choice': op,
        'post': row['post'],
        'phase': row['status'],
        'version': row['version'],
        if (hours != null) 'hours': hours,
      },
      success: op == 'inspect' ? null : context.tr('اتحدّثت حالة البلاغ.'),
    );
  }

  Future<void> unblock(Member member) async {
    if (!active ||
        !await _confirmAction(
          context,
          context.tr('فكّ الحظر؟'),
          context.tr('المتابعة والرسائل القديمة مش هترجع تلقائيًا.'),
          context.tr('فكّ الحظر'),
        )) {
      return;
    }
    if (!mounted || !active) return;
    await _act(context, ref, 'block', {'member': member.id, 'enabled': false});
  }

  Widget panel(List<Widget> rows) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Paper(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      ),
    ),
  );

  Widget heading(String label) =>
      Text(label, style: Theme.of(context).textTheme.titleMedium);

  Widget reviewTools(Json review, bool busy) {
    final counts = review['counts'] as Json;
    final page = review['page'] as int;
    final pages = review['pages'] as int;
    final filter = review['filter'] as String;
    final labels = {
      'all': context.tr('الكل'),
      'overdue': context.tr('مرّ عليها ٢٤ ساعة'),
      'appeals': context.tr('مراجعة الاعتراضات'),
      for (final key in ['privacy', 'abuse', 'spam']) key: reason(key),
    };
    return panel([
      Row(
        children: [
          Expanded(child: heading(context.tr('مراجعة البلاغات'))),
          if (!widget.panel)
            IconButton(
              tooltip: context.tr('تحديث البلاغات'),
              onPressed: busy
                  ? null
                  : () => ref.read(liveProvider.notifier).refresh(),
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      Text(
        context.tr(
          'الأقدم الأول. بنجمع بلاغات المشاركة الواحدة، ومشرف مختلف بيراجع الاعتراض.',
        ),
      ),
      // A handful of cases reads faster than a row of filters.
      if (!widget.panel || filter != 'all' || (counts['all'] as int) > 5) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final item in labels.entries)
              if (!widget.panel || item.key == filter || counts[item.key] != 0)
                ChoiceChip(
                  key: ValueKey('manage73-filter-${item.key}'),
                  label: Text(
                    '${item.value} · ${number(counts[item.key] as int)}',
                  ),
                  selected: item.key == filter,
                  onSelected: busy || item.key == filter
                      ? null
                      : (_) => changeFilter(item.key, 0),
                ),
          ],
        ),
      ],
      if (pages > 1)
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              onPressed: busy || page == 0
                  ? null
                  : () => changeFilter(filter, page - 1),
              child: Text(context.tr('السابق')),
            ),
            Text('${number(page + 1)} / ${number(pages)}'),
            TextButton(
              onPressed: busy || page == pages - 1
                  ? null
                  : () => changeFilter(filter, page + 1),
              child: Text(context.tr('التالي')),
            ),
          ],
        ),
      if (counts[filter] == 0)
        Text(context.tr('مفيش بلاغات متاحة للمراجعة دلوقتي.')),
    ]);
  }

  Widget reviewSummary(Json stats) {
    final labels = {
      'open': context.tr('حالات مفتوحة'),
      'appeals': context.tr('الاعتراض في انتظار المراجعة'),
      'overdue': context.tr('مرّ عليها ٢٤ ساعة'),
      'hidden': context.tr('مشاركات مخفية'),
      'paused': context.tr('حسابات موقوفة مؤقتًا'),
      'blocked': context.tr('حسابات حظرها مستخدم واحد على الأقل'),
      'abuse': context.tr('حسابات اتخفى لها محتوى بعد بلاغ إساءة'),
      'restored': context.tr('اعتراضات مقبولة'),
      'closed': context.tr('بلاغات اتقفلت من غير إخفاء'),
    };
    final defense = stats['defense'] as Json?;
    final audit = (stats['audit'] as List).whereType<Json>();
    final limits = {
      'abuse': context.tr('إساءة'),
      'copy': context.tr('إزعاج أو تكرار'),
      'reach': context.tr('تواصل متكرر بسرعة'),
      'signup': context.tr('تسجيلات متشابهة بسرعة'),
    };
    String action(Json event) => switch (event['choice']) {
      'restore' => context.tr('قبول الاعتراض'),
      'keep' => context.tr('تثبيت القرار'),
      'close' => context.tr('إغلاق البلاغ'),
      'pause' =>
        '${context.tr('إخفاء وإيقاف مؤقت')} · ${span(event['hours'] as int)}',
      _ => context.tr('إخفاء للجميع'),
    };
    Widget amount(String label, int count) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 10),
          Text(number(count), style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
    return panel([
      ExpansionTile(
        key: const ValueKey('manage73-stats'),
        tilePadding: EdgeInsets.zero,
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: heading(context.tr('الأمان في المجتمع كله')),
        children: [
          for (final item in labels.entries)
            amount(item.value, stats[item.key] as int),
          if (defense != null) ...[
            const Divider(),
            heading(context.tr('محاولات مرفوضة خلال آخر ٢٤ ساعة تقريبًا')),
            for (final item in limits.entries)
              amount(item.value, defense[item.key] as int),
          ],
          if (audit.isNotEmpty) ...[
            const Divider(),
            heading(context.tr('آخر قرارات المراجعة')),
            for (final event in audit)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text('${action(event)} · ${age(event['age'] as int)}'),
              ),
          ],
        ],
      ),
    ]);
  }

  Widget ticket(Json row, bool admin, bool busy) {
    final locale = MaterialLocalizations.of(context);
    final isAppeal = row['status'] == 'appealed';
    final reasons = row['reasons'] as List? ?? [row['reason']];
    final expires = DateTime.tryParse('${row['previewUntil']}');
    final preview = expires != null && expires.isAfter(DateTime.now()) && !busy;
    final until = DateTime.tryParse('${row['until']}')?.toLocal();
    final label = admin
        ? (isAppeal ? context.tr('مراجعة اعتراض') : context.tr('بلاغ للمراجعة'))
        : row['mine'] == true
        ? context.tr('بلاغ قدّمته')
        : context.tr('قرار على مشاركتك');
    final kind =
        row['round'] == true || row['post'].toString().startsWith('round:')
        ? context.tr('لو كنت مكاني')
        : row['reply'] == true
        ? context.tr('ردّ')
        : context.tr('منشور');
    final when = DateTime.tryParse('${row['date']}')?.toLocal();
    final options = admin
        ? !preview || row['body'] is! String
              ? {'inspect': context.tr('عرض الكلام المُبلّغ عنه')}
              : isAppeal
              ? {
                  'restore': context.tr('قبول الاعتراض'),
                  'keep': context.tr('تثبيت القرار'),
                }
              : {
                  'close': context.tr('قفل البلاغ'),
                  'hide': context.tr('إخفاء للجميع'),
                  'pause': context.tr('إخفاء وإيقاف مؤقت'),
                }
        : <String, String>{
            if (row['mine'] != true && row['status'] == 'hidden')
              'appeal': context.tr('طلب إعادة المراجعة'),
          };
    return panel([
      heading(label),
      const SizedBox(height: 4),
      Text(
        [
          kind,
          ...reasons.map(reason),
          if (row['reports'] case final int count)
            context.tr('بلاغات {0}', [number(count)]),
          if (row['age'] case final int hours) age(hours),
          if (when != null)
            MaterialLocalizations.of(context).formatShortDate(when),
        ].join(' · '),
      ),
      if (until != null && until.isAfter(DateTime.now()))
        Text(
          context.tr('الإيقاف لحد {0}', [
            '${locale.formatShortDate(until)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(until))}',
          ]),
        ),
      const SizedBox(height: 10),
      if ((admin && preview ? row['body'] : null) case final String body)
        Text(
          body,
          textDirection: contentDirection(body, null),
          style: const TextStyle(height: 1.65),
        )
      else if (!admin)
        Text(switch (row['status']) {
          'restored' => context.tr('اتقبل الاعتراض واترفعت العقوبة'),
          'held' => context.tr('المشاركة مخفية مؤقتًا لحد ما مشرف يراجعها'),
          'hidden' => context.tr('المشاركة مخفية عن الكل'),
          'appealed' => context.tr('الاعتراض قيد المراجعة'),
          'closed' => context.tr('اتقفل البلاغ'),
          'kept' => context.tr('اترفض الاعتراض والمشاركة فضلت مخفية'),
          _ => context.tr('مستني المراجعة'),
        }),
      if (options.isNotEmpty)
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final opt in options.entries)
              OutlinedButton(
                key: ValueKey("manage72-${opt.key}-${row['post']}"),
                onPressed: busy ? null : () => decide(row, opt.key, opt.value),
                child: Text(opt.value),
              ),
          ],
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final board = state.board;
    final data = state.safety67;
    if (ref.watch(_playground) != null ||
        widget.owner != state.me?.id ||
        board == null ||
        data.isEmpty) {
      return widget.panel ? const SizedBox.shrink() : const Scaffold();
    }
    final canReview = data['admin'] == true;
    final aggregate = canReview ? data['retention74'] as Json? : null;
    final measuring = retention && aggregate != null && !state.offline;
    final watching = !measuring && canReview && review;
    final busy = state.busy || state.offline;
    final cases = (data[watching ? 'queue' : 'cases'] as List? ?? const [])
        .whereType<Json>();
    final reviewData = data['review73'] as Json?;
    _previewTimer?.cancel();
    if (watching) {
      for (final row in cases) {
        final expires = DateTime.tryParse('${row['previewUntil']}');
        if (expires == null || !expires.isAfter(DateTime.now())) continue;
        _previewTimer = Timer(expires.difference(DateTime.now()), () {
          if (mounted) setState(() {});
        });
        break;
      }
    }
    Widget option(String key, String title, [String? detail]) => SwitchListTile(
      key: ValueKey('manage72-$key'),
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: detail == null ? null : Text(detail),
      value: data[key] == true,
      onChanged: busy
          ? null
          : (enabled) async {
              if (!active) return;
              await _act(context, ref, 'safety67', {
                'choice': key,
                'enabled': enabled,
                if (key == 'journey75' && enabled) 'compare92': true,
              });
            },
    );
    final queue = [
      if (reviewData != null) reviewTools(reviewData, state.busy),
      for (final row in cases) ticket(row, true, busy),
      if (reviewData != null) reviewSummary(reviewData['stats'] as Json),
    ];
    if (widget.panel) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: queue,
      );
    }
    final owner = _owner83(state);
    return Scaffold(
      key: const ValueKey('manage72'),
      appBar: AppBar(title: Text(context.tr('مركز الأمان'))),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 690),
            child: ListView(
              key: ValueKey((
                'safety-account',
                widget.owner,
                watching,
                measuring,
              )),
              padding: const EdgeInsets.fromLTRB(15, 12, 15, 42),
              children: [
                if (owner)
                  ListTile(
                    key: const ValueKey('manage83-owner'),
                    title: Text(context.tr('لوحة المالك')),
                    subtitle: Text(
                      context.tr('البلاغات والمشرفين والإعدادات في مكان واحد.'),
                    ),
                    leading: const Icon(Icons.space_dashboard_outlined),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _openOwner83(context),
                  ),
                if (data['staff83'] == true)
                  panel([
                    Text(
                      context.tr(
                        'صاحب غريب عيّنك مشرف. بتراجع البلاغات والاعتراضات وطلبات الدعم.',
                      ),
                    ),
                  ]),
                if (canReview && !owner)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        ChoiceChip(
                          label: Text(context.tr('خصوصيتي')),
                          selected: !watching && !measuring,
                          onSelected: (_) => setState(() {
                            review = false;
                            retention = false;
                          }),
                        ),
                        ChoiceChip(
                          key: const ValueKey('manage72-review'),
                          label: Text(context.tr('مراجعة البلاغات')),
                          selected: watching,
                          onSelected: (_) => setState(() {
                            review = true;
                            retention = false;
                          }),
                        ),
                        if (aggregate != null)
                          ChoiceChip(
                            key: const ValueKey('manage74-retention'),
                            label: Text(context.tr('معدّل العودة')),
                            selected: measuring,
                            onSelected: state.offline
                                ? null
                                : (_) => setState(() {
                                    retention = true;
                                    review = false;
                                  }),
                          ),
                      ],
                    ),
                  ),
                if (data['paused'] == true)
                  panel([
                    Text(
                      context.tr(
                        'النشر والتواصل متوقّفين مؤقتًا. تقدر تطلب مراجعة القرار.',
                      ),
                    ),
                  ]),
                if (watching) ...queue,
                if (measuring) _Retention74(aggregate),
                if (!watching && !measuring) ...[
                  ListTile(
                    key: const ValueKey('manage75-help'),
                    leading: const Icon(Icons.support_agent_rounded),
                    title: Text(context.tr('الدعم والبلاغات')),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (data['help84'] case final int n when n > 0)
                          _Count83(n),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                    onTap: busy ? null : () => _openHelp75(context),
                  ),
                  for (final row in cases)
                    row['post'] == 'account'
                        ? _Stopped86(row)
                        : ticket(row, false, busy),
                  panel([
                    heading(context.tr('اختار مين يقدر يوصلك')),
                    option(
                      'followers',
                      context.tr('وقّف المتابعات الجديدة'),
                      context.tr('المتابعين الحاليين مش هيتأثروا.'),
                    ),
                    option(
                      'invites',
                      context.tr('وقّف دعوات «عايز رأيك»'),
                      context.tr(
                        'الدعوات اللي وصلتك هتتسحب ومش هترجع لو فتحتها تاني.',
                      ),
                    ),
                    option(
                      'limitedReplies',
                      context.tr('الردود للي بتابعهم بس'),
                      context.tr(
                        'ينطبق على الردود الجديدة على منشوراتك وتعليقاتك العامة.',
                      ),
                    ),
                  ]),
                  panel([
                    heading(context.tr('كتم تنبيهات النشاط')),
                    Text(
                      context.tr('الكلام هيفضل في النشاط من غير علامة جديد.'),
                    ),
                    option(
                      'quietReplies',
                      context.tr('الردود والاقتباسات والدعوات'),
                    ),
                    option('quietReactions', context.tr('التفاعلات والشكر')),
                    option('quietFollowing', context.tr('المتابعات الجديدة')),
                    option('quietWatch', context.tr('تحديثات النقاشات')),
                  ]),
                  if (state.extended72) const _BrowserNotifications72(),
                  panel([
                    option(
                      'measure',
                      context.tr('أوافق على قياس عودتي'),
                      context.tr(
                        'بنسجّل يوم الموافقة وهل فتحت غريب بعد ١ أو ٧ أو ٣٠ يوم بتوقيت UTC. القياس اختياري، والإدارة بتشوف أعداد مجمّعة بس. لو قفلته هنمسح بيانات القياس.',
                      ),
                    ),
                  ]),
                  panel([
                    option(
                      'journey75',
                      context.tr('أوافق على قياس التفاعل'),
                      context.tr(
                        'بنحسب المشاركات والمتابعات والردود، وهل شفت حوار وفتحت موقف تاني. أعداد مجمّعة من غير نصوص أو أسماء. إيقاف القياس بيمسح موافقتك وبيانات القياس.',
                      ),
                    ),
                  ]),
                  panel([
                    heading(context.tr('شخصيات حظرتها')),
                    if (board.blocked.isEmpty)
                      Text(context.tr('مفيش حد محظور.')),
                    for (final person in board.blocked)
                      Wrap(
                        spacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(person.name),
                          TextButton(
                            onPressed: busy ? null : () => unblock(person),
                            child: Text(context.tr('فكّ الحظر')),
                          ),
                        ],
                      ),
                  ]),
                  TextButton(
                    onPressed: () => _openRules75(context),
                    child: Text(context.tr('الخصوصية وقواعد غريب')),
                  ),
                  TextButton(
                    key: const ValueKey('manage75-exit'),
                    onPressed: busy ? null : () => _openExit75(context),
                    child: Text(
                      context.tr('حذف حسابي نهائيًا'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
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
