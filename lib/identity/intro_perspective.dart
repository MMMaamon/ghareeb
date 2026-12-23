part of 'intro.dart';

/// Only the two fixed alternatives are retained while the dialog is open.
/// Each reaction is a scripted answer to what the listener actually said.
enum _Feedback {
  finish,
  attention;

  String line(BuildContext context) => switch (this) {
    finish => context.tr('كان يهمّني أكمّل كلامي قدّامهم.'),
    attention => context.tr('اتضايقت لما الكل بصّ لي.'),
  };

  String answer(BuildContext context, _Voice voice) => switch ((this, voice)) {
    (finish, _Voice.group) => context.tr(
      'تمام، هاسيب لك الكلمة. لو حد قاطعك تاني، تحب أتدخّل؟',
    ),
    (finish, _Voice.private) => context.tr(
      'معاك حق، الكلام على جنب مش هيخلّيهم يسمعوا فكرتك. نرجع نكمّل معاهم؟',
    ),
    (attention, _Voice.group) => context.tr(
      'حقك عليّ، لفتّ الانتباه ليك. المرّة الجاية هسألك الأول.',
    ),
    (attention, _Voice.private) => context.tr(
      'خلّينا هنا على راحتنا. تحب نكمّل ولا نقفل الموضوع؟',
    ),
  };
}

class _Perspective extends StatelessWidget {
  const _Perspective({
    required this.voice,
    required this.feedback,
    required this.onPick,
  });
  final _Voice voice;
  final _Feedback? feedback;
  final ValueChanged<_Feedback> onPick;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final selected = feedback;
    final other = voice == _Voice.group ? _Voice.private : _Voice.group;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selected == null) ...[
          const Center(
            child: SizedBox(
              width: 120,
              height: 76,
              child: CharacterScene.listen(),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr('تخيّل إنك بتحاول تكمّل فكرتك، وكل شوية حد يقاطعك.'),
            style: _promptStyle,
          ),
          const SizedBox(height: 10),
          Text(
            context.tr('إيه اللي كنت هتقوله للي حاول يساعدك؟'),
            style: TextStyle(
              color: c.onSurfaceVariant,
              fontSize: 16,
              height: 1.6,
            ),
          ),
          for (final option in _Feedback.values)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton(
                key: ValueKey('perspective-${option.name}'),
                onPressed: () => onPick(option),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 58),
                  foregroundColor: c.onSurface,
                  backgroundColor: c.surfaceContainerLow,
                  side: BorderSide(color: c.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 16,
                    height: 1.55,
                    fontWeight: FontWeight.w600,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                ),
                child: Text(option.line(context), textAlign: TextAlign.start),
              ),
            ),
        ] else ...[
          Text(
            context.tr('إنت قلت'),
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: c.onSurfaceVariant,
            ),
          ),
          Text(
            selected.line(context),
            key: const ValueKey('perspective-mine'),
            style: _promptStyle,
          ),
          const Divider(height: 26),
          for (final (index, person) in [voice, other].indexed) ...[
            if (index == 1) const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                index == 0
                    ? context.tr('ردّ الشخص الأول')
                    : context.tr('ردّ الشخص التاني'),
                style: TextStyle(
                  color: c.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  height: 1.55,
                ),
              ),
            ),
            Text(
              person.excerpt(context),
              style: TextStyle(
                fontSize: 15,
                color: c.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 6),
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.primaryContainer,
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(4),
                  topEnd: Radius.circular(16),
                  bottomStart: Radius.circular(16),
                  bottomEnd: Radius.circular(16),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Text(
                  selected.answer(context, person),
                  key: ValueKey('perspective-answer-${person.name}'),
                  style: TextStyle(
                    color: c.onPrimaryContainer,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    height: 1.65,
                  ),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}
