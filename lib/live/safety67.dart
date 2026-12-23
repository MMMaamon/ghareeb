part of 'network.dart';

Future<void> _openSafety67(BuildContext context) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final me = scope.read(liveProvider).me?.id;
  if (scope.read(_playground) == null &&
      scope.read(liveProvider).extended72 &&
      me != null) {
    await pushPage<void>(context, (_) => _Manage72(me), private: true);
    return;
  }
  if (me == null || scope.read(_playground) == null) return;
  await pushPage<void>(context, (_) => _SafetyCenter67(me), private: true);
}

class _SafetyCenter67 extends ConsumerStatefulWidget {
  const _SafetyCenter67(this.owner);
  final String owner;
  @override
  ConsumerState<_SafetyCenter67> createState() => _SafetyCenterState67();
}

class _SafetyCenterState67 extends ConsumerState<_SafetyCenter67> {
  bool review = false;

  bool get active {
    if (!mounted || !canOpenPage(context)) return false;
    final s = ref.read(liveProvider);
    return !s.busy &&
        s.me?.id == widget.owner &&
        ref.read(_playground)?.world.viewer == widget.owner;
  }

  Future<void> save(String choice, {bool? enabled, String? post}) async {
    if (!active) return;
    if (choice == 'refer' ||
        choice == 'restore' ||
        choice == 'keep' ||
        choice == 'close') {
      final yes = await _confirmAction(
        context,
        switch (choice) {
          'refer' => context.tr('إحالة لمراجعة مستقلة'),
          'restore' => context.tr('قبول الاعتراض'),
          'keep' => context.tr('تثبيت القرار'),
          _ => context.tr('قفل البلاغ'),
        },
        switch (choice) {
          'refer' => context.tr(
            'شخصية تجريبية تالتة هتراجع الكلام. لو صاحبه اعترض، هيراجعه حد تاني.',
          ),
          'restore' => context.tr(
            'لو رفعت الإخفاء هتظهر المشاركة تاني، ما عدا للي بلّغ عنها.',
          ),
          'keep' => context.tr('اترفض الاعتراض والمشاركة فضلت مخفية'),
          _ => context.tr('المشاركة هتفضل متاحة لغير اللي بلّغوا عنها.'),
        },
        context.tr('تأكيد'),
      );
      if (!yes || !active) return;
    } else if (choice == 'pause' || choice == 'hide') {
      final yes = await _confirmAction(
        context,
        context.tr('إخفاء المشاركة؟'),
        choice == 'pause'
            ? context.tr(
                'هتختفي من النقاش، والنشر والتواصل هيتوقفوا للشخصية التجريبية لمدة يوم. تقدر تعترض من شخصيتها.',
              )
            : context.tr(
                'هتختفي من النقاش لكل الشخصيات. صاحبها يقدر يعترض من مركز الأمان.',
              ),
        context.tr('تأكيد'),
      );
      if (!yes || !active) return;
    }
    if (!mounted) return;
    await _act(
      context,
      ref,
      'safety67',
      {
        'choice': choice,
        if (enabled != null) 'enabled': enabled,
        if (post != null) 'post': post,
      },
      success: post == null ? null : context.tr('اتحدّثت حالة البلاغ.'),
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

  Future<void> erase() async {
    if (!active) return;
    final game = ref.read(_playground)!;
    final world = game.world;
    final name = world.account;
    final client = game.client;
    if (name == null || world.examples.contains(widget.owner)) return;
    final password = await showPageDialog<String>(
      context: context,
      builder: (_) => const _EraseLocal67(),
    );
    if (!active || game.client != client || password == null) return;
    try {
      final token = await _vault(ref.read(liveVaultProvider), {
        'op': 'credential',
        'username': name,
        'password': password,
      });
      if (!active || game.client != client || name != world.account) return;
      world.eraseOwnLocal67(widget.owner, token['password']);
      game._switch('auth');
    } on CommunityError {
      if (mounted) {
        notice(
          context,
          context.tr('ما قدرناش نحذف الحساب. اتأكد من كلمة سر التجربة.'),
        );
      }
    }
  }

  Widget card(List<Widget> children, {Color? color}) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    color: color,
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget decision(Json row, bool busy) {
    final mine = row['mine'] == true;
    final status = row['status'];
    final post = row['post'] as String;
    final date = DateTime.tryParse('${row['date']}')?.toLocal();
    final type = switch (row['reason']) {
      'privacy' => context.tr('خصوصية'),
      'abuse' => context.tr('إساءة'),
      _ => context.tr('إزعاج'),
    };
    final subtitle = switch (status) {
      'referred' => context.tr('البلاغ عند مراجع مستقل'),
      'held' => context.tr('المشاركة مخفية مؤقتًا لحد ما مشرف يراجعها'),
      'hidden' => context.tr('المشاركة مخفية عن الكل'),
      'appealed' => context.tr('الاعتراض قيد المراجعة'),
      'restored' => context.tr('اتقبل الاعتراض واترفعت العقوبة'),
      'kept' => context.tr('اترفض الاعتراض والمشاركة فضلت مخفية'),
      'closed' => context.tr('اتقفل البلاغ'),
      _ => context.tr('مستني المراجعة'),
    };
    Widget act(String label, String choice) => TextButton(
      key: ValueKey('safety67-$choice-$post'),
      onPressed: busy ? null : () => save(choice, post: post),
      child: Text(label),
    );
    return card([
      Text(
        mine ? context.tr('بلاغ قدّمته') : context.tr('قرار على مشاركتك'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 6),
      Text(
        [
          row['reply'] == true ? context.tr('ردّ') : context.tr('منشور'),
          type,
          if (date != null)
            MaterialLocalizations.of(context).formatShortDate(date),
          if (date != null)
            MaterialLocalizations.of(
              context,
            ).formatTimeOfDay(TimeOfDay.fromDateTime(date)),
        ].join('  ·  '),
      ),
      if (!mine && row['body'] is String) ...[
        const SizedBox(height: 8),
        Text(
          row['body'] as String,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
      ],
      const SizedBox(height: 10),
      Text(
        subtitle,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
      if (row['waiting'] == true)
        Text(context.tr('مفيش مراجع مستقل متاح حاليًا. الطلب لسه مفتوح.'))
      else if (row['separate'] == true &&
          (status == 'referred' || status == 'appealed'))
        Text(
          context.tr(
            'جرّب تبدّل الشخصية وافتح مراجعة البلاغات من مركز الأمان.',
          ),
        ),
      Wrap(
        spacing: 4,
        children: [
          if (mine && status == 'pending')
            act(context.tr('إحالة لمراجعة مستقلة'), 'refer'),
          if (!mine && status == 'hidden')
            act(context.tr('طلب إعادة المراجعة'), 'appeal'),
          if (mine && status == 'appealed' && row['separate'] != true) ...[
            act(context.tr('قبول الاعتراض'), 'restore'),
            act(context.tr('تثبيت القرار'), 'keep'),
          ],
        ],
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final data = s.safety67;
    final board = s.board;
    final game = ref.watch(_playground);
    if (game == null || s.me?.id != widget.owner || board == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final colors = Theme.of(context).colorScheme;
    final styles = Theme.of(context).textTheme;
    final cases = (data['cases'] as List? ?? []).whereType<Json>().toList();
    final queue = (data['queue'] as List? ?? []).whereType<Json>().toList();
    final busy = s.busy || s.offline;
    final examples = data['examples'] == true;
    Widget toggle(String key, String title, String detail) => SwitchListTile(
      key: ValueKey('safety67-$key'),
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(detail),
      value: data[key] == true,
      onChanged: busy ? null : (on) => save(key, enabled: on),
    );
    return Scaffold(
      key: const ValueKey('safety67-screen'),
      appBar: AppBar(title: Text(context.tr('مركز الأمان'))),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                card([
                  Row(
                    children: [
                      const SizedBox(
                        width: 64,
                        height: 56,
                        child: CharacterScene.repair(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          review
                              ? context.tr('تجربة دور المشرف')
                              : context.tr('اختار مين يقدر يوصلك'),
                          style: styles.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    review
                        ? context.tr(
                            'دي محاكاة داخل التبويب. المراجع بيشوف الكلام العام وسبب البلاغ بس. الرسائل والحسابات بكلمة سر خارج اللوحة.',
                          )
                        : context.tr(
                            'كل ده في التبويب ده بس. أي حد معاه التبويب يقدر يبدّل بين الشخصيات التجريبية.',
                          ),
                  ),
                  if (data['paused'] == true) ...[
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'النشر والتواصل متوقّفين مؤقتًا. تقدر تطلب مراجعة القرار.',
                      ),
                      style: TextStyle(
                        color: colors.error,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ], color: colors.primaryContainer.withValues(alpha: .4)),
                if (examples)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          showCheckmark: false,
                          label: Text(context.tr('خصوصيتي')),
                          selected: !review,
                          onSelected: (_) => setState(() => review = false),
                        ),
                        ChoiceChip(
                          key: const ValueKey('safety67-review'),
                          showCheckmark: false,
                          avatar: queue.isEmpty
                              ? null
                              : Icon(
                                  Icons.fiber_manual_record,
                                  size: 12,
                                  color: colors.primary,
                                ),
                          label: Text(context.tr('مراجعة البلاغات')),
                          selected: review,
                          onSelected: (_) => setState(() => review = true),
                        ),
                      ],
                    ),
                  ),
                if (!review || !examples) ...[
                  card([
                    toggle(
                      'followers',
                      context.tr('وقّف المتابعات الجديدة'),
                      context.tr('المتابعين الحاليين مش هيتأثروا.'),
                    ),
                    const Divider(),
                    toggle(
                      'invites',
                      context.tr('وقّف دعوات «عايز رأيك»'),
                      context.tr(
                        'الدعوات اللي وصلتك هتتسحب ومش هترجع لو فتحتها تاني.',
                      ),
                    ),
                  ]),
                  card([
                    toggle(
                      'limitedReplies',
                      context.tr('الردود للي بتابعهم بس'),
                      context.tr(
                        'ينطبق على الردود الجديدة على منشوراتك وتعليقاتك العامة.',
                      ),
                    ),
                  ]),
                  card([
                    Text(
                      context.tr('كتم تنبيهات النشاط'),
                      style: styles.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr('الكلام هيفضل في النشاط من غير علامة جديد.'),
                    ),
                    for (final item in {
                      'quietReplies': context.tr('الردود والاقتباسات والدعوات'),
                      'quietReactions': context.tr('التفاعلات والشكر'),
                      'quietFollowing': context.tr('المتابعات الجديدة'),
                      'quietWatch': context.tr('تحديثات النقاشات'),
                    }.entries)
                      SwitchListTile(
                        key: ValueKey('safety67-${item.key}'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.value),
                        value: data[item.key] == true,
                        onChanged: busy
                            ? null
                            : (on) => save(item.key, enabled: on),
                      ),
                  ]),
                  card([
                    Text(
                      context.tr('شخصيات حظرتها'),
                      style: styles.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (board.blocked.isEmpty)
                      Text(context.tr('مفيش حد محظور.')),
                    for (final member in board.blocked)
                      Wrap(
                        spacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(member.name),
                          TextButton(
                            onPressed: busy ? null : () => unblock(member),
                            child: Text(context.tr('فكّ الحظر')),
                          ),
                        ],
                      ),
                  ]),
                  if (game.world.account != null && !examples)
                    OutlinedButton.icon(
                      key: const ValueKey('safety67-erase'),
                      icon: const Icon(Icons.delete_outline),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.error,
                      ),
                      onPressed: busy ? null : erase,
                      label: Text(context.tr('حذف حساب التجربة')),
                    ),
                ] else ...[
                  for (final item in queue)
                    _ReviewCard69(
                      key: ValueKey((
                        widget.owner,
                        item['post'],
                        item['status'],
                      )),
                      row: item,
                      busy: busy,
                      read: () => game.world.viewer == widget.owner
                          ? game.world.reviewWords69(
                              item['post'] as String,
                              item['status'] as String,
                            )
                          : null,
                      action: (op) => save(op, post: item['post'] as String),
                    ),
                  if (cases.isEmpty && queue.isEmpty)
                    card([
                      Text(
                        context.tr(
                          'جرّب «إبلاغ» من قائمة منشور أو ردّ لشخصية تجريبية تانية.',
                        ),
                      ),
                    ]),
                  for (final item in cases) decision(item, busy),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EraseLocal67 extends StatefulWidget {
  const _EraseLocal67();
  @override
  State<_EraseLocal67> createState() => _EraseLocalState67();
}

class _EraseLocalState67 extends State<_EraseLocal67> {
  final password = TextEditingController();
  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(context.tr('حذف حساب التجربة؟')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.tr(
            'الحذف نهائي لحسابك المحلي ومشاركاتك ورسائلك ومجموعاتك في التبويب ده. حساب الموقع مش هيتغيّر.',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: password,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          maxLength: 128,
          decoration: InputDecoration(labelText: context.tr('كلمة سر التجربة')),
          onChanged: (_) => setState(() {}),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => closePage(context),
        child: Text(context.tr('إلغاء')),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
        onPressed: password.text.length < 12
            ? null
            : () => closePage(context, password.text),
        child: Text(context.tr('احذف نهائيًا')),
      ),
    ],
  );
}
