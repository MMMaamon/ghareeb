part of 'network.dart';

/// What a reporter may hand over: the reported message, last, and the readable
/// ones before it. Nothing leaves the device until the report is sent, and
/// then only the keys of the messages shown on that page.
class _Handover84 {
  _Handover84(Iterable<Json> before, this.reveal)
    : lines = before.where((line) => line['locked'] != true).toList();

  /// Oldest first. Each has `id`, `who`, `text`, `at` and, when stored before
  /// group messages were encrypted, `legacy`.
  final List<Json> lines;
  final Future<Json> Function(String id) reveal;

  static const most = 20;

  List<Json> last(int count) =>
      lines.sublist(math.max(0, lines.length - count), lines.length);

  Future<List<Json>> keys(int count) => Future.wait([
    for (final line in last(count))
      if (line['legacy'] == true)
        Future.value(<String, dynamic>{'id': line['id']})
      else
        reveal(line['id'] as String).then((opened) {
          if (opened['key'] is! String) throw const CommunityError('gh_vault');
          return <String, dynamic>{'id': line['id'], 'key': opened['key']};
        }),
  ]);
}

/// Group messages up to the reported one, in the order they were sent.
List<Json> _reportable84(
  List<Json> lines,
  Json reported,
  String me,
  Map<String, Member> people,
) => [
  for (final line in lines.take(lines.indexOf(reported) + 1))
    {
      'id': line['id'],
      'who': line['actor'] == me
          ? 'reporter'
          : line['actor'] == reported['actor']
          ? 'reported'
          : null,
      'name': people[line['actor']]?.name,
      'text': line['body'],
      'at': line['at'],
      if (line['legacy'] == true) 'legacy': true,
      if (line['locked'] == true) 'locked': true,
      if (line['id'] == reported['id']) 'hit': true,
    },
];

/// The conversation as it was, with the reported words marked. It names nobody:
/// a decision is about what was said.
class _Transcript84 extends StatelessWidget {
  const _Transcript84(this.lines, {required this.own});
  final List<Json> lines;

  /// The reporter reads their own side as "you".
  final bool own;

  String name(BuildContext context, Json line) => switch (line['who']) {
    'reporter' => own ? context.tr('إنت') : context.tr('صاحب البلاغ'),
    'reported' => context.tr('المُبلّغ عنه'),
    final int n => context.tr('عضو تاني {0}', ['$n']),
    // Before sending, the reporter still sees who they are talking to.
    _ => line['name'] as String? ?? context.tr('عضو تاني'),
  };

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(
      key: const ValueKey('transcript84'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, line) in lines.indexed)
          Align(
            alignment: line['who'] == 'reporter'
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.centerEnd,
            child: MergeSemantics(
              child: Container(
                key: ValueKey('transcript84-$i'),
                margin: const EdgeInsets.only(bottom: 8),
                constraints: const BoxConstraints(maxWidth: 440),
                padding: const EdgeInsets.fromLTRB(13, 9, 13, 10),
                decoration: BoxDecoration(
                  color: line['who'] == 'reporter'
                      ? c.primaryContainer
                      : c.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                  border: line['hit'] == true
                      ? Border.all(color: c.error, width: 1.5)
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        Text(
                          name(context, line),
                          style: TextStyle(
                            color: line['who'] == 'reporter'
                                ? c.onPrimaryContainer
                                : c.onSurface,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          _latin83(
                            _age(context, DateTime.parse(line['at'] as String)),
                          ),
                          style: TextStyle(
                            color: line['who'] == 'reporter'
                                ? c.onPrimaryContainer
                                : c.onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                        if (line['hit'] == true)
                          Text(
                            context.tr('الرسالة المُبلّغ عنها'),
                            style: TextStyle(
                              color: c.error,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    if (line['text'] case final String text)
                      Text(
                        text,
                        textDirection: contentDirection(text, null),
                        style: TextStyle(
                          color: line['who'] == 'reporter'
                              ? c.onPrimaryContainer
                              : c.onSurface,
                          fontSize: 16,
                          height: 1.55,
                        ),
                      )
                    else
                      Text(
                        context.tr('رسالة صاحب البلاغ ما شاركهاش.'),
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
