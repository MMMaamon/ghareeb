part of 'network.dart';

Future<void> _openRules75(BuildContext context) async {
  if (!canOpenPage(context)) return;
  await showPageSheet<void>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 640),
    showDragHandle: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .78,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
            children: [
              Text(
                ctx.tr('الخصوصية وقواعد غريب'),
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              for (final (title, body) in [
                (
                  ctx.tr('قبل ما تشارك'),
                  ctx.tr(
                    'غريب للبالغين من ١٨ سنة. اختار اسم دخول خاص واحتفظ برمز الاستعادة بعيد عن أي حد. لقبك المرقّم مستعار، لكن تفاصيل كلامك ممكن تعرّف الناس بيك.',
                  ),
                ),
                (
                  ctx.tr('مين بيشوف كلامك؟'),
                  ctx.tr(
                    'كل الأعضاء بيشوفوا مواقفك وردودك العامة، ولقبك ورسمتك جنبها. روابط الأسئلة الجاهزة والتحديات يقدر يفتحها أي شخص معاه الرابط.',
                  ),
                ),
                (
                  ctx.tr('احمِ خصوصيتك وخصوصية غيرك'),
                  ctx.tr(
                    'ممنوع التنمّر والتهديد وانتحال الشخصية ونشر بيانات الناس. احظر الحساب وبلّغ عن الإساءة أو الاشتباه في وجود قاصر من الدعم والبلاغات. الحظر بيخفي الشخص عنك، ومش بيمنع إدارة غريب تراجع أي بلاغ.',
                  ),
                ),
                (
                  ctx.tr('الرسائل والبلاغات'),
                  ctx.tr(
                    'الرسائل الخاصة ورسائل المجموعات الخاصة مشفّرة، والإدارة ما تقدرش تقراها. لو حد في المحادثة بلّغ عن رسالة، يقدر يفتحها للإدارة ومعاها لحد ٢٠ رسالة قبلها. الكلام ده بيتمسح بعد القرار. الخادم بيحتفظ ببيانات العضوية والتوقيت.',
                  ),
                ),
                (
                  ctx.tr('المجموعات المفتوحة'),
                  ctx.tr(
                    'أي عضو يقدر يدخلها ويقرا الكلام اللي قبله، والكلام فيها مش مشفّر. مالك غريب يقدر يقرا كلامها كله. لو حد بلّغ عن رسالة، المشرف بيشوفها ومعاها لحد ٥ قبلها. ولو كذا عضو بلّغوا عنها بتختفي لحد القرار.',
                  ),
                ),
                (
                  ctx.tr('غريب النهارده'),
                  ctx.tr(
                    'كارتك مقفول لحد ما تفتحه بنفسك. بعدها ممكن أي عضو يقابلك من ٣ من إجاباتك وأسبابها، ولما يخلّص كل واحد فيكم بيشوف لقب التاني ورسمته واختياراته. يقدر بعدها يكتبلك رسالة واحدة، والمحادثة مش بتتفتح غير لو ردّيت. أول رسالة والردّ عليها بيتحفظوا عند غريب، واللي بعدهم مشفّر بينكم إنتوا الاتنين. لو حصل بلاغ، الإدارة بتشوف الكلام المبلّغ عنه.',
                  ),
                ),
                (
                  ctx.tr('بياناتك واختياراتك'),
                  ctx.tr(
                    'بنحفظ بيانات الدخول والمشاركات والعلاقات لتشغيل الحساب، وبنستخدم مؤشرات مؤقتة للحد من الإزعاج. تقدر توقف القياس الاختياري وتمسح بياناته من مركز الأمان.',
                  ),
                ),
                (
                  ctx.tr('نزّل بياناتي'),
                  ctx.tr(
                    'تقدر تنزّل مواقفك وردودك من إعدادات الحساب. لو البرنامج عطل عندك، بيوصلنا نوع العطل بس من غير أي كلام منك.',
                  ),
                ),
                (
                  ctx.tr('حذف حسابي نهائيًا'),
                  ctx.tr(
                    'الحذف من مركز الأمان بيقفل جلساتك وبيمسح حسابك ومحتواك. ممكن تفضل سجلات مراجعة منفصلة ونسخ حفظها أشخاص تانيين.',
                  ),
                ),
              ]) ...[
                const SizedBox(height: 15),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(body, style: const TextStyle(fontSize: 15, height: 1.6)),
              ],
              const SizedBox(height: 18),
              FilledButton.tonal(
                onPressed: () => Navigator.pop(ctx),
                child: Text(ctx.tr('رجوع')),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Launch75 extends ConsumerStatefulWidget {
  const _Launch75(this.owner, {this.retention});
  final String owner;
  final Json? retention;
  @override
  ConsumerState<_Launch75> createState() => _LaunchState75();
}

class _LaunchState75 extends ConsumerState<_Launch75> {
  Json? result;
  bool busy = false;
  String? issue;
  String? invite;
  int uses = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(run('status'));
    });
  }

  bool get allowed {
    if (!mounted) return false;
    final state = ref.read(liveProvider);
    return state.me?.id == widget.owner &&
        !state.offline &&
        state.safety67['operator75'] == true;
  }

  Future<void> run(String action, {bool? enabled}) async {
    if (!allowed || busy) return;
    if (action == 'toggle' || action == 'revoke') {
      final ok = await showPageDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(ctx.tr('إدارة الدعوات')),
          content: Text(
            enabled == true
                ? ctx.tr(
                    'التسجيل الجديد هيحتاج دعوة. الحسابات الحالية هتفضل شغّالة.',
                  )
                : enabled == false
                ? ctx.tr('هتفتح التسجيل للجميع وتلغي الدعوات الحالية.')
                : ctx.tr('هل تلغي كل الدعوات اللي لسه ما اتستخدمتش؟'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.tr('إلغاء')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.tr('تأكيد')),
            ),
          ],
        ),
      );
      if (ok != true || !allowed || busy) return;
    }
    setState(() {
      busy = true;
      issue = null;
    });
    try {
      final reply = await ref.read(liveProvider.notifier)._requestJson({
        'op': 'safety67',
        'choice': 'launch75',
        'action': action,
        'viewer': widget.owner,
        if (enabled != null) 'enabled': enabled,
        if (action == 'issue') 'uses': uses,
      });
      if (!allowed) return;
      if (reply['ok'] != true) throw const CommunityError('gh_network');
      setState(() {
        result = reply;
        if (action != 'status') invite = reply['issued'] as String?;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        invite = null;
        result = null;
        issue = context.tr('الاتصال ما اكتملش. اتأكد من الإنترنت وجرّب تاني.');
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    if (state.me?.id != widget.owner ||
        state.safety67['operator75'] != true ||
        state.offline) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final stats = result?['stats'] as Json?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (busy) const LinearProgressIndicator(),
        if (issue != null) Text(issue!),
        if (result != null) ...[
          Paper(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  key: const ValueKey('launch75-gate'),
                  contentPadding: EdgeInsets.zero,
                  value: result?['gated'] == true,
                  title: Text(context.tr('التسجيل بدعوة بس')),
                  subtitle: Text(
                    context.tr('شغّله قبل التجربة، واقفله لما تفتح للكل.'),
                  ),
                  onChanged: busy ? null : (v) => run('toggle', enabled: v),
                ),
                Text(
                  context.tr('اللينك صالح 14 يوم. أماكن لسه فاضية: {0}', [
                    '${result!['available']}',
                  ]),
                ),
                const SizedBox(height: 10),
                Text(context.tr('اللينك لكام شخص؟')),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  children: [
                    for (final n in [1, 5, 10, 30])
                      ChoiceChip(
                        key: ValueKey('launch86-uses-$n'),
                        showCheckmark: false,
                        selected: uses == n,
                        label: Text(
                          MaterialLocalizations.of(context).formatDecimal(n),
                        ),
                        onSelected: busy
                            ? null
                            : (_) => setState(() => uses = n),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                FilledButton.tonal(
                  key: const ValueKey('launch75-issue'),
                  onPressed: busy ? null : () => run('issue'),
                  child: Text(context.tr('اعمل لينك دعوة')),
                ),
                if (invite != null) ...[
                  const SizedBox(height: 10),
                  SelectableText(
                    _inviteLink86(invite!),
                    key: const ValueKey('launch86-link'),
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.bodyMedium,
                  ),
                  Text(
                    context.tr('مش هيظهر تاني بعد ما تسيب الصفحة.'),
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      key: const ValueKey('launch86-send'),
                      onPressed: () => _sendInvite86(context, invite!),
                      icon: Icon(
                        canSend82
                            ? Icons.ios_share_rounded
                            : Icons.copy_rounded,
                      ),
                      label: Text(
                        canSend82
                            ? context.tr('ابعت الدعوة')
                            : context.tr('انسخ الدعوة'),
                      ),
                    ),
                  ),
                ],
                if (result?['available'] != 0)
                  TextButton(
                    onPressed: busy ? null : () => run('revoke'),
                    child: Text(context.tr('إلغاء الدعوات المتاحة')),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Paper(
            child: ExpansionTile(
              key: const ValueKey('launch75-measures'),
              shape: const Border(),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 10),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              title: Text(
                context.tr('قياسات بموافقة الأعضاء'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              children: [
                Text(
                  context.tr('التفاعل بعد الموافقة'),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 7),
                if (stats == null)
                  Text(context.tr('لسّه مفيش عيّنة كافية'))
                else ...[
                  Text(
                    context.tr('من أصل {0} مشاركين وافقوا على القياس', [
                      stats['total'].toString(),
                    ]),
                  ),
                  if (stats['eligible92'] is int && stats['opened92'] is int)
                    Text(
                      context.tr('فتحوا موقف تاني لنفس الشخص {0} من {1}', [
                        _num88(stats['opened92']),
                        _num88(stats['eligible92']),
                      ]),
                    ),
                  for (final e in {
                    'stories': context.tr('نشروا موقف'),
                    'replies': context.tr('كتبوا ردّ'),
                    'choices': context.tr('جاوبوا على لو كنت مكاني'),
                    'follows': context.tr('تابعوا شخص'),
                    'answered': context.tr('وصلهم ردّ خلال ٢٤ ساعة'),
                    'exchanged': context.tr('رجعوا وردّوا على اللي جاوبهم'),
                    if (stats['returned92'] is int)
                      'returned92': context.tr(
                        'كمّلوا الحوار في يوم تاني خلال أسبوع',
                      ),
                  }.entries)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Row(
                        children: [
                          Expanded(child: Text(e.value)),
                          Text(
                            '${stats[e.key]}  ·  ${(100 * (stats[e.key] as int) / (stats['total'] as int)).round()}%',
                            textDirection: TextDirection.ltr,
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                Text(
                  context.tr(
                    'بنحسب كل شخص مرة في كل بند من النشاط المتاح بعد موافقته. النتائج بتظهر من ١٠ مشاركين.',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
                if (widget.retention case final totals?) ...[
                  const SizedBox(height: 14),
                  _Retention74(totals),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
      ],
    );
  }
}
