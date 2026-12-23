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
                    'الأعضاء يقدروا يشوفوا مواقفك وردودك العامة. إخفاء اللقب أثناء القراءة مش إخفاء للهوية عن كل الأعضاء. روابط الأسئلة الجاهزة والتحديات يقدر يفتحها أي شخص معاه الرابط.',
                  ),
                ),
                (
                  ctx.tr('احمِ خصوصيتك وخصوصية غيرك'),
                  ctx.tr(
                    'ممنوع التنمّر والتهديد وانتحال الشخصية ونشر بيانات الناس. احظر الحساب وبلّغ عن الإساءة أو الاشتباه في وجود قاصر من الدعم والبلاغات.',
                  ),
                ),
                (
                  ctx.tr('الرسائل والبلاغات'),
                  ctx.tr(
                    'الرسائل الخاصة ورسائل المجموعات الجديدة مشفّرة. الخادم بيحتفظ ببيانات العضوية والتوقيت. لو أرفقت رسالة ببلاغ، المشرف هيشوف النسخة اللي اخترتها بس.',
                  ),
                ),
                (
                  ctx.tr('بياناتك واختياراتك'),
                  ctx.tr(
                    'بنحفظ بيانات الدخول والمشاركات والعلاقات لتشغيل الحساب، وبنستخدم مؤشرات مؤقتة للحد من الإزعاج. تقدر توقف القياس الاختياري وتمسح بياناته من مركز الأمان.',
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
  const _Launch75(this.owner);
  final String owner;
  @override
  ConsumerState<_Launch75> createState() => _LaunchState75();
}

class _LaunchState75 extends ConsumerState<_Launch75> {
  Json? result;
  bool busy = false;
  String? issue;
  String? invite;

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
                    'التسجيل الجديد هيحتاج كود. الحسابات الحالية هتفضل شغّالة.',
                  )
                : enabled == false
                ? ctx.tr('هتفتح التسجيل للجميع وتلغي الأكواد الحالية.')
                : ctx.tr('هل تلغي كل الأكواد اللي لسه ما اتستخدمتش؟'),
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
      return Scaffold(appBar: AppBar());
    }
    final theme = Theme.of(context);
    final stats = result?['stats'] as Json?;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('إدارة التجربة')),
        actions: [
          IconButton(
            tooltip: context.tr('تحديث'),
            onPressed: busy ? null : () => run('status'),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(15),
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
                          onChanged: busy
                              ? null
                              : (v) => run('toggle', enabled: v),
                        ),
                        Text(
                          context.tr(
                            'كل كود لشخص واحد وصالح لمدة ٤٨ ساعة. الأكواد المتاحة الآن {0}',
                            ['${result!['available']}'],
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (result?['gated'] == true)
                          FilledButton.tonal(
                            key: const ValueKey('launch75-issue'),
                            onPressed: busy ? null : () => run('issue'),
                            child: Text(context.tr('إنشاء كود دعوة')),
                          ),
                        if (invite != null) ...[
                          SelectableText(
                            invite!,
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.titleMedium,
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                Clipboard.setData(ClipboardData(text: invite!)),
                            icon: const Icon(Icons.copy_rounded),
                            label: Text(context.tr('نسخ الكود')),
                          ),
                        ],
                        if (result?['available'] != 0)
                          TextButton(
                            onPressed: busy ? null : () => run('revoke'),
                            child: Text(context.tr('إلغاء الأكواد المتاحة')),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  Paper(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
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
                          for (final e in {
                            'stories': context.tr('نشروا موقف'),
                            'replies': context.tr('كتبوا ردّ'),
                            'choices': context.tr('جاوبوا على لو كنت مكاني'),
                            'follows': context.tr('تابعوا شخص'),
                            'answered': context.tr('وصلهم ردّ خلال ٢٤ ساعة'),
                            'exchanged': context.tr(
                              'رجعوا وردّوا على اللي جاوبهم',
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
                      ],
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
