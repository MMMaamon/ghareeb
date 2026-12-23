import 'package:flutter/material.dart';

import '../l10n/messages.dart';
import '../reflections/records.dart';
import '../sharing/challenge.dart';

class JournalDay extends StatefulWidget {
  const JournalDay({
    required super.key,
    required this.row,
    required this.today,
    required this.active,
  });

  final Reflection row;
  final bool today;
  final bool active;

  @override
  State<JournalDay> createState() => _JournalDayState();
}

class _JournalDayState extends State<JournalDay> {
  bool open = false;

  String get _discoveryHint {
    final row = widget.row;
    if (row.other) return tr('«تصرّف تاني» مش بيدخل في مقارنة «شبهك».');
    if (row.outsideWindow) {
      return tr('الإجابة دي أقدم من ٣٠ يوم ومش بتدخل في «شبهك».');
    }
    if (!row.scenario.comparable) return tr('الموقف ده خارج مقارنة «شبهك».');
    if (!widget.active) {
      return tr('ظهورك في «شبهك» مقفول، ومفيش مقارنة دلوقتي.');
    }
    return tr(
      '«شبهك» بيقارن الاختيار من غير السبب. لو الموقف اتكرّر بنحسب آخر يوم شاركتوا فيه باختيارات محدّدة.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final answer = widget.row;
    final date = MaterialLocalizations.of(context).formatFullDate(answer.day);
    return Material(
      color: open ? c.surface : c.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: open ? c.primary : c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              key: ValueKey('journal-day-${answer.dayId}'),
              onTap: () => setState(() => open = !open),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.today
                                ? context.tr('النهارده · {0}', [date])
                                : date,
                            style: TextStyle(
                              color: widget.today
                                  ? c.primary
                                  : c.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            answer.scenario.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                          if (!open && answer.previous != null)
                            Text(
                              context.tr('قارن باختيارك السابق'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Icon(
                      open
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: c.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  const Divider(),
                  Text(
                    answer.scenario.question,
                    style: const TextStyle(fontSize: 16, height: 1.65),
                  ),
                  _Choice(
                    heading: context.tr('اختياري'),
                    choice: answer.choice,
                    note: answer.note,
                  ),
                  if (answer.previous case final previous?)
                    _Choice(
                      heading: context.tr('اختيارك السابق يوم {0}', [
                        MaterialLocalizations.of(
                          context,
                        ).formatFullDate(previous.day),
                      ]),
                      choice: previous.choice,
                      earlier: true,
                    ),
                  ChallengeButton(
                    scenario: answer.scenario,
                    dayId: answer.dayId,
                    optionId: answer.optionId,
                  ),
                  Text(
                    _discoveryHint,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: c.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.heading,
    required this.choice,
    this.note = '',
    this.earlier = false,
  });
  final String heading, choice, note;
  final bool earlier;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: earlier ? c.surfaceContainerLow : c.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Text(
            heading,
            style: TextStyle(
              fontSize: 14,
              color: earlier ? c.onSurfaceVariant : c.onPrimaryContainer,
            ),
          ),
          Text(
            choice,
            style: TextStyle(
              color: earlier ? c.onSurface : c.onPrimaryContainer,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (note.isNotEmpty)
            Text(
              note,
              style: TextStyle(
                fontSize: 16,
                height: 1.65,
                color: c.onPrimaryContainer,
              ),
            ),
        ],
      ),
    );
  }
}
