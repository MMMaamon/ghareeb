part of 'page.dart';

extension _LiveContent on _LivePageState {
  List<Widget> _content(BuildContext context, LiveStep step) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final question = game.question;
    final host = game.isHost;
    final review = step == LiveStep.review;
    final title = switch (step) {
      LiveStep.setup =>
        host ? tr('تفتكر صاحبك هيعرفك؟') : tr('معاك رمز الجولة؟'),
      LiveStep.waiting => tr('ورّي صاحبك الرمز'),
      LiveStep.paired => tr('صاحبك دخل الجولة'),
      LiveStep.choose => tr('تفتكر اختار إيه؟'),
      LiveStep.review => tr('تحب تكشف اختيارك؟'),
      LiveStep.sent => tr('التخمين وصل'),
      LiveStep.result =>
        game.guess == game.answer
            ? tr('التخمين صح!')
            : tr('كل واحد شافها من زاوية'),
      LiveStep.closed => tr('انتهت الجولة'),
    };
    Widget consentBox(String text) => CheckboxListTile(
      key: const ValueKey('live-consent'),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: consent,
      onChanged: game.busy ? null : _agree,
      title: Text(text, style: const TextStyle(height: 1.65, fontSize: 15)),
    );
    Widget progress(String text) => Paper(
      child: Row(
        children: [
          Icon(Icons.sync_rounded, color: c.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(height: 1.6))),
        ],
      ),
    );
    Widget action(String text, bool enabled) => FilledButton(
      key: const ValueKey('live-submit'),
      onPressed: !enabled || game.busy ? null : () => _send(step),
      child: Text(
        game.busy ? tr('لحظة من فضلك…') : text,
        textAlign: TextAlign.center,
      ),
    );
    Widget item(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(label, style: TextStyle(color: c.onSurfaceVariant)),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
      ],
    );

    return [
      Row(
        children: [
          Icon(
            step == LiveStep.closed
                ? Icons.wifi_off_rounded
                : Icons.wifi_rounded,
            color: c.primary,
            size: 21,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tr('على نفس الواي فاي'),
              style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      Semantics(
        header: true,
        liveRegion: true,
        child: Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      if (question != null && step != LiveStep.result)
        Paper(
          color: c.primaryContainer,
          child: Text(
            question.question,
            style: TextStyle(
              fontSize: 17,
              height: 1.6,
              color: c.onPrimaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      if (step == LiveStep.setup) ...[
        if (host)
          Text(
            tr(
              'هيظهر رمز من ٦ أرقام. صاحبك هيشوف الموقف بس. اختيارك هيفضل عندك لحد ما توافق على مشاركته.',
            ),
          )
        else ...[
          Text(tr('اكتب الرمز اللي على شاشة صاحب الموقف. مفيش تسجيل حساب.')),
          TextField(
            key: const ValueKey('live-input'),
            controller: input,
            enabled: !game.busy,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            autofillHints: null,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(letterSpacing: 3, fontSize: 22),
            decoration: InputDecoration(
              labelText: tr('رمز الجولة'),
              hintText: tr('٦ أرقام'),
            ),
          ),
        ],
        Text(
          tr(
            'الاتصال غير مشفّر. العب على شبكة خاصة موثوقة مع شخص تعرفه. الرمز مش إثبات هوية. الجولة ٥ دقايق من بدايتها، وسيبوا الشاشتين مفتوحين.',
          ),
        ),
        consentBox(
          tr('عمري ١٨ سنة أو أكتر، وموافق ألعب الجولة دي على الشبكة المحلية.'),
        ),
      ],
      if (step == LiveStep.waiting) ...[
        _PairNumber(game.pin!),
        PairAddress(address: Uri.base),
        Text(
          tr(
            'صاحبك يفتح نفس عنوان الكمبيوتر، ويضغط «انضم لجولة مباشرة». اتأكد إن الشخص اللي معاك هو اللي دخل.',
          ),
        ),
        progress(tr('مستنيين صاحبك. الرمز هيختفي أول ما يدخل.')),
      ],
      if (step == LiveStep.paired)
        progress(tr('مستنيين التخمين. راجعه قبل ما تقرّر تشارك إجابتك.')),
      if (step == LiveStep.choose) ...[
        for (final option in question!.options.entries)
          if (option.key != 'other')
            _Choice(
              id: option.key,
              label: option.value,
              selected: (game.guess ?? choice) == option.key,
              onTap: game.busy || game.guess != null
                  ? null
                  : () => _pick(option.key),
            ),
        Text(
          tr(
            'صاحب الموقف هيشوف تخمينك بس، ومن حقّه ينهي الجولة من غير ما يشارك اختياره.',
          ),
        ),
      ],
      if (step == LiveStep.sent) ...[
        Paper(child: item(tr('تخمينك'), question!.options[game.guess]!)),
        progress(tr('صاحبك بيراجع تخمينك. النتيجة هتظهر هنا لو وافق.')),
      ],
      if (review || step == LiveStep.result) ...[
        Paper(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              item(
                host ? tr('تخمين صاحبك') : tr('تخمينك'),
                question!.options[game.guess]!,
              ),
              const Divider(),
              item(
                host ? tr('اختيارك') : tr('اختيار صاحبك'),
                question.options[game.answer]!,
              ),
            ],
          ),
        ),
        if (review) ...[
          Text(
            tr(
              'اتأكد إن صاحبك هو اللي خمّن. تقدر تنهي الجولة من غير كشف الإجابة. مش هتقدر تسحبها بعد الإرسال.',
            ),
          ),
          consentBox(tr('موافق أشارك الاختيار ده بس، من غير اسمي أو السبب.')),
        ] else ...[
          if (host)
            Semantics(
              liveRegion: true,
              child: Paper(
                child: Row(
                  children: [
                    Icon(
                      game.delivered
                          ? Icons.done_all_rounded
                          : Icons.hourglass_top_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        game.delivered
                            ? tr('النتيجة وصلت لجهاز صاحبك')
                            : tr(
                                'مستنيين تأكيد الوصول. سيب الشاشة مفتوحة لحد ما جهاز صاحبك يستلم النتيجة.',
                              ),
                        key: ValueKey(
                          game.delivered ? 'live-delivered' : 'live-pending',
                        ),
                        style: const TextStyle(height: 1.6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          AfterRound(scenario: question, matched: game.answer == game.guess),
        ],
      ],
      if (game.error case final message?)
        Semantics(
          liveRegion: true,
          child: Text(
            message,
            style: TextStyle(
              color: game.active ? c.error : c.onSurfaceVariant,
              height: 1.55,
            ),
          ),
        ),
      if (step == LiveStep.setup)
        action(host ? tr('ابدأ الجولة') : tr('انضم للجولة'), consent),
      if (step == LiveStep.choose)
        action(
          game.guess == null ? tr('ابعت التخمين') : tr('أعد إرسال التخمين'),
          (game.guess ?? choice) != null,
        ),
      if (review) action(tr('شارك النتيجة'), consent),
      OutlinedButton(
        key: const ValueKey('live-done'),
        onPressed: _leave,
        child: Text(
          !game.active || step == LiveStep.setup
              ? tr('رجوع')
              : tr('إنهاء الجولة'),
        ),
      ),
    ];
  }
}

class _PairNumber extends StatelessWidget {
  const _PairNumber(this.pin);
  final String pin;
  @override
  Widget build(BuildContext context) => Paper(
    child: Column(
      spacing: 6,
      children: [
        Text(context.tr('رمز الجولة')),
        Directionality(
          textDirection: TextDirection.ltr,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${pin.substring(0, 3)} ${pin.substring(3)}',
              key: const ValueKey('live-pin'),
              semanticsLabel: pin.split('').join(' '),
              style: TextStyle(
                fontSize: 42,
                fontFamily: 'Roboto',
                letterSpacing: 3,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.id,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String id, label;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: selected ? c.primaryContainer : c.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        selected: selected,
        child: ListTile(
          key: ValueKey('live-choice-$id'),
          onTap: onTap,
          leading: Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: c.primary,
          ),
          title: Text(label),
        ),
      ),
    );
  }
}
