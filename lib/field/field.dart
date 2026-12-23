import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';
import 'sheet.dart';
import 'state.dart';

part 'exchange.dart';

String _n(int n) =>
    displayMessages.code == 'ar' ? '٠١٢٣٤٥٦٧٨٩'[n] : n.toString();

class FieldButton extends ConsumerWidget {
  const FieldButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owner = ref.watch(fieldOwnerProvider);
    if (owner == null) return const SizedBox.shrink();
    return TextButton.icon(
      key: const ValueKey('field-open'),
      icon: const Icon(Icons.fact_check_outlined),
      label: Text(context.tr('سجل الميسّر')),
      onPressed: () => pushPage<void>(context, (_) => _FieldPage(owner)),
    );
  }
}

class _FieldPage extends ConsumerStatefulWidget {
  const _FieldPage(this.owner);
  final String owner;
  @override
  ConsumerState<_FieldPage> createState() => _FieldPageState();
}

class _FieldPageState extends ConsumerState<_FieldPage> {
  int session = 0;

  Future<void> exchange({required bool importing}) async {
    final next = await showPageDialog<FieldSheet>(
      context: context,
      builder: (_) => _Transfer(owner: widget.owner, importing: importing),
    );
    if (!mounted ||
        next == null ||
        ref.read(fieldOwnerProvider) != widget.owner) {
      return;
    }
    ref.read(fieldProvider.notifier).replace(next);
    setState(() => session = 0);
  }

  Future<void> clear() async {
    final confirmed = await showPageDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(tr('تمسح سجل الجلسات؟')),
        content: Text(
          tr(
            'هتتمسح نتائج الجلسات الخمس من التطبيق. أي نسخة نسختها قبل كده هتفضل معاك.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => closePage(ctx), child: Text(tr('إلغاء'))),
          FilledButton(
            key: const ValueKey('field-clear-confirm'),
            onPressed: () => closePage(ctx, true),
            child: Text(tr('مسح النتائج')),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        ref.read(fieldOwnerProvider) != widget.owner) {
      return;
    }
    ref.read(fieldProvider.notifier).replace(const FieldSheet.empty());
    setState(() => session = 0);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(fieldOwnerProvider) != widget.owner) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.tr('انتهت الجلسة.'))),
      );
    }
    final sheet = ref.watch(fieldProvider);
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('سجل الميسّر'))),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 650,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  _Overview(sheet),
                  const _Guide(),
                  Paper(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 10,
                      children: [
                        Text(
                          context.tr('جلسة {0} من ٥', [_n(session + 1)]),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Row(
                          children: [
                            for (var i = 0; i < FieldSheet.sessions; i++)
                              Expanded(
                                child: _Session(
                                  index: i,
                                  selected: session == i,
                                  scored: sheet.scored(i),
                                  onTap: () => setState(() => session = i),
                                ),
                              ),
                          ],
                        ),
                        Text(
                          context.tr(
                            'سجّل النجاح لو المشارك أتمّ المهمة من غير مساعدة، والتعثّر لو طلب مساعدة أو وقف.',
                          ),
                          style: TextStyle(color: c.onSurfaceVariant),
                        ),
                        for (final task in FieldTask.values) ...[
                          const Divider(),
                          _TaskInput(
                            task: task,
                            value: sheet.read(session, task),
                            onChange: (value) => ref
                                .read(fieldProvider.notifier)
                                .replace(sheet.mark(session, task, value)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('field-preview'),
                    onPressed: sheet.isEmpty
                        ? null
                        : () => exchange(importing: false),
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(context.tr('معاينة كود النتائج')),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('field-import'),
                    onPressed: () => exchange(importing: true),
                    icon: const Icon(Icons.content_paste_rounded),
                    label: Text(context.tr('استيراد كود نتائج')),
                  ),
                  TextButton.icon(
                    key: const ValueKey('field-reset'),
                    style: TextButton.styleFrom(foregroundColor: c.error),
                    onPressed: sheet.isEmpty ? null : clear,
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(context.tr('مسح السجل')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Guide extends StatelessWidget {
  const _Guide();
  @override
  Widget build(BuildContext context) => Paper(
    padding: EdgeInsets.zero,
    child: ExpansionTile(
      shape: const Border(),
      title: Text(context.tr('تجهيز جلسة مع مشارك بالغ')),
      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr(
            'استأذن كل مشارك وجرّب مع خمسة بالغين، كل واحد لوحده. استخدم ملف الضيف المستقل لكل مشارك.',
          ),
        ),
        const SelectableText(
          'Ghareeb-Guest.html',
          textDirection: TextDirection.ltr,
        ),
        Text(
          context.tr(
            'لو بتجرب بنفسك على الويب، استخدم ملف متصفح منفصل وأضف إلى نهاية العنوان',
          ),
        ),
        const SelectableText('?guest=1', textDirection: TextDirection.ltr),
        Text(
          context.tr(
            'في وضع الضيف، إخفاء الصفحة أو ١٠ دقايق من غير تفاعل بيمسح الجلسة تلقائيًا.',
          ),
        ),
        Text(
          context.tr(
            'خلي حسابك والسجل بعيد عن المشاركين. استخدم شخصية وتاريخ ميلاد افتراضيين وأنهِ الجلسة المؤقتة بعد كل شخص.',
          ),
        ),
        const SizedBox(height: 10),
        Text(
          context.tr('اسأل من غير توجيه أو تسجيل كلام المشارك.'),
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        for (final task in FieldTask.values)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${_n(task.index + 1)}. ${task.prompt}'),
          ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            'اقبل شرح عدم كفاية الإجابات في «شبهك». وفي آخر سؤال، تأكّد إنه فهم إن الشخصيات خيالية.',
          ),
        ),
      ],
    ),
  );
}

class _Session extends StatelessWidget {
  const _Session({
    required this.index,
    required this.selected,
    required this.scored,
    required this.onTap,
  });
  final int index, scored;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = selected ? c.onPrimary : c.primary;
    return Semantics(
      selected: selected,
      label: context.tr('جلسة {0}، اتسجّل {1} من ٤', [
        _n(index + 1),
        _n(scored),
      ]),
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? c.primary : c.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: ValueKey('field-session-$index'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              spacing: 5,
              children: [
                Text(
                  _n(index + 1),
                  style: TextStyle(color: ink, fontWeight: FontWeight.bold),
                ),
                SizedBox(
                  width: 28,
                  child: LinearProgressIndicator(
                    borderRadius: BorderRadius.circular(6),
                    value: scored / 4,
                    color: ink,
                    backgroundColor: ink.withValues(alpha: .18),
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

class _TaskInput extends StatelessWidget {
  const _TaskInput({
    required this.task,
    required this.value,
    required this.onChange,
  });
  final FieldTask task;
  final Rating value;
  final ValueChanged<Rating> onChange;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          '${_n(task.index + 1)}. ${task.label}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        Row(
          children: [
            for (final option in Rating.values)
              Expanded(
                flex: option == Rating.unknown ? 4 : 3,
                child: Semantics(
                  selected: option == value,
                  child: TextButton(
                    key: ValueKey('field-task-${task.index}-${option.token}'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 6,
                      ),
                      backgroundColor: option == value
                          ? option == Rating.stuck
                                ? c.errorContainer
                                : c.primaryContainer
                          : null,
                      foregroundColor: option == value
                          ? option == Rating.stuck
                                ? c.onErrorContainer
                                : c.onPrimaryContainer
                          : c.onSurfaceVariant,
                    ),
                    onPressed: () => onChange(option),
                    child: Text(
                      option.label,
                      semanticsLabel: '${task.label}، ${option.label}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview(this.sheet);
  final FieldSheet sheet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final verdict = switch (sheet.outcome) {
      Outcome.repeated => context.tr(
        'اتكرر التعثّر في {0}. راجع الخطوة وجرّب تاني.',
        [sheet.repeated.map((t) => t.label).join('، ')],
      ),
      Outcome.incomplete => context.tr(
        'الهدف إن ٤ من ٥ يكملوا المهام من غير مساعدة.',
      ),
      Outcome.met => context.tr(
        'اتحقق هدف سهولة الاستخدام. مراجعة الأمان والإشراف مستقلة.',
      ),
      Outcome.missed => context.tr(
        'الهدف ٤ من ٥. راجع مواضع التعثّر وكرّر التجربة.',
      ),
    };
    return Paper(
      color: c.primaryContainer,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            context.tr('اكتملت {0} من ٥ جلسات', [_n(sheet.completed)]),
            style: theme.textTheme.titleMedium?.copyWith(
              color: c.onPrimaryContainer,
            ),
          ),
          LinearProgressIndicator(
            value: sheet.completed / 5,
            minHeight: 6,
            borderRadius: BorderRadius.circular(5),
            backgroundColor: c.surface,
          ),
          if (sheet.completed > 0)
            Text(
              context.tr('أتمّ المهام من غير مساعدة {0} من {1}.', [
                _n(sheet.passed),
                _n(sheet.completed),
              ]),
            ),
          Text(verdict),
          Text(
            context.tr(
              'السجل مؤقت. التحديث أو إنهاء الجلسة هيمسحه. انسخ الكود قبل ما تخرج.',
            ),
            style: TextStyle(color: c.onPrimaryContainer, fontSize: 14),
          ),
          ExpansionTile(
            key: const ValueKey('field-stats'),
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            title: Text(context.tr('نتائج كل مهمة')),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final task in FieldTask.values)
                _StepResult(task: task, counts: sheet.counts(task)),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepResult extends StatelessWidget {
  const _StepResult({required this.task, required this.counts});
  final FieldTask task;
  final StepCount counts;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(task.label, style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(
          counts.tried == 0
              ? context.tr('لسه ما اتجرّبتش')
              : context.tr('نجح {0} من {1}', [
                  _n(counts.successful),
                  _n(counts.tried),
                ]),
        ),
        if (counts.firstStuck > 0)
          Text(
            context.tr('هنا كان أول تعثّر في {0} جلسة.', [
              _n(counts.firstStuck),
            ]),
          ),
      ],
    ),
  );
}
