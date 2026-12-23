part of 'relay.dart';

class _Header extends StatelessWidget {
  const _Header(this.turn);
  final Turn turn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final (stage, title) = switch (turn) {
      Turn.receive => (1, context.tr('معاك كود موقف؟')),
      Turn.waitForGuess => (1, context.tr('ورّي صاحبك كود السؤال')),
      Turn.choose => (2, context.tr('تفتكر اختار إيه؟')),
      Turn.waitForAnswer => (2, context.tr('ده كود تخمينك')),
      Turn.permission => (3, context.tr('تحب تكشف اختيارك؟')),
      Turn.answer => (3, context.tr('ده كود النتيجة')),
      Turn.result => (3, context.tr('نتيجة الجولة')),
      Turn.closed => (3, context.tr('انتهت الجولة')),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Row(
          children: [
            for (final n in [1, 2, 3]) ...[
              if (n > 1) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: n <= stage ? c.primary : c.outlineVariant,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ],
        ),
        Text(
          context.tr('على جهازين  ·  خطوة {0} من ٣', [
            displayMessages.code == 'ar' ? '٠١٢٣'[stage] : stage,
          ]),
          style: theme.textTheme.labelLarge?.copyWith(color: c.primary),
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
      ],
    );
  }
}

class _Question extends StatelessWidget {
  const _Question(this.scenario);
  final Scenario scenario;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Paper(
      padding: const EdgeInsets.all(16),
      color: c.primaryContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 7,
        children: [
          Text(
            context.tr('لو مكانك · {0}', [scenario.title]),
            style: TextStyle(
              color: c.onPrimaryContainer,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          Text(
            scenario.question,
            style: TextStyle(
              color: c.onPrimaryContainer,
              height: 1.65,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.code, this.label);
  final String code, label;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Paper(
      padding: const EdgeInsets.all(14),
      child: Column(
        spacing: 8,
        children: [
          Text(
            label,
            style: TextStyle(
              color: c.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                code,
                key: const ValueKey('relay-code'),
                semanticsLabel: code.replaceAll(' ', '').split('').join(' '),
                style: TextStyle(
                  color: c.primary,
                  fontFamily: 'Roboto',
                  fontWeight: FontWeight.bold,
                  fontSize: 34,
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Comparison extends StatelessWidget {
  const _Comparison(this.round);
  final RelayRound round;
  @override
  Widget build(BuildContext context) {
    final guest = round.turn == Turn.result;
    final options = round.question!.options;
    final matched = round.guess == round.answer;
    final c = Theme.of(context).colorScheme;
    return Paper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          if (guest)
            Text(
              matched
                  ? context.tr('عرفت اختياره!')
                  : context.tr('كل واحد شافها من زاوية'),
              style: TextStyle(
                color: c.primary,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          Text(
            guest ? context.tr('تخمينك') : context.tr('تخمين صاحبك'),
            style: TextStyle(color: c.onSurfaceVariant),
          ),
          Text(
            options[round.guess]!,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const Divider(),
          Text(
            guest
                ? context.tr('الاختيار اللي سمح لك تشوفه')
                : context.tr('اختيارك اللي هيظهر له'),
            style: TextStyle(color: c.onSurfaceVariant),
          ),
          Text(
            options[round.answer]!,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

extension _Content on _ExchangeState {
  List<Widget> _body(BuildContext context, Turn step) {
    final c = Theme.of(context).colorScheme;
    Widget action(String label, {bool enabled = true}) => FilledButton(
      key: const ValueKey('relay-submit'),
      onPressed: enabled ? () => _submit(step) : null,
      child: Text(label, textAlign: TextAlign.center),
    );
    Widget consent(String label) => CheckboxListTile(
      key: const ValueKey('relay-consent'),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: agreed,
      onChanged: _consent,
      title: Text(label, style: const TextStyle(height: 1.6, fontSize: 15)),
    );
    Widget entry(String label) => TextField(
      key: const ValueKey('relay-input'),
      controller: input,
      keyboardType: TextInputType.number,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: null,
      style: const TextStyle(fontSize: 20, letterSpacing: 1),
      decoration: InputDecoration(
        labelText: label,
        hintText: tr('٩ أرقام'),
        errorText: error,
        errorMaxLines: 4,
      ),
      onChanged: _clearError,
    );
    Widget close() => OutlinedButton(
      key: const ValueKey('relay-done'),
      onPressed: () => closePage(context),
      child: Text(tr('إنهاء الجولة')),
    );
    switch (step) {
      case Turn.receive:
        return [
          Text(
            tr(
              'اطلب من صاحبك يفتح «تفتكر عارفني؟» ويختار «العب على جهازين». اكتب الأرقام اللي على شاشته هنا، من غير ما تسجّل حساب.',
            ),
          ),
          entry(tr('كود السؤال')),
          consent(
            tr('عمري ١٨ سنة أو أكتر، وموافق أجرّب الجولة مع شخص بثق فيه.'),
          ),
          action(tr('افتح السؤال'), enabled: agreed),
          if (liveEnabled && ref.watch(wireFactoryProvider) == null)
            const LiveHelp(),
        ];
      case Turn.choose:
        return [
          for (final option in round.question!.options.entries)
            if (option.key != 'other')
              Material(
                color: pick == option.key ? c.primaryContainer : c.surface,
                borderRadius: BorderRadius.circular(15),
                clipBehavior: Clip.antiAlias,
                child: Semantics(
                  selected: pick == option.key,
                  child: ListTile(
                    key: ValueKey('relay-option-${option.key}'),
                    leading: Icon(
                      pick == option.key
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: c.primary,
                    ),
                    title: Text(option.value),
                    onTap: () => _select(option.key),
                  ),
                ),
              ),
          Text(
            tr(
              'صاحبك هيشوف التخمين ده بس لما تدّيله الكود. بعد ما تأكّد مش هتقدر تغيّره في الجولة دي.',
            ),
          ),
          action(tr('أكّد التخمين'), enabled: pick != null),
        ];
      case Turn.waitForGuess:
        return [
          _Number(round.display!.formatted, tr('كود السؤال')),
          Text(
            tr(
              'الكود فيه السؤال من غير إجابتك أو اسمك. صاحبك يفتح «معاك كود موقف؟» من شاشة اختيار الشخصية أو «شخصيتي» على جهازه.',
            ),
          ),
          entry(tr('كود التخمين من صاحبك')),
          action(tr('راجع التخمين')),
        ];
      case Turn.waitForAnswer:
        return [
          _Number(round.display!.formatted, tr('كود التخمين')),
          Text(
            tr(
              'تخمينك «{0}». اقرا الكود لصاحبك. لو اختار يكشف إجابته، هيظهر عنده كود النتيجة.',
              [round.question!.options[round.guess]],
            ),
          ),
          entry(tr('كود النتيجة من صاحبك')),
          action(tr('شوف النتيجة')),
        ];
      case Turn.permission:
        return [
          _Comparison(round),
          Text(
            tr(
              'تقدر تنهي الجولة من غير ما تكشف إجابتك. بعد مشاركة كود النتيجة، مش هتقدر تسحبه.',
            ),
          ),
          consent(tr('موافق أظهر الاختيار ده بس من غير اسمي أو السبب.')),
          action(tr('أظهر كود النتيجة'), enabled: agreed),
          close(),
        ];
      case Turn.answer:
        return [
          _Number(round.display!.formatted, tr('كود النتيجة')),
          Text(
            tr(
              'خلّي صاحبك يكتب الكود عنده قبل ما يقفل الجولة. الكود ده بيكشف الاختيار اللي وافقت تشاركه.',
            ),
          ),
          AfterRound(
            scenario: round.question!,
            matched: round.guess == round.answer,
          ),
          close(),
        ];
      case Turn.result:
        return [
          _Comparison(round),
          AfterRound(
            scenario: round.question!,
            matched: round.guess == round.answer,
          ),
          close(),
        ];
      case Turn.closed:
        return const [];
    }
  }
}
