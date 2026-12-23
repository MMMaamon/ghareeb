part of 'compose.dart';

/// The visible board supplies both texts on every build. The fold stores
/// no copy of a quote and never replaces the user's text or cursor.
class _ReplyContext extends StatelessWidget {
  const _ReplyContext({
    required this.source,
    required this.author,
    required this.thread,
    required this.expanded,
    required this.toggle,
  });

  final Entry source;
  final String? author;
  final Entry? thread;
  final bool expanded;
  final VoidCallback? toggle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: expanded,
          child: InkWell(
            key: const ValueKey('reply-context-toggle'),
            onTap: toggle,
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          context.tr('بترد على إيه؟'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: colors.primary,
                            fontSize: 15,
                          ),
                        ),
                        if (source.intent case final intent?)
                          IntentLabel(intent),
                      ],
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: colors.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!expanded)
          _ReplyQuote(author: author, message: source.body)
        else ...[
          if (author case final name?)
            Text(
              name,
              style: TextStyle(
                fontSize: 14,
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          Text(
            source.body,
            key: const ValueKey('reply-context-text'),
            textDirection: contentDirection(source.body, null),
            style: const TextStyle(fontSize: 16, height: 1.65),
          ),
          if (thread case final root?) ...[
            const SizedBox(height: 10),
            _ReplyQuote(
              author: context.tr('المنشور الأصلي'),
              message: root.body,
            ),
            if (root.intent case final intent?) IntentLabel(intent),
          ],
        ],
      ],
    );
  }
}

/// This is a private reflection based solely on a stated preference.
/// Neither the writer's draft nor the quoted text is analysed.
class _ReplyCheck extends StatelessWidget {
  const _ReplyCheck({required this.intent});
  final PostIntent? intent;

  @override
  Widget build(BuildContext context) {
    final question = switch (intent) {
      PostIntent.listen => context.tr(
        'ردّي بيبيّن إني سمعت من غير ما أقدّم نصيحة؟',
      ),
      PostIntent.advice => context.tr(
        'اقتراحي فيه خطوة ممكن تتجرّب من غير ضغط؟',
      ),
      PostIntent.perspective => context.tr('سيبت مساحة لرأي مختلف عن رأيي؟'),
      PostIntent.kindness => context.tr('فيه كلمة في ردّي ممكن تتفهم كلوم؟'),
      PostIntent.confession => context.tr(
        'ينفع أردّ من غير ما أطلب تفاصيل شخصية؟',
      ),
      PostIntent.today => context.tr(
        'إيه التفصيلة اللي وقفت عندها في الحكاية؟',
      ),
      null => context.tr('ردّي على اللي اتقال فعلًا ولا على حاجة افترضتها؟'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        question,
        key: const ValueKey('reply-context-check'),
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w600,
          height: 1.55,
        ),
      ),
    );
  }
}
