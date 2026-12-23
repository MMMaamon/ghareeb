part of 'field.dart';

/// Manual transfer only. Never inspect the clipboard automatically.
class _Transfer extends ConsumerStatefulWidget {
  const _Transfer({required this.owner, required this.importing});
  final String owner;
  final bool importing;
  @override
  ConsumerState<_Transfer> createState() => _TransferState();
}

class _TransferState extends ConsumerState<_Transfer> {
  final input = TextEditingController();
  FieldSheet? preview;
  String? feedback;
  bool invalid = false;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void validate() {
    FocusScope.of(context).unfocus();
    setState(() {
      preview = FieldSheet.parse(input.text);
      invalid = preview == null;
    });
  }

  Future<void> copy(String value) async {
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: value));
      message = tr('اتنسخ كود النتائج.');
    } catch (_) {
      message = tr('تعذّر النسخ. حدّد الكود وانسخه بنفسك.');
    }
    if (mounted) setState(() => feedback = message);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(fieldOwnerProvider) != widget.owner) {
      return AlertDialog(
        content: Text(context.tr('انتهت الجلسة.')),
        actions: [
          TextButton(
            onPressed: () => closePage(context),
            child: Text(context.tr('رجوع')),
          ),
        ],
      );
    }
    final candidate = widget.importing ? preview : ref.watch(fieldProvider);
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      constraints: const BoxConstraints(maxWidth: 430),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              widget.importing
                  ? context.tr('استيراد كود نتائج')
                  : context.tr('معاينة كود النتائج'),
              style: theme.textTheme.titleMedium,
            ),
            if (candidate == null) ...[
              Text(
                context.tr('الصق الكود كاملًا من سجل الميسّر أو ملف الجلسات.'),
              ),
              TextField(
                key: const ValueKey('field-input'),
                controller: input,
                textDirection: TextDirection.ltr,
                minLines: 2,
                maxLines: 3,
                enableSuggestions: false,
                autocorrect: false,
                enableIMEPersonalizedLearning: false,
                onChanged: (_) {
                  if (invalid) setState(() => invalid = false);
                },
                decoration: InputDecoration(
                  labelText: context.tr('كود النتائج'),
                  errorMaxLines: 4,
                  errorText: invalid
                      ? context.tr('الكود غير صالح. راجع النسخة المنسوخة.')
                      : null,
                ),
              ),
              FilledButton(
                key: const ValueKey('field-validate'),
                onPressed: validate,
                child: Text(context.tr('معاينة قبل الاستيراد')),
              ),
            ] else ...[
              Text(
                context.tr('جلسات مكتملة {0} من ٥، منها {1} من غير مساعدة.', [
                  _n(candidate.completed),
                  _n(candidate.passed),
                ]),
              ),
              SelectableText(
                candidate.code,
                key: const ValueKey('field-code'),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              Text(
                context.tr(
                  'الكود فيه نتائج المهام بالترتيب بس، من غير أسماء أو إجابات.',
                ),
              ),
              if (widget.importing) ...[
                Text(
                  candidate.isEmpty
                      ? context.tr(
                          'الكود فاضي، الاستيراد هيمسح كل النتائج الحالية.',
                        )
                      : context.tr(
                          'الاستيراد هيستبدل كل النتائج الحالية، حتى الجلسات غير المكتملة.',
                        ),
                ),
                FilledButton(
                  key: const ValueKey('field-replace'),
                  onPressed: () => closePage(context, candidate),
                  child: Text(context.tr('تأكيد الاستبدال')),
                ),
              ] else ...[
                Text(
                  context.tr(
                    'احتفظ بالكود عندك بس. النسخة بتفضل في الحافظة بعد مسح السجل.',
                  ),
                ),
                FilledButton.icon(
                  key: const ValueKey('field-copy'),
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () => copy(candidate.code),
                  label: Text(context.tr('نسخ النتائج')),
                ),
                if (feedback != null)
                  Semantics(liveRegion: true, child: Text(feedback!)),
              ],
            ],
            TextButton(
              key: const ValueKey('field-cancel'),
              onPressed: () => closePage(context),
              child: Text(
                widget.importing ? context.tr('إلغاء') : context.tr('إغلاق'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
