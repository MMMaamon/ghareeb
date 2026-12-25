part of 'network.dart';

/// What this place is for, on the first page: somebody tells a situation, and
/// people answer from their own lives. It is written by the team and says so.
/// Trying a meeting is a button beside it, not the front door.
class _Shape90 extends StatelessWidget {
  const _Shape90();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    Widget reply(int look, ReplyStyle style, String words) => Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!large) ...[
            PersonaAvatar(index: look, size: 28),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(11, 6, 11, 8),
                child: Text.rich(
                  TextSpan(
                    text: '${style.label}\n',
                    style: TextStyle(
                      color: c.primary,
                      fontSize: 13,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                    children: [
                      TextSpan(
                        text: words,
                        style: TextStyle(
                          color: c.onSurface,
                          fontSize: 14.5,
                          height: 1.55,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          child: Material(
            key: const ValueKey('shape90'),
            color: c.surface,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      PersonaAvatar(index: _writer.code, size: 34),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          topics['relations']!.label,
                          style: TextStyle(
                            color: topicInk(context, topics['relations']!),
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(color: c.outlineVariant),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          child: Text(
                            context.tr('مثال'),
                            style: TextStyle(
                              color: c.onSurfaceVariant,
                              fontSize: 13,
                              height: 1.8,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(
                      'صاحبي بقاله أسبوع بيردّ عليّ بكلمة واحدة. أسأله ولا أسيبه براحته؟',
                    ),
                    style: TextStyle(
                      color: c.onSurface,
                      fontSize: 16,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  reply(
                    _knows.code,
                    ReplyStyle.relate,
                    context.tr('سألته من غير عتاب، وطلع مضغوط في الشغل.'),
                  ),
                  reply(
                    _differs.code,
                    ReplyStyle.disagree,
                    context.tr('أنا بسيبه، ولمّا يحب يتكلم هيلاقيني.'),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const ValueKey('taste88-open'),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xffffd8aa),
              minimumSize: const Size(48, 46),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: () =>
                _openMeet88(context, local: _drawn88(context, DateTime.now())),
            icon: const Icon(Icons.blur_on_rounded, size: 22),
            label: Text(context.tr('جرّب تقابل غريب من غير حساب')),
          ),
        ),
      ],
    );
  }

  static const _writer = Look(figure: 4, sky: 7, scene: 3, item: 2),
      _knows = Look(figure: 1, sky: 3, scene: 4, item: 0),
      _differs = Look(figure: 6, sky: 9, scene: 2, item: 5);
}

/// The day's prompt to write about, as one row among the other questions.
class _DayRow90 extends StatelessWidget {
  const _DayRow90();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final daily = scenarioForDay(dayIdFor(DateTime.now()));
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const ValueKey('live-daily'),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 6, 10, 6),
        leading: SizedBox.square(
          dimension: 44,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.edit_note_rounded, color: c.primary),
          ),
        ),
        title: Text(
          context.tr('موقف اليوم · {0}', [daily.title]),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(daily.question),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _composeLive(context, prompt: daily.question),
      ),
    );
  }
}
