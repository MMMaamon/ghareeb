part of 'network.dart';

// Silence the attention badge, never discard somebody's message or activity.
// A missing preference leaves the category enabled.
bool _notifyAllowed69(Json prefs, Object? kind) {
  final key = switch (kind) {
    'reply' ||
    'quote' ||
    'opinion' ||
    'placeAnswer' ||
    'placeComment' ||
    'placeReply' => 'quietReplies',
    'impact' || 'thanks' => 'quietReactions',
    'follow' => 'quietFollowing',
    'update' || 'watch' || 'branch71' || 'placeReturn' => 'quietWatch',
    _ => null,
  };
  return key == null || prefs[key] != true;
}

class _ReviewCard69 extends StatefulWidget {
  const _ReviewCard69({
    super.key,
    required this.row,
    required this.read,
    required this.action,
    required this.busy,
  });
  final Json row;
  final String? Function() read;
  final ValueChanged<String> action;
  final bool busy;

  @override
  State<_ReviewCard69> createState() => _ReviewCardState69();
}

class _ReviewCardState69 extends State<_ReviewCard69> {
  bool reveal = false;

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final appeal = row['status'] == 'appealed';
    final colors = Theme.of(context).colorScheme;
    final type = switch (row['reason']) {
      'privacy' => context.tr('خصوصية'),
      'abuse' => context.tr('إساءة'),
      _ => context.tr('إزعاج'),
    };
    final words = reveal ? widget.read() : null;
    final decision = appeal
        ? {
            'restore': context.tr('قبول الاعتراض'),
            'keep': context.tr('تثبيت القرار'),
          }
        : {
            'close': context.tr('قفل البلاغ'),
            'hide': context.tr('إخفاء للجميع'),
            'pause': context.tr('إخفاء وإيقاف يوم'),
          };
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Icon(Icons.policy_outlined, color: colors.primary),
                Text(
                  appeal
                      ? context.tr('مراجعة اعتراض')
                      : context.tr('بلاغ للمراجعة'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  [
                    row['reply'] == true
                        ? context.tr('ردّ')
                        : context.tr('منشور'),
                    type,
                  ].join('  ·  '),
                  style: TextStyle(color: colors.primary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (words == null)
              OutlinedButton(
                key: ValueKey('safety69-read-${row['post']}'),
                onPressed: widget.busy
                    ? null
                    : () => setState(() => reveal = true),
                child: Text(context.tr('عرض الكلام المُبلّغ عنه')),
              )
            else ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(words),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final option in decision.entries)
                    OutlinedButton(
                      key: ValueKey('safety69-${option.key}-${row['post']}'),
                      onPressed: widget.busy
                          ? null
                          : () => widget.action(option.key),
                      child: Text(option.value),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
